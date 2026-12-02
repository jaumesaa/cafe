<?php
declare(strict_types=1);

/** Stand-in for mainlab.es's own /api/_lib.php, for the local preview only. */

function ml_client_ip(): string
{
    return substr($_SERVER['REMOTE_ADDR'] ?? 'unknown', 0, 64);
}

function ml_send_mail(string $to, string $subject, string $body, string $replyTo = ''): bool
{
    // The preview never sends mail: _cafe.php writes it to CAFE_MAIL_LOG instead.
    return false;
}
