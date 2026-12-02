<?php
declare(strict_types=1);

/**
 * /api/cafe-checkout.php — el botón «Comprar Cafe» envía aquí su formulario.
 * Abre una sesión de Stripe Checkout y redirige a ella. Si no se puede (venta cerrada,
 * Stripe no responde, demasiados intentos), vuelve a la página con ?pago=error.
 */

require __DIR__ . '/_cafe.php';

$lang = cafe_lang($_POST['lang'] ?? $_GET['lang'] ?? 'es');
$back = cafe_origin() . cafe_paths($lang)['page'];

if ($_SERVER['REQUEST_METHOD'] !== 'POST') {
    cafe_redirect($back . '#comprar');
}

$status = 0;
$session = [];
try {
    if (cafe_sales_open() && cafe_within_limit('checkout', 30)) {
        [$status, $session] = cafe_stripe('POST', '/v1/checkout/sessions', cafe_checkout_params($lang));
    }
} catch (Throwable $e) {
    error_log('cafe-checkout: ' . $e->getMessage());
}

$url = (string)($session['url'] ?? '');
// Stripe devuelve la dirección de su página de pago (https); en las pruebas locales, una propia.
$usable = str_starts_with($url, 'https://') || str_starts_with($url, cafe_origin() . '/');
if ($status !== 200 || !$usable) {
    if ($status !== 0) {
        error_log('cafe-checkout: Stripe ' . $status . ' ' . ($session['error']['message'] ?? ''));
    }
    cafe_redirect($back . '?pago=error#comprar');
}

cafe_redirect($url);
