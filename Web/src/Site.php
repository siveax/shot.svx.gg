<?php

declare(strict_types=1);

namespace Shot;

/**
 * Seite von Shot: Vorstellung der App, Download der Pakete, Stand der Versionen.
 *
 *   GET  /                     Startseite
 *   GET  /server               Einrichtung des Upload-Servers
 *   POST /code                 Einladungscode eingeben
 *   GET  /download/app         App als ZIP
 *   GET  /download/server      Server-Paket als ZIP (je nach DOWNLOAD_ACCESS mit Einladungscode)
 *   GET  /api/app/latest       neueste Version der App als JSON
 *   GET  /api/server/latest    neueste Version des Servers als JSON
 *
 * Die Pakete liegen in downloads/ neben dieser Anwendung, ausserhalb des
 * Docroots. Zu jedem gehoert eine Beschreibung downloads/<art>.php, die ein
 * Array zurueckgibt (version, file, name, sha256, size, date, notes, history).
 * Der Einladungscode kommt als "Authorization: Bearer", als ?code= oder aus
 * dem Cookie, das die Seite nach der Eingabe setzt.
 */
final class Site
{
    public const REPO = 'https://github.com/siveax/shot.svx.gg';

    private const COOKIE = 'shot_code';
    private const MIN_CODE = 12;
    private const CHUNK = 1048576;

    /** @var array<string,string> */
    private static array $env = [];

    /** @var array<string,array<string,mixed>|null> */
    private static array $manifests = [];

    public static function run(): void
    {
        self::loadEnv(SITE_ROOT . '/.env');
        header_remove('X-Powered-By');
        header('X-Content-Type-Options: nosniff');
        header('Referrer-Policy: same-origin');
        if (self::isHttps()) {
            header('Strict-Transport-Security: max-age=31536000');
        }
        $method = strtoupper((string) ($_SERVER['REQUEST_METHOD'] ?? 'GET'));
        $path = rawurldecode((string) (parse_url((string) ($_SERVER['REQUEST_URI'] ?? '/'), PHP_URL_PATH) ?: '/'));
        $path = $path === '/' ? '/' : (rtrim($path, '/') ?: '/');
        $api = str_starts_with($path, '/api/');

        try {
            self::route($method, $path, $api);
        } catch (\Throwable $e) {
            error_log('Shot-Seite: ' . \get_class($e) . ': ' . $e->getMessage() . ' in ' . $e->getFile() . ':' . $e->getLine());
            if (headers_sent()) {
                exit;
            }
            header_remove('Content-Disposition');
            if ($api) {
                self::json(['error' => 'Interner Fehler auf dem Server.'], 500);
            }
            self::failure(500, 'Etwas ist schiefgegangen', 'Auf dem Server ist ein Fehler aufgetreten.');
        }
    }

    private static function route(string $method, string $path, bool $api): never
    {
        $read = $method === 'GET' || $method === 'HEAD';
        if ($read && $path === '/api/server/latest') {
            self::latest('server');
        }
        if ($read && $path === '/api/app/latest') {
            self::latest('app');
        }
        if ($read && $path === '/download/server') {
            self::download('server');
        }
        if ($read && $path === '/download/app') {
            self::download('app');
        }
        if ($method === 'POST' && $path === '/code') {
            self::submitCode();
        }
        if ($read && ($path === '/' || $path === '/server')) {
            self::redeemQuery($path);
            self::page($path === '/' ? 'home' : 'server', [
                'title' => $path === '/' ? 'Shot' : 'Server einrichten',
                'path' => $path,
                'access' => self::access(),
                'unlocked' => self::unlocked(),
                'wrong' => isset($_GET['falsch']),
                'app' => self::manifest('app'),
                'server' => self::manifest('server'),
            ]);
        }
        if ($api) {
            self::json(['error' => 'Diesen Endpunkt gibt es nicht.'], 404);
        }
        self::failure(404, 'Nicht gefunden', 'Diese Seite gibt es nicht.');
    }

    // Zugang ---------------------------------------------------------------

    /** "open": jeder darf laden. "code": nur mit Einladungscode. "closed": Code verlangt, aber keiner hinterlegt. */
    public static function access(): string
    {
        if (strtolower(self::env('DOWNLOAD_ACCESS', 'code')) === 'open') {
            return 'open';
        }
        return self::codes() === [] ? 'closed' : 'code';
    }

    /** Darf diese Anfrage das Server-Paket laden? */
    public static function unlocked(): bool
    {
        $access = self::access();
        if ($access === 'open') {
            return true;
        }
        return $access === 'code' && self::valid(self::given());
    }

    /** @return list<string> */
    private static function codes(): array
    {
        $out = [];
        foreach (explode(',', self::env('DOWNLOAD_CODE', '')) as $code) {
            $code = trim($code);
            if (\strlen($code) >= self::MIN_CODE) {
                $out[] = $code;
            }
        }
        return $out;
    }

    private static function valid(string $code): bool
    {
        if ($code === '' || \strlen($code) > 200) {
            return false;
        }
        $ok = false;
        foreach (self::codes() as $known) {
            $ok = hash_equals($known, $code) || $ok;
        }
        return $ok;
    }

    /** Code dieser Anfrage: Authorization, sonst ?code=, sonst Cookie. */
    private static function given(): string
    {
        $header = (string) ($_SERVER['HTTP_AUTHORIZATION'] ?? $_SERVER['REDIRECT_HTTP_AUTHORIZATION'] ?? '');
        if (preg_match('/^\s*Bearer\s+(\S+)\s*$/i', $header, $m) === 1) {
            return $m[1];
        }
        foreach ([$_GET['code'] ?? null, $_COOKIE[self::COOKIE] ?? null] as $value) {
            if (\is_string($value) && trim($value) !== '') {
                return trim($value);
            }
        }
        return '';
    }

    private static function remember(string $code): void
    {
        setcookie(self::COOKIE, $code, [
            'expires' => time() + 31536000,
            'path' => '/',
            'secure' => self::isHttps(),
            'httponly' => true,
            'samesite' => 'Lax',
        ]);
    }

    /** Link mit ?code=: gueltigen Code merken und auf die saubere Adresse weiterleiten. */
    private static function redeemQuery(string $path): void
    {
        $code = $_GET['code'] ?? null;
        if (!\is_string($code) || trim($code) === '' || self::access() !== 'code') {
            return;
        }
        if (self::valid(trim($code))) {
            self::remember(trim($code));
            self::redirect($path . '#laden');
        }
        usleep(400000);
        self::redirect($path . '?falsch=1#laden');
    }

    private static function submitCode(): never
    {
        $back = ($_POST['back'] ?? '') === '/server' ? '/server' : '/';
        $code = trim(\is_string($_POST['code'] ?? null) ? $_POST['code'] : '');
        if (self::access() === 'code' && self::valid($code)) {
            self::remember($code);
            self::redirect($back . '#laden');
        }
        usleep(400000);
        self::redirect($back . '?falsch=1#laden');
    }

    // Pakete ---------------------------------------------------------------

    /**
     * Beschreibung eines Pakets ("app" oder "server") oder null, wenn es keins gibt.
     *
     * @return array{version:string,file:string,name:string,sha256:string,size:int,date:string,notes:list<string>,
     *               history:list<array{version:string,date:string,notes:list<string>}>}|null
     */
    public static function manifest(string $kind): ?array
    {
        if (\array_key_exists($kind, self::$manifests)) {
            return self::$manifests[$kind];
        }
        $dir = SITE_ROOT . '/downloads/';
        $m = is_file($dir . $kind . '.php') ? require $dir . $kind . '.php' : null;
        $ok = \is_array($m)
            && \is_string($m['version'] ?? null) && preg_match('/^\d+(\.\d+){1,3}$/', $m['version']) === 1
            && \is_string($m['file'] ?? null) && preg_match('/^[A-Za-z0-9][A-Za-z0-9._-]{0,120}$/', $m['file']) === 1
            && \is_string($m['sha256'] ?? null) && preg_match('/^[0-9a-f]{64}$/', $m['sha256']) === 1
            && is_file($dir . $m['file']);
        if (!$ok) {
            return self::$manifests[$kind] = null;
        }
        $history = [];
        foreach ((array) ($m['history'] ?? []) as $h) {
            if (\is_array($h) && \is_string($h['version'] ?? null)) {
                $history[] = [
                    'version' => $h['version'],
                    'date' => \is_string($h['date'] ?? null) ? $h['date'] : '',
                    'notes' => self::strings($h['notes'] ?? []),
                ];
            }
        }
        return self::$manifests[$kind] = [
            'version' => $m['version'],
            'file' => $m['file'],
            'name' => \is_string($m['name'] ?? null) && preg_match('/^[A-Za-z0-9][A-Za-z0-9._-]{0,120}$/', $m['name']) === 1
                ? $m['name'] : $kind . '-' . $m['version'] . '.zip',
            'sha256' => $m['sha256'],
            'size' => (int) filesize($dir . $m['file']),
            'date' => \is_string($m['date'] ?? null) ? $m['date'] : '',
            'notes' => self::strings($m['notes'] ?? []),
            'history' => $history,
        ];
    }

    /** @return list<string> */
    private static function strings(mixed $value): array
    {
        return array_values(array_filter((array) $value, static fn ($v): bool => \is_string($v) && $v !== ''));
    }

    private static function latest(string $kind): never
    {
        $m = self::manifest($kind);
        if ($m === null) {
            self::json(['error' => 'Noch kein Paket veröffentlicht.'], 404);
        }
        self::json([
            'version' => $m['version'],
            'date' => $m['date'],
            'notes' => $m['notes'],
            'sha256' => $m['sha256'],
            'size' => $m['size'],
            'url' => self::baseUrl() . '/download/' . $kind,
            'page' => self::baseUrl() . ($kind === 'server' ? '/server' : '/'),
            'access' => $kind === 'server' ? self::access() : 'open',
        ]);
    }

    private static function download(string $kind): never
    {
        $m = self::manifest($kind);
        if ($m === null) {
            self::refuse(404, 'Noch kein Paket veröffentlicht.');
        }
        if ($kind === 'server' && !self::unlocked()) {
            if (self::given() !== '') {
                usleep(400000);
            }
            self::refuse(self::access() === 'closed' ? 403 : 401, self::access() === 'closed'
                ? 'Der Download des Servers ist noch nicht freigeschaltet.'
                : 'Für den Download des Servers braucht es einen Einladungscode.');
        }
        $want = $_GET['v'] ?? null;
        if (\is_string($want) && $want !== '' && $want !== $m['version']) {
            self::refuse(404, 'Diese Version gibt es hier nicht mehr. Aktuell ist ' . $m['version'] . '.');
        }

        $path = SITE_ROOT . '/downloads/' . $m['file'];
        header('Content-Type: application/zip');
        header('Content-Disposition: attachment; filename="' . $m['name'] . '"');
        header('Content-Length: ' . $m['size']);
        header('Cache-Control: private, no-store');
        header('X-Robots-Tag: noindex');
        if (strtoupper((string) ($_SERVER['REQUEST_METHOD'] ?? 'GET')) === 'HEAD') {
            exit;
        }
        @set_time_limit(0);
        while (ob_get_level() > 0) {
            ob_end_clean();
        }
        $fh = fopen($path, 'rb');
        if ($fh === false) {
            exit;
        }
        while (!feof($fh) && connection_status() === CONNECTION_NORMAL) {
            $chunk = fread($fh, self::CHUNK);
            if ($chunk === false || $chunk === '') {
                break;
            }
            echo $chunk;
            flush();
        }
        fclose($fh);
        exit;
    }

    /** Absage eines Downloads: im Browser als Seite, sonst als JSON. */
    private static function refuse(int $status, string $message): never
    {
        if (str_contains(strtolower((string) ($_SERVER['HTTP_ACCEPT'] ?? '')), 'text/html')) {
            self::failure($status, $status === 404 ? 'Nicht gefunden' : 'Kein Zugang', $message);
        }
        self::json(['error' => $message], $status);
    }

    // Antworten --------------------------------------------------------------

    /** @param array<string,mixed> $data */
    private static function page(string $view, array $data, int $status = 200): never
    {
        header("Content-Security-Policy: default-src 'none'; script-src 'self'; style-src 'self'; font-src 'self'; "
            . "img-src 'self' data:; form-action 'self'; base-uri 'none'; frame-ancestors 'none'");
        header('X-Frame-Options: DENY');
        $content = self::capture($view, $data);
        $html = self::capture('layout', ['content' => $content] + $data);
        http_response_code($status);
        header('Content-Type: text/html; charset=utf-8');
        // Die Seite haengt am Cookie mit dem Einladungscode: nie gemeinsam zwischenspeichern
        header('Cache-Control: private, no-cache');
        echo $html;
        exit;
    }

    private static function failure(int $status, string $heading, string $message): never
    {
        self::page('error', ['title' => $heading, 'path' => '', 'status' => $status, 'heading' => $heading, 'message' => $message], $status);
    }

    /** @param array<string,mixed> $data */
    private static function json(array $data, int $status = 200): never
    {
        http_response_code($status);
        header('Content-Type: application/json; charset=utf-8');
        header('Cache-Control: no-store');
        echo json_encode($data, JSON_UNESCAPED_UNICODE | JSON_UNESCAPED_SLASHES | JSON_INVALID_UTF8_SUBSTITUTE);
        exit;
    }

    private static function redirect(string $to): never
    {
        http_response_code(303);
        header('Location: ' . $to);
        header('Cache-Control: no-store');
        exit;
    }

    /** @param array<string,mixed> $data */
    private static function capture(string $view, array $data): string
    {
        $file = SITE_ROOT . '/views/' . $view . '.php';
        ob_start();
        try {
            (static function (string $__file, array $__data): void {
                extract($__data, EXTR_SKIP);
                require $__file;
            })($file, $data);
        } catch (\Throwable $e) {
            ob_end_clean();
            throw $e;
        }
        return (string) ob_get_clean();
    }

    // Helfer -----------------------------------------------------------------

    public static function baseUrl(): string
    {
        return rtrim(self::env('BASE_URL', 'https://shot.svx.gg'), '/');
    }

    public static function bytes(int $n): string
    {
        if ($n >= 1048576) {
            return str_replace('.', ',', (string) round($n / 1048576, 1)) . ' MB';
        }
        return max(1, (int) round($n / 1024)) . ' KB';
    }

    /** "2026-12-02" als "2. Dezember 2026". */
    public static function date(string $iso): string
    {
        if (preg_match('/^(\d{4})-(\d{2})-(\d{2})$/', $iso, $m) !== 1 || (int) $m[2] < 1 || (int) $m[2] > 12) {
            return $iso;
        }
        $months = ['Jänner', 'Februar', 'März', 'April', 'Mai', 'Juni', 'Juli', 'August', 'September', 'Oktober',
            'November', 'Dezember'];
        return (int) $m[3] . '. ' . $months[(int) $m[2] - 1] . ' ' . $m[1];
    }

    private static function isHttps(): bool
    {
        if (!empty($_SERVER['HTTPS']) && $_SERVER['HTTPS'] !== 'off') {
            return true;
        }
        return strtolower((string) ($_SERVER['HTTP_X_FORWARDED_PROTO'] ?? '')) === 'https';
    }

    private static function env(string $key, string $default): string
    {
        $v = getenv($key);
        if ($v !== false && $v !== '') {
            return $v;
        }
        $v = self::$env[$key] ?? '';
        return $v !== '' ? $v : $default;
    }

    /** Einfache KEY=VALUE-Zeilen, Kommentare mit #, optionale Anfuehrungszeichen. */
    private static function loadEnv(string $path): void
    {
        $lines = is_file($path) && is_readable($path) ? file($path, FILE_IGNORE_NEW_LINES | FILE_SKIP_EMPTY_LINES) : false;
        foreach ($lines ?: [] as $line) {
            $line = trim($line);
            $eq = strpos($line, '=');
            if ($line === '' || $line[0] === '#' || $eq === false || $eq === 0) {
                continue;
            }
            $value = trim(substr($line, $eq + 1));
            if (\strlen($value) >= 2 && ($value[0] === '"' || $value[0] === "'") && $value[\strlen($value) - 1] === $value[0]) {
                $value = substr($value, 1, -1);
            }
            self::$env[trim(substr($line, 0, $eq))] = $value;
        }
    }
}
