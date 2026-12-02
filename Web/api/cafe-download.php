<?php
declare(strict_types=1);

/**
 * /api/cafe-download.php?t=<enlace> — entrega Cafe.dmg a quien lo ha comprado.
 * El instalador está fuera del webroot; solo sale por aquí, y siempre es la última versión.
 */

require __DIR__ . '/_cafe.php';

function cafe_download_refuse(int $status, string $es, string $en): never
{
    http_response_code($status);
    header('Content-Type: text/plain; charset=utf-8');
    header('Cache-Control: no-store');
    header('X-Robots-Tag: noindex');
    echo $es . "\n\n" . $en . "\n\n" . CAFE_SUPPORT_EMAIL . "\n";
    exit;
}

$token = (string)($_GET['t'] ?? '');
if (!preg_match('/^[a-f0-9]{64}$/', $token)) {
    cafe_download_refuse(404, 'Este enlace de descarga no es válido.', 'This download link is not valid.');
}

try {
    if (!cafe_within_limit('download', 60)) {
        cafe_download_refuse(429, 'Demasiadas descargas seguidas. Vuelve a intentarlo en un rato.', 'Too many downloads in a row. Try again in a while.');
    }
    $pdo = cafe_db();
    $find = $pdo->prepare('SELECT id, refunded_at, downloads FROM orders WHERE token_hash = :hash');
    $find->execute([':hash' => hash('sha256', $token)]);
    $order = $find->fetch();
} catch (Throwable $e) {
    error_log('cafe-download: ' . $e->getMessage());
    cafe_download_refuse(500, 'No se ha podido preparar la descarga. Inténtalo más tarde.', 'The download could not be prepared. Try again later.');
}

if ($order === false) {
    cafe_download_refuse(404, 'Este enlace de descarga no es válido.', 'This download link is not valid.');
}
if ($order['refunded_at'] !== null) {
    cafe_download_refuse(410, 'Esta compra se devolvió y su enlace ya no descarga Cafe.', 'This purchase was refunded and its link no longer downloads Cafe.');
}
if ((int)$order['downloads'] >= CAFE_MAX_DOWNLOADS) {
    cafe_download_refuse(429, 'Este enlace ha llegado a su límite de descargas. Escríbenos y te lo renovamos.', 'This link has reached its download limit. Write to us and we will renew it.');
}

$file = cafe_data_dir() . '/Cafe.dmg';
if (!is_readable($file)) {
    cafe_download_refuse(503, 'La descarga no está disponible ahora mismo. Inténtalo más tarde.', 'The download is not available right now. Try again later.');
}

if ($_SERVER['REQUEST_METHOD'] !== 'HEAD') {
    $pdo->prepare('UPDATE orders SET downloads = downloads + 1, last_download_at = datetime("now") WHERE id = :id')
        ->execute([':id' => $order['id']]);
}

header('Content-Type: application/x-apple-diskimage');
header('Content-Disposition: attachment; filename="Cafe.dmg"');
header('Content-Length: ' . filesize($file));
header('Cache-Control: private, no-store');
header('X-Robots-Tag: noindex');
header('X-Content-Type-Options: nosniff');
if ($_SERVER['REQUEST_METHOD'] !== 'HEAD') {
    readfile($file);
}
