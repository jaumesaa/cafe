<?php
declare(strict_types=1);

/** The local preview's "Stripe payment page": one button that pays. Never deployed. */

$session = (string)($_GET['session'] ?? '');
$stub = getenv('CAFE_STRIPE_API') ?: 'http://127.0.0.1:8178';
if ($_SERVER['REQUEST_METHOD'] === 'POST') {
    $answer = json_decode((string)file_get_contents($stub . '/__pay/' . rawurlencode($session) . '?email=' . rawurlencode((string)($_POST['email'] ?? ''))), true);
    header('Location: ' . ($answer['success_url'] ?? '/cafe/'), true, 303);
    exit;
}
?>
<!doctype html>
<meta charset="utf-8">
<title>Stripe (stand-in)</title>
<body style="font: 16px system-ui; max-width: 28rem; margin: 15vh auto; padding: 0 1rem">
<h1 style="font-size: 1.4rem">Stand-in for the Stripe payment page</h1>
<p>Local preview only. Nothing is charged.</p>
<form method="post">
  <p><label>Buyer's email<br><input name="email" type="email" value="buyer@example.com" style="font: inherit; width: 100%; padding: .5rem"></label></p>
  <p><button style="font: inherit; padding: .6rem 1.2rem">Pay 4,99 € (pretend)</button></p>
</form>
</body>
