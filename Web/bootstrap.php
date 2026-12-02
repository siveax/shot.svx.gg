<?php

declare(strict_types=1);

/**
 * Seite von Shot - Bootstrap. Wird von public/index.php geladen, liegt
 * ausserhalb von public/ und ist damit nie direkt erreichbar.
 */

if (\defined('SITE_ROOT')) {
    return;
}

const SITE_ROOT = __DIR__;

spl_autoload_register(static function (string $class): void {
    if (!str_starts_with($class, 'Shot\\')) {
        return;
    }
    $path = SITE_ROOT . '/src/' . str_replace('\\', '/', substr($class, 5)) . '.php';
    if (is_file($path)) {
        require $path;
    }
});

date_default_timezone_set('Europe/Vienna');
error_reporting(E_ALL);
ini_set('display_errors', '0');
ini_set('log_errors', '1');

// Warnungen und Hinweise werden zu Ausnahmen: nichts scheitert still.
set_error_handler(static function (int $severity, string $message, string $file, int $line): bool {
    if ((error_reporting() & $severity) === 0) {
        return false; // mit @ unterdrueckt
    }
    throw new \ErrorException($message, 0, $severity, $file, $line);
});

/** HTML-Ausgabe maskieren. */
function e(string|int|float|null $value): string
{
    return htmlspecialchars((string) ($value ?? ''), ENT_QUOTES | ENT_SUBSTITUTE, 'UTF-8');
}

/** Adresse einer Datei unter public/ mit Cache-Busting ueber die mtime. */
function asset(string $path): string
{
    $path = '/' . ltrim($path, '/');
    $full = SITE_ROOT . '/public' . $path;
    return $path . '?v=' . (is_file($full) ? (string) @filemtime($full) : '0');
}
