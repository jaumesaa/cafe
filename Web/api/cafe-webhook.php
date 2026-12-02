<?php
declare(strict_types=1);

/**
 * /api/cafe-webhook.php — avisos de Stripe para Cafe.
 *
 * En Stripe: Developers › Webhooks › añadir https://mainlab.es/api/cafe-webhook.php con
 *   checkout.session.completed, checkout.session.async_payment_succeeded, charge.refunded
 * y guardar su secreto de firma en CAFE_DATA_DIR/stripe-webhook.key.
 *
 * Sirve para que el correo con el enlace salga aunque quien compra cierre la pestaña antes
 * de volver a mainlab.es, y para que una devolución completa apague el enlace.
 * La cuenta es compartida: aquí llega también lo de AnyAction y AutoLeads. Lo que no
 * lleva app=cafe se responde con un 200 y no se toca.
 */

require __DIR__ . '/_cafe.php';

if ($_SERVER['REQUEST_METHOD'] !== 'POST') {
    cafe_json(['ok' => false], 405);
}

$secret = cafe_secret('stripe-webhook.key');
$payload = (string)file_get_contents('php://input');
if ($secret === null || !cafe_webhook_signature_ok($payload, (string)($_SERVER['HTTP_STRIPE_SIGNATURE'] ?? ''), $secret)) {
    cafe_json(['ok' => false], 400);
}

$event = json_decode($payload, true);
$object = is_array($event) ? ($event['data']['object'] ?? null) : null;
if (!is_array($object)) {
    cafe_json(['ok' => false], 400);
}

try {
    switch ($event['type'] ?? '') {
        case 'checkout.session.completed':
        case 'checkout.session.async_payment_succeeded':
            if (cafe_session_is_paid_order($object)) {
                cafe_fulfil($object);
            }
            break;

        case 'charge.refunded':
            // Solo la devolución completa apaga el enlace; el cargo dice de qué pago era.
            $intent = $object['payment_intent'] ?? null;
            if (is_string($intent) && !empty($object['refunded'])) {
                cafe_db()
                    ->prepare('UPDATE orders SET refunded_at = datetime("now") WHERE payment_intent = :intent AND refunded_at IS NULL')
                    ->execute([':intent' => $intent]);
            }
            break;
    }
} catch (Throwable $e) {
    // Un 500 hace que Stripe lo reintente más tarde.
    error_log('cafe-webhook: ' . $e->getMessage());
    cafe_json(['ok' => false], 500);
}

cafe_json(['ok' => true]);
