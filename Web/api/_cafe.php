<?php
declare(strict_types=1);

/**
 * Cafe para Mac, vendido en mainlab.es con un pago único.
 *
 *   /api/cafe-checkout.php   abre una sesión de Stripe Checkout y redirige a ella
 *   /api/cafe-order.php      la página de gracias pregunta aquí si la sesión está pagada
 *   /api/cafe-webhook.php    Stripe avisa aquí del pago (y de las devoluciones)
 *   /api/cafe-download.php   sirve Cafe.dmg a quien trae el enlace de su compra
 *
 * No hay licencia dentro de la app: lo que se compra es el enlace de descarga. El enlace
 * es personal, sale del identificador de la sesión de pago y deja de valer si la compra
 * se devuelve.
 *
 * Todo lo privado vive fuera del webroot, en CAFE_DATA_DIR (/home/main/data/cafe):
 *   stripe.key           clave restringida de Stripe (Checkout Sessions: escritura)
 *   stripe-webhook.key   secreto de firma del webhook (whsec_…)
 *   link.key             secreto de los enlaces (se crea solo la primera vez)
 *   orders.db            SQLite con las compras
 *   Cafe.dmg             el instalador que se sirve
 *
 * La cuenta de Stripe es la de mainlab y la comparten otros productos: todo lo de Cafe
 * lleva metadata app=cafe, y aquí no se atiende nada que no lo lleve.
 */

if (basename($_SERVER['SCRIPT_FILENAME'] ?? '') === basename(__FILE__)) {
    http_response_code(404);
    exit;
}

require_once __DIR__ . '/_lib.php';

const CAFE_PRICE_CENTS = 499;
const CAFE_CURRENCY = 'eur';
/** El mismo código fiscal que AnyAction: software descargable, uso personal. */
const CAFE_TAX_CODE = 'txcd_10202000';
/** Lo que se lee en el extracto de la tarjeta tras el prefijo de la cuenta: "MAINLAB* CAFE". */
const CAFE_STATEMENT_SUFFIX = 'CAFE';
const CAFE_SUPPORT_EMAIL = 'main@mainlab.es';
/** Descargas por compra: de sobra para varios Mac y varias versiones, poco para repartir el enlace. */
const CAFE_MAX_DOWNLOADS = 40;
const CAFE_LANGS = ['es', 'ca', 'en'];

/** Las variables de entorno solo existen en las pruebas locales (php-fpm no las hereda). */
function cafe_env(string $name, string $default): string
{
    $value = getenv($name);
    return is_string($value) && $value !== '' ? $value : $default;
}

function cafe_data_dir(): string
{
    return rtrim(cafe_env('CAFE_DATA_DIR', '/home/main/data/cafe'), '/');
}

function cafe_origin(): string
{
    return rtrim(cafe_env('CAFE_ORIGIN', 'https://mainlab.es'), '/');
}

function cafe_lang(mixed $value): string
{
    return in_array($value, CAFE_LANGS, true) ? $value : 'es';
}

/** Rutas de la página de Cafe y de su página de gracias, por idioma. */
function cafe_paths(string $lang): array
{
    return match ($lang) {
        'ca' => ['page' => '/ca/cafe/', 'thanks' => '/ca/cafe/gracies/'],
        'en' => ['page' => '/en/cafe/', 'thanks' => '/en/cafe/thanks/'],
        default => ['page' => '/cafe/', 'thanks' => '/cafe/gracias/'],
    };
}

/** Un secreto guardado en un archivo de CAFE_DATA_DIR; null si no está. */
function cafe_secret(string $file): ?string
{
    $path = cafe_data_dir() . '/' . $file;
    if (!is_readable($path)) {
        return null;
    }
    $value = trim((string)file_get_contents($path));
    return $value !== '' ? $value : null;
}

/** La venta está abierta cuando hay clave de Stripe y hay instalador que entregar. */
function cafe_sales_open(): bool
{
    return cafe_secret('stripe.key') !== null && is_readable(cafe_data_dir() . '/Cafe.dmg');
}

function cafe_db(): PDO
{
    static $pdo = null;
    if ($pdo instanceof PDO) {
        return $pdo;
    }
    $pdo = new PDO('sqlite:' . cafe_data_dir() . '/orders.db', null, null, [
        PDO::ATTR_ERRMODE => PDO::ERRMODE_EXCEPTION,
        PDO::ATTR_DEFAULT_FETCH_MODE => PDO::FETCH_ASSOC,
        PDO::ATTR_TIMEOUT => 5,
    ]);
    $pdo->exec('PRAGMA journal_mode = WAL;');
    $pdo->exec('
        CREATE TABLE IF NOT EXISTS orders (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            session_id TEXT NOT NULL UNIQUE,
            payment_intent TEXT,
            email TEXT NOT NULL,
            lang TEXT NOT NULL,
            token_hash TEXT NOT NULL UNIQUE,
            livemode INTEGER NOT NULL,
            amount_total INTEGER,
            currency TEXT,
            emailed_at DATETIME,
            refunded_at DATETIME,
            downloads INTEGER NOT NULL DEFAULT 0,
            last_download_at DATETIME,
            created_at DATETIME DEFAULT CURRENT_TIMESTAMP
        )
    ');
    $pdo->exec('CREATE INDEX IF NOT EXISTS idx_orders_intent ON orders(payment_intent)');
    $pdo->exec('
        CREATE TABLE IF NOT EXISTS hits (
            kind TEXT NOT NULL,
            ip TEXT NOT NULL,
            created_at DATETIME DEFAULT CURRENT_TIMESTAMP
        )
    ');
    $pdo->exec('CREATE INDEX IF NOT EXISTS idx_hits ON hits(kind, ip, created_at)');
    return $pdo;
}

/** Cuenta una petición y dice si esta IP sigue dentro del límite por hora. */
function cafe_within_limit(string $kind, int $perHour): bool
{
    $pdo = cafe_db();
    $ip = ml_client_ip();
    $pdo->exec('DELETE FROM hits WHERE created_at < datetime("now", "-1 day")');
    $count = $pdo->prepare('SELECT COUNT(*) FROM hits WHERE kind = :kind AND ip = :ip AND created_at >= datetime("now", "-1 hour")');
    $count->execute([':kind' => $kind, ':ip' => $ip]);
    if ((int)$count->fetchColumn() >= $perHour) {
        return false;
    }
    $pdo->prepare('INSERT INTO hits (kind, ip) VALUES (:kind, :ip)')->execute([':kind' => $kind, ':ip' => $ip]);
    return true;
}

// MARK: Stripe

/**
 * Una llamada a la API de Stripe. Devuelve [código HTTP, cuerpo decodificado]; el código es
 * 0 si no hubo respuesta.
 */
function cafe_stripe(string $method, string $path, array $params = []): array
{
    $key = cafe_secret('stripe.key');
    if ($key === null) {
        return [0, []];
    }
    $url = rtrim(cafe_env('CAFE_STRIPE_API', 'https://api.stripe.com'), '/') . $path;
    $query = http_build_query($params);
    if ($method === 'GET' && $query !== '') {
        $url .= '?' . $query;
    }
    $ch = curl_init($url);
    curl_setopt_array($ch, [
        CURLOPT_RETURNTRANSFER => true,
        CURLOPT_CONNECTTIMEOUT => 8,
        CURLOPT_TIMEOUT => 25,
        CURLOPT_HTTPHEADER => ['Authorization: Bearer ' . $key],
    ]);
    if ($method === 'POST') {
        curl_setopt($ch, CURLOPT_POST, true);
        curl_setopt($ch, CURLOPT_POSTFIELDS, $query);
    }
    $raw = curl_exec($ch);
    $status = (int)curl_getinfo($ch, CURLINFO_RESPONSE_CODE);
    $body = is_string($raw) ? json_decode($raw, true) : null;
    return [$status, is_array($body) ? $body : []];
}

/** Lo que pide una sesión de Checkout de Cafe: las mismas reglas que AnyAction, con app=cafe. */
function cafe_checkout_params(string $lang): array
{
    $text = cafe_text($lang);
    $paths = cafe_paths($lang);
    $origin = cafe_origin();
    $metadata = ['app' => 'cafe', 'lang' => $lang];
    return [
        'mode' => 'payment',
        // Stripe Checkout no tiene catalán: la página de pago sale en castellano.
        'locale' => $lang === 'ca' ? 'es' : $lang,
        'line_items' => [[
            'quantity' => 1,
            'price_data' => [
                'currency' => CAFE_CURRENCY,
                'unit_amount' => CAFE_PRICE_CENTS,
                // El precio de la página ya lleva el IVA.
                'tax_behavior' => 'inclusive',
                'product_data' => [
                    'name' => $text['product.name'],
                    'description' => $text['product.description'],
                    'images' => [$origin . '/_home/media/cafe/cafe-icon.png'],
                    'tax_code' => CAFE_TAX_CODE,
                ],
            ],
        ]],
        // Solo tarjeta (Apple Pay y Google Pay van con ella), como AnyAction: la descarga se
        // entrega en cuanto Stripe dice «pagado», y nada que se liquide más tarde entra aquí.
        'payment_method_types' => ['card'],
        'automatic_tax' => ['enabled' => 'true'],
        'tax_id_collection' => ['enabled' => 'true'],
        'billing_address_collection' => 'auto',
        // La descarga es inmediata: quien compra acepta los términos antes de pagar.
        'consent_collection' => ['terms_of_service' => 'required'],
        'custom_text' => [
            'terms_of_service_acceptance' => ['message' => $text['checkout.consent']],
            'submit' => ['message' => $text['checkout.submit']],
        ],
        'submit_type' => 'pay',
        'customer_creation' => 'always',
        'invoice_creation' => ['enabled' => 'true'],
        'payment_intent_data' => [
            'metadata' => $metadata,
            'statement_descriptor_suffix' => CAFE_STATEMENT_SUFFIX,
        ],
        'metadata' => $metadata,
        'success_url' => $origin . $paths['thanks'] . '?session_id={CHECKOUT_SESSION_ID}',
        'cancel_url' => $origin . $paths['page'] . '#comprar',
    ];
}

/** Una sesión es una compra de Cafe ya pagada. */
function cafe_session_is_paid_order(array $session): bool
{
    return ($session['object'] ?? '') === 'checkout.session'
        && ($session['metadata']['app'] ?? '') === 'cafe'
        && ($session['mode'] ?? '') === 'payment'
        && ($session['payment_status'] ?? '') === 'paid';
}

/**
 * Comprueba la firma de un aviso de Stripe (cabecera Stripe-Signature: t=…,v1=…).
 * El aviso vale cinco minutos.
 */
function cafe_webhook_signature_ok(string $payload, string $header, string $secret, ?int $now = null): bool
{
    $timestamp = null;
    $signatures = [];
    foreach (explode(',', $header) as $part) {
        [$name, $value] = array_pad(explode('=', trim($part), 2), 2, '');
        if ($name === 't') {
            $timestamp = $value;
        } elseif ($name === 'v1') {
            $signatures[] = $value;
        }
    }
    if ($timestamp === null || !ctype_digit($timestamp) || $signatures === []) {
        return false;
    }
    if (abs(($now ?? time()) - (int)$timestamp) > 300) {
        return false;
    }
    $expected = hash_hmac('sha256', $timestamp . '.' . $payload, $secret);
    foreach ($signatures as $signature) {
        if (hash_equals($expected, $signature)) {
            return true;
        }
    }
    return false;
}

// MARK: Compras y enlaces

/** El secreto de los enlaces; se crea la primera vez que hace falta. */
function cafe_link_key(): string
{
    $key = cafe_secret('link.key');
    if ($key !== null) {
        return $key;
    }
    $key = bin2hex(random_bytes(32));
    $path = cafe_data_dir() . '/link.key';
    // 'x': si otra petición lo acaba de crear, se usa el suyo.
    $handle = @fopen($path, 'x');
    if ($handle === false) {
        return cafe_secret('link.key') ?? throw new RuntimeException('link.key');
    }
    fwrite($handle, $key . "\n");
    fclose($handle);
    @chmod($path, 0600);
    return $key;
}

/** El enlace de una compra sale de su sesión de pago: siempre el mismo, y no se guarda en claro. */
function cafe_token(string $sessionId): string
{
    return hash_hmac('sha256', 'cafe-download:' . $sessionId, cafe_link_key());
}

function cafe_download_url(string $token): string
{
    return cafe_origin() . '/api/cafe-download.php?t=' . $token;
}

/**
 * Deja constancia de una compra pagada y envía el correo con el enlace, una sola vez
 * aunque lleguen a la vez el aviso de Stripe y la página de gracias.
 * Devuelve ['token' => …, 'email' => …, 'emailed' => bool, 'refunded' => bool].
 */
function cafe_fulfil(array $session): array
{
    $sessionId = (string)$session['id'];
    $email = strtolower(trim((string)($session['customer_details']['email'] ?? $session['customer_email'] ?? '')));
    $lang = cafe_lang($session['metadata']['lang'] ?? 'es');
    $token = cafe_token($sessionId);
    $pdo = cafe_db();

    $pdo->prepare('
        INSERT OR IGNORE INTO orders (session_id, payment_intent, email, lang, token_hash, livemode, amount_total, currency)
        VALUES (:session, :intent, :email, :lang, :hash, :live, :amount, :currency)
    ')->execute([
        ':session' => $sessionId,
        ':intent' => is_string($session['payment_intent'] ?? null) ? $session['payment_intent'] : null,
        ':email' => $email,
        ':lang' => $lang,
        ':hash' => hash('sha256', $token),
        ':live' => empty($session['livemode']) ? 0 : 1,
        ':amount' => isset($session['amount_total']) ? (int)$session['amount_total'] : null,
        ':currency' => isset($session['currency']) ? (string)$session['currency'] : null,
    ]);

    $find = $pdo->prepare('SELECT * FROM orders WHERE session_id = :session');
    $find->execute([':session' => $sessionId]);
    $order = $find->fetch();

    $emailed = $order['emailed_at'] !== null;
    if (!$emailed && $order['refunded_at'] === null && filter_var($order['email'], FILTER_VALIDATE_EMAIL)) {
        // Reserva el envío: solo una de las peticiones simultáneas pasa de aquí.
        $claim = $pdo->prepare('UPDATE orders SET emailed_at = datetime("now") WHERE id = :id AND emailed_at IS NULL');
        $claim->execute([':id' => $order['id']]);
        if ($claim->rowCount() === 1) {
            $emailed = cafe_send_order_mail($order['email'], $order['lang'], $token);
            if (!$emailed) {
                $pdo->prepare('UPDATE orders SET emailed_at = NULL WHERE id = :id')->execute([':id' => $order['id']]);
            }
        } else {
            $emailed = true;
        }
    }

    return [
        'token' => $token,
        'email' => (string)$order['email'],
        'emailed' => $emailed,
        'refunded' => $order['refunded_at'] !== null,
    ];
}

/** "j•••@gmail.com": para confirmar a dónde fue el correo sin enseñar la dirección entera. */
function cafe_mask_email(string $email): string
{
    [$name, $domain] = array_pad(explode('@', $email, 2), 2, '');
    if ($name === '' || $domain === '') {
        return '';
    }
    return mb_substr($name, 0, 1) . '•••@' . $domain;
}

function cafe_send_order_mail(string $to, string $lang, string $token): bool
{
    $text = cafe_text($lang);
    $body = str_replace(
        ['{link}', '{support}', '{page}'],
        [cafe_download_url($token), CAFE_SUPPORT_EMAIL, cafe_origin() . cafe_paths($lang)['page']],
        $text['mail.body']
    );
    $log = cafe_env('CAFE_MAIL_LOG', '');
    if ($log !== '') {
        // Pruebas locales: el correo se escribe en un archivo en vez de enviarse.
        return file_put_contents($log, "To: $to\nSubject: {$text['mail.subject']}\n\n$body\n---\n", FILE_APPEND) !== false;
    }
    return ml_send_mail($to, $text['mail.subject'], $body, CAFE_SUPPORT_EMAIL);
}

// MARK: Textos (lo que se ve en Stripe y en el correo)

function cafe_text(string $lang): array
{
    $texts = [
        'es' => [
            'product.name' => 'Cafe para Mac',
            'product.description' => 'Mantiene tu Mac despierto el tiempo que elijas, desde la barra de menús. Pago único, con todas las actualizaciones.',
            'checkout.consent' => 'Acepto los [términos de AnyAction y Cafe](https://anyaction.app/es/terms) y que la descarga se entrega al momento.',
            'checkout.submit' => 'Al pagar descargas Cafe y te enviamos el enlace por correo.',
            'mail.subject' => 'Tu Cafe para Mac',
            'mail.body' => "Gracias por comprar Cafe.\n\n"
                . "Descárgalo aquí:\n{link}\n\n"
                . "Para instalarlo, abre Cafe.dmg y arrastra Cafe a la carpeta Aplicaciones. Necesita macOS 26 o posterior.\n\n"
                . "Guarda este correo: el enlace es tuyo y descarga siempre la última versión, también si cambias de Mac.\n\n"
                . "Si algo no funciona, o si quieres la devolución dentro de los 30 días siguientes a la compra, responde a este correo o escribe a {support}.\n\n"
                . "mainlab\n{page}\n",
        ],
        'ca' => [
            'product.name' => 'Cafe per a Mac',
            'product.description' => 'Manté el teu Mac despert el temps que triïs, des de la barra de menús. Pagament únic, amb totes les actualitzacions.',
            'checkout.consent' => 'Accepto els [termes d’AnyAction i Cafe](https://anyaction.app/es/terms) i que la descàrrega es lliura a l’instant.',
            'checkout.submit' => 'En pagar descarregues Cafe i t’enviem l’enllaç per correu.',
            'mail.subject' => 'El teu Cafe per a Mac',
            'mail.body' => "Gràcies per comprar Cafe.\n\n"
                . "Descarrega’l aquí:\n{link}\n\n"
                . "Per instal·lar-lo, obre Cafe.dmg i arrossega Cafe a la carpeta Aplicacions. Necessita macOS 26 o posterior.\n\n"
                . "Guarda aquest correu: l’enllaç és teu i descarrega sempre l’última versió, també si canvies de Mac.\n\n"
                . "Si alguna cosa no funciona, o si vols la devolució dins dels 30 dies següents a la compra, respon a aquest correu o escriu a {support}.\n\n"
                . "mainlab\n{page}\n",
        ],
        'en' => [
            'product.name' => 'Cafe for Mac',
            'product.description' => 'Keeps your Mac awake for as long as you choose, from the menu bar. One-time payment, with every update.',
            'checkout.consent' => 'I accept the [AnyAction and Cafe terms](https://anyaction.app/terms) and that the download is delivered at once.',
            'checkout.submit' => 'When you pay, you download Cafe and we email you the link.',
            'mail.subject' => 'Your Cafe for Mac',
            'mail.body' => "Thank you for buying Cafe.\n\n"
                . "Download it here:\n{link}\n\n"
                . "To install it, open Cafe.dmg and drag Cafe to your Applications folder. It needs macOS 26 or later.\n\n"
                . "Keep this email: the link is yours and always downloads the latest version, on a new Mac too.\n\n"
                . "If something doesn't work, or if you want a refund within 30 days of buying, reply to this email or write to {support}.\n\n"
                . "mainlab\n{page}\n",
        ],
    ];
    return $texts[cafe_lang($lang)];
}

// MARK: Respuestas

function cafe_json(array $data, int $status = 200): never
{
    http_response_code($status);
    header('Content-Type: application/json; charset=utf-8');
    header('Cache-Control: no-store');
    echo json_encode($data, JSON_UNESCAPED_UNICODE | JSON_UNESCAPED_SLASHES);
    exit;
}

function cafe_redirect(string $url): never
{
    header('Cache-Control: no-store');
    header('Location: ' . $url, true, 303);
    exit;
}
