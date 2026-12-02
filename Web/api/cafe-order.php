<?php
declare(strict_types=1);

/**
 * /api/cafe-order.php?session_id=cs_… — lo llama la página de gracias.
 * Pregunta a Stripe por la sesión; si está pagada, deja constancia de la compra, envía el
 * correo (una vez) y devuelve el enlace de descarga.
 *
 *   { ok: true, url, email, emailed }      pagada
 *   { ok: false, state: "unpaid" }         aún sin pagar: la página vuelve a preguntar
 *   { ok: false, state: "refunded" }       la compra se devolvió
 *   { ok: false, state: "unknown" }        no es una compra de Cafe
 *   { ok: false, state: "error" | "rate" } algo falló aquí o demasiadas preguntas
 */

require __DIR__ . '/_cafe.php';

$sessionId = (string)($_GET['session_id'] ?? '');
if (!preg_match('/^cs_(test|live)_[A-Za-z0-9]{10,200}$/', $sessionId)) {
    cafe_json(['ok' => false, 'state' => 'unknown'], 400);
}

try {
    if (!cafe_within_limit('order', 120)) {
        cafe_json(['ok' => false, 'state' => 'rate'], 429);
    }
    [$status, $session] = cafe_stripe('GET', '/v1/checkout/sessions/' . $sessionId);
    if ($status === 404) {
        cafe_json(['ok' => false, 'state' => 'unknown'], 404);
    }
    if ($status !== 200) {
        cafe_json(['ok' => false, 'state' => 'error'], 502);
    }
    if (($session['metadata']['app'] ?? '') !== 'cafe') {
        cafe_json(['ok' => false, 'state' => 'unknown'], 404);
    }
    if (!cafe_session_is_paid_order($session)) {
        cafe_json(['ok' => false, 'state' => 'unpaid']);
    }
    $order = cafe_fulfil($session);
} catch (Throwable $e) {
    error_log('cafe-order: ' . $e->getMessage());
    cafe_json(['ok' => false, 'state' => 'error'], 500);
}

if ($order['refunded']) {
    cafe_json(['ok' => false, 'state' => 'refunded'], 410);
}

cafe_json([
    'ok' => true,
    'url' => '/api/cafe-download.php?t=' . $order['token'],
    'email' => cafe_mask_email($order['email']),
    'emailed' => $order['emailed'],
]);
