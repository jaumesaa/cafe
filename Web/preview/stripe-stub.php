<?php
declare(strict_types=1);

/**
 * A stand-in for api.stripe.com, for the local preview: just the two calls Cafe makes,
 * plus /__pay/<id> to mark a session as paid. Run as a router: php -S 127.0.0.1:8178 stripe-stub.php
 */

$dir = getenv('CAFE_STUB_DIR') ?: sys_get_temp_dir() . '/cafe-stripe-stub';
@mkdir($dir, 0700, true);
$path = parse_url($_SERVER['REQUEST_URI'], PHP_URL_PATH);
header('Content-Type: application/json');

$load = static function (string $id) use ($dir): ?array {
    $file = "$dir/" . basename($id) . '.json';
    return is_file($file) ? json_decode((string)file_get_contents($file), true) : null;
};
$save = static function (array $session) use ($dir): void {
    file_put_contents("$dir/" . basename($session['id']) . '.json', json_encode($session, JSON_PRETTY_PRINT));
};

if (!str_starts_with($_SERVER['HTTP_AUTHORIZATION'] ?? '', 'Bearer ') && !str_starts_with($path, '/__')) {
    http_response_code(401);
    echo json_encode(['error' => ['message' => 'no key']]);
    return;
}

if ($path === '/v1/checkout/sessions' && $_SERVER['REQUEST_METHOD'] === 'POST') {
    $id = 'cs_test_' . bin2hex(random_bytes(16));
    $origin = getenv('CAFE_ORIGIN') ?: 'http://127.0.0.1:8177';
    $session = [
        'id' => $id,
        'object' => 'checkout.session',
        'mode' => $_POST['mode'] ?? null,
        'payment_status' => 'unpaid',
        'livemode' => false,
        'amount_total' => (int)($_POST['line_items'][0]['price_data']['unit_amount'] ?? 0),
        'currency' => $_POST['line_items'][0]['price_data']['currency'] ?? null,
        'metadata' => $_POST['metadata'] ?? [],
        'payment_intent' => 'pi_test_' . bin2hex(random_bytes(8)),
        'customer_details' => null,
        'success_url' => $_POST['success_url'] ?? '',
        'cancel_url' => $_POST['cancel_url'] ?? '',
        'url' => $origin . '/_stub-pay.php?session=' . $id,
        // What Cafe asked for, to read back in the tests.
        'request' => $_POST,
    ];
    $save($session);
    echo json_encode($session);
    return;
}

if (preg_match('#^/v1/checkout/sessions/(cs_test_[a-f0-9]+)$#', $path, $m)) {
    $session = $load($m[1]);
    if ($session === null) {
        http_response_code(404);
        echo json_encode(['error' => ['message' => 'No such checkout.session']]);
        return;
    }
    unset($session['request']);
    echo json_encode($session);
    return;
}

if (preg_match('#^/__pay/(cs_test_[a-f0-9]+)$#', $path, $m)) {
    $session = $load($m[1]);
    if ($session === null) {
        http_response_code(404);
        echo json_encode(['error' => 'unknown']);
        return;
    }
    $session['payment_status'] = 'paid';
    $session['customer_details'] = ['email' => $_GET['email'] ?? 'buyer@example.com'];
    $save($session);
    echo json_encode(['ok' => true, 'success_url' => str_replace('{CHECKOUT_SESSION_ID}', $session['id'], $session['success_url'])]);
    return;
}

http_response_code(404);
echo json_encode(['error' => ['message' => 'not in the stub: ' . $path]]);
