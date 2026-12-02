<?php
/**
 * Einrichtung des Upload-Servers.
 *
 * @var string $path
 * @var string $access
 * @var bool $unlocked
 * @var bool $wrong
 * @var array<string,mixed>|null $server
 */

use Shot\Icon;

$copy = static fn (): string => '<button class="copy" type="button" data-copy aria-label="Kopieren">'
    . Icon::svg('copy', 'i-main') . Icon::svg('check', 'i-done') . '</button>';

$nginx = <<<'CONF'
server {
    listen 443 ssl;
    server_name cdn.example.org;
    root /var/www/shot-server/public;
    client_max_body_size 520m;

    # Punktdateien nie ausliefern, Let's Encrypt ausgenommen
    location ~ /\.(?!well-known) { deny all; }

    # Echte Dateien direkt, alles andere an index.php
    location / { try_files $uri /index.php$is_args$args; }

    location = /index.php {
        include fastcgi_params;
        fastcgi_param SCRIPT_FILENAME $document_root/index.php;
        fastcgi_pass unix:/run/php/php-fpm.sock;
        fastcgi_read_timeout 600;
    }
}
CONF;
?>
<section class="wrap page-head">
  <h1 class="page-title">Eigenen Server einrichten</h1>
  <p class="lead">Der Shot-Server nimmt deine Aufnahmen, Dateien und Texte an und zeigt sie unter einem Link, den nur kennt, wem du ihn schickst. Dazu gibt es Kurzlinks und eine Verwaltung im Browser. Er läuft auf gewöhnlichem Webspace: PHP ab 8.1, keine Datenbank.</p>
</section>

<section class="wrap block" id="laden">
  <h2 class="h2">Paket laden</h2>
  <article class="get get-wide">
<?php require __DIR__ . '/_server-download.php'; ?>
  </article>
</section>

<section class="wrap block">
  <h2 class="h2">Was du brauchst</h2>
  <dl class="rows">
    <div class="row"><dt>Webspace</dt><dd>Mit eigener Domain oder Subdomain und HTTPS, zum Beispiel <code>cdn.example.org</code>.</dd></div>
    <div class="row"><dt>PHP</dt><dd>8.1 oder neuer mit der Erweiterung <code>fileinfo</code>. Für Vorschaubilder in der Verwaltung dazu <code>gd</code>, für das Aktualisieren auf Knopfdruck <code>zip</code>.</dd></div>
    <div class="row"><dt>Webserver</dt><dd>Am einfachsten Apache mit <code>mod_rewrite</code>, so wie die meisten Hoster ihn anbieten. Für nginx steht unten ein Beispiel.</dd></div>
  </dl>
</section>

<section class="wrap block">
  <h2 class="h2">Einrichten</h2>
  <ol class="steps">
    <li>
      <h3>Paket entpacken und hochladen</h3>
      <p>Lade den Inhalt des Pakets in den Ordner deiner Domain auf dem Webspace.</p>
    </li>
    <li>
      <h3>Dokumentenverzeichnis auf <code>public/</code> stellen</h3>
      <p>Geht das bei deinem Hoster nicht, lass es auf dem Ordner selbst. Die mitgelieferte <code>.htaccess</code> leitet dann alles nach <code>public/</code> weiter, Code und Einstellungen bleiben unerreichbar.</p>
    </li>
    <li>
      <h3>Token erzeugen</h3>
      <p>Das Token ist der Schlüssel zu deinem Server. Einer dieser Befehle erzeugt eins:</p>
      <div class="code-box"><pre><code>php -r "echo bin2hex(random_bytes(32));"</code></pre><?= $copy() ?></div>
      <div class="code-box"><pre><code>openssl rand -hex 32</code></pre><?= $copy() ?></div>
    </li>
    <li>
      <h3><code>.env</code> anlegen</h3>
      <p>Kopiere <code>.env.example</code> nach <code>.env</code> (neben <code>bootstrap.php</code>) und trage mindestens das ein:</p>
      <div class="code-box"><pre><code>UPLOAD_TOKEN=dein-token
BASE_URL=https://cdn.example.org</code></pre><?= $copy() ?></div>
      <p>Mit <code>ADMIN_PASSWORD</code> bekommt die Verwaltung ein eigenes Passwort, mit <code>UPDATE_CODE</code> (dein Einladungscode) spielt sie neue Versionen selbst ein.</p>
    </li>
    <li>
      <h3>Schreibrechte prüfen</h3>
      <p>Der Server legt den Ordner <code>storage/</code> beim ersten Upload selbst an. Dafür muss PHP in den Ordner mit <code>bootstrap.php</code> schreiben dürfen. Sonst <code>storage/</code> von Hand anlegen und für PHP freigeben.</p>
    </li>
    <li>
      <h3>Verbindung testen</h3>
      <div class="code-box"><pre><code>curl -H "Authorization: Bearer dein-token" https://cdn.example.org/api/ping</code></pre><?= $copy() ?></div>
      <p>Kommt eine Antwort mit <code>"ok":true</code>, läuft der Server.</p>
    </li>
    <li>
      <h3>In Shot eintragen</h3>
      <p>Einstellungen, Upload-Server: Adresse und Token. Shot prüft die Verbindung sofort und zeigt den Stand an.</p>
    </li>
  </ol>
  <p class="aside">Das Token gibst du nicht weiter: Wer es hat, kann hochladen, löschen und sich in der Verwaltung anmelden. Jeder Server hat sein eigenes.</p>
</section>

<section class="wrap block">
  <h2 class="h2">Gut zu wissen</h2>
  <dl class="rows">
    <div class="row"><dt>Verwaltung</dt><dd>Unter <code>/admin</code>: alle Dateien mit Suche und Vorschau, Kurzlinks, Stand des Servers. Aus Shot heraus öffnet sie sich ohne Anmeldung über einen Einmal-Link.</dd></div>
    <div class="row"><dt>Größe der Uploads</dt><dd>Voreingestellt sind 512 MB (<code>public/.user.ini</code> und <code>MAX_UPLOAD_MB</code>). Setzt dein Hoster kleinere Grenzen, gilt der kleinere Wert.</dd></div>
    <div class="row"><dt>Sichern</dt><dd>Alles Eigene liegt in <code>storage/</code> und <code>.env</code>. Wer diese beiden sichert, hat alles.</dd></div>
    <div class="row"><dt>Alte Links</dt><dd>Wer vorher mit ShareX oder Ähnlichem hochgeladen hat, legt die alten Dateien in einen Ordner außerhalb des Docroots und trägt ihn als <code>LEGACY_DIR</code> ein. Die alten Links gehen dann weiter.</dd></div>
    <div class="row"><dt>Mehr Einzelheiten</dt><dd>Die <code>README.md</code> im Paket beschreibt Schnittstelle, Kurzlinks, Verwaltung und das lokale Testen.</dd></div>
  </dl>
</section>

<section class="wrap block">
  <h2 class="h2">nginx statt Apache</h2>
  <p class="lead">Ein Beispiel mit PHP-FPM. Pfade und Socket passt du an deinen Server an.</p>
  <div class="code-box"><pre><code><?= e($nginx) ?></code></pre><?= $copy() ?></div>
</section>

<section class="wrap block" id="aktualisieren">
  <h2 class="h2">Aktualisieren</h2>
  <dl class="rows">
    <div class="row"><dt>Auf Knopfdruck</dt><dd>Die Verwaltung fragt höchstens einmal am Tag hier nach einer neuen Version. Im Reiter Server spielst du sie mit einem Klick ein, wenn <code>UPDATE_CODE</code> in der <code>.env</code> steht und PHP die Dateien des Servers überschreiben darf.</dd></div>
    <div class="row"><dt>Von Hand</dt><dd>Neues Paket laden, entpacken und die Dateien auf dem Webspace ersetzen. <code>.env</code> und <code>storage/</code> sind im Paket nicht enthalten und bleiben, wie sie sind.</dd></div>
    <div class="row"><dt>Abschalten</dt><dd><code>UPDATE_URL=off</code> in der <code>.env</code>: Dann fragt dein Server nirgends nach.</dd></div>
  </dl>
</section>

<?php if ($server !== null && $server['history'] !== []): ?>
<section class="wrap block">
  <h2 class="h2">Versionen</h2>
  <div class="log">
<?php foreach ($server['history'] as $h): ?>
    <article class="log-item">
      <h3><?= e($h['version']) ?><?php if ($h['date'] !== ''): ?> <span><?= e(\Shot\Site::date($h['date'])) ?></span><?php endif; ?></h3>
      <ul>
<?php foreach ($h['notes'] as $note): ?>
        <li><?= e($note) ?></li>
<?php endforeach; ?>
      </ul>
    </article>
<?php endforeach; ?>
  </div>
</section>
<?php endif; ?>
