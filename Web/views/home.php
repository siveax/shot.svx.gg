<?php
/**
 * Startseite.
 *
 * @var string $path
 * @var string $access
 * @var bool $unlocked
 * @var bool $wrong
 * @var array<string,mixed>|null $app
 * @var array<string,mixed>|null $server
 */

use Shot\Icon;
use Shot\Site;

$features = [
    ['Aufnehmen', 'Bereich, Fenster oder ganzer Bildschirm. Die Auswahl friert das Bild ein, hebt das Fenster unter der Maus hervor und zeigt eine Lupe mit Farbwert.'],
    ['Editor', 'Pfeil, Linie, Rechteck, Ellipse, Stift, Marker, Text und Nummern. Verpixeln, zuschneiden, zoomen.'],
    ['Danach', 'Das Bild liegt in der Zwischenablage und als PNG im Ordner Bilder/Shot, nach Monaten sortiert.'],
    ['Verlauf', 'Alle Aufnahmen und Uploads als Karten mit Vorschau. Doppelklick öffnet den Editor.'],
    ['Menüleiste', 'Ein Symbol mit Schnellzugriff. Das Fenster zu schließen beendet Shot nicht.'],
    ['Hochladen', 'Mit eigenem Server: Aufnahmen, Dateien und Text hochladen, Adressen kürzen, Link kopieren. Im Finder per Rechtsklick über Dienste.'],
];

$keys = [
    ['Bereich aufnehmen', ['Umschalt', 'Befehl', '2']],
    ['Bereich aufnehmen und bearbeiten', ['Control', 'Umschalt', 'Befehl', '2']],
    ['Bildschirm aufnehmen', ['Umschalt', 'Befehl', '1']],
    ['Aktives Fenster aufnehmen', ['Wahl', 'Umschalt', 'Befehl', '1']],
    ['Bereich aufnehmen und hochladen', ['Wahl', 'Umschalt', 'Befehl', '2']],
    ['Letzte Aufnahme hochladen', ['Wahl', 'Umschalt', 'Befehl', 'U']],
    ['Zwischenablage hochladen', ['Control', 'Wahl', 'Befehl', 'U']],
    ['Link aus der Zwischenablage kürzen', ['Control', 'Wahl', 'Befehl', 'K']],
];
?>
<section class="hero">
  <div class="wrap">
    <div class="shot" data-shot>
      <span class="guide guide-t" aria-hidden="true"></span>
      <span class="guide guide-b" aria-hidden="true"></span>
      <span class="guide guide-l" aria-hidden="true"></span>
      <span class="guide guide-r" aria-hidden="true"></span>
      <span class="corner corner-tl" aria-hidden="true"></span>
      <span class="corner corner-tr" aria-hidden="true"></span>
      <span class="corner corner-bl" aria-hidden="true"></span>
      <span class="corner corner-br" aria-hidden="true"></span>
      <div class="shot-in">
        <h1 class="hero-title">Aufnehmen, markieren, Link schicken.</h1>
        <p class="hero-text">Shot ist eine Screenshot-App für den Mac. Sie nimmt auf, was du auswählst, öffnet auf Wunsch den Editor und lädt die Aufnahme auf deinen eigenen Server. Der Link liegt dann schon in der Zwischenablage.</p>
        <p class="hero-actions">
          <a class="btn btn-primary" href="#laden"><?= Icon::svg('download') ?><span>Shot laden</span></a>
          <a class="btn" href="/server">Eigenen Server einrichten</a>
        </p>
      </div>
      <span class="size" data-size aria-hidden="true"></span>
    </div>
  </div>
</section>

<section class="wrap block" id="funktionen">
  <h2 class="h2">Was Shot kann</h2>
  <dl class="rows">
<?php foreach ($features as [$name, $text]): ?>
    <div class="row"><dt><?= e($name) ?></dt><dd><?= e($text) ?></dd></div>
<?php endforeach; ?>
  </dl>
  <p class="aside">Ohne Server bleibt alles auf deinem Mac: aufnehmen, bearbeiten, kopieren, sichern. Shot blendet dann aus, was hochladen würde.</p>
</section>

<section class="wrap block" id="kuerzel">
  <h2 class="h2">Tastenkürzel</h2>
  <p class="lead">Sie gelten im ganzen System und lassen sich in den Einstellungen frei belegen. Umschalt+Befehl+3, 4 und 5 bleiben bei macOS.</p>
  <table class="keys">
    <tbody>
<?php foreach ($keys as [$action, $combo]): ?>
      <tr>
        <th scope="row"><?= e($action) ?></th>
        <td><?php foreach ($combo as $k): ?><kbd><?= e($k) ?></kbd><?php endforeach; ?></td>
      </tr>
<?php endforeach; ?>
    </tbody>
  </table>
</section>

<section class="wrap block" id="laden">
  <h2 class="h2">Laden</h2>
  <div class="gets">
    <article class="get">
      <h3 class="get-title">Shot für macOS</h3>
      <p class="get-text">Die App. Braucht macOS 15 oder neuer.</p>
<?php if ($app !== null): ?>
      <p class="get-version">Version <?= e($app['version']) ?><?= $app['date'] !== '' ? ', ' . e(Site::date($app['date'])) : '' ?>, <?= e(Site::bytes($app['size'])) ?></p>
      <p><a class="btn btn-primary" href="/download/app"><?= Icon::svg('download') ?><span>Shot laden</span></a></p>
      <p class="get-sum">SHA-256 <code><?= e($app['sha256']) ?></code></p>
      <p class="get-note">Entpacken, Shot in den Ordner Programme ziehen und starten. Beim ersten Aufnehmen fragt macOS nach der Erlaubnis für Bildschirmaufnahmen; danach Shot einmal neu starten.</p>
<?php else: ?>
      <p class="get-state">Eine fertige App gibt es hier noch nicht. Bis dahin: Quelltext laden und in Xcode bauen.</p>
<?php endif; ?>
      <p><a class="link" href="<?= e(Site::REPO) ?>" rel="noopener"><?= Icon::svg('external') ?><span>Quelltext auf GitHub</span></a></p>
    </article>

    <article class="get">
      <h3 class="get-title">Shot-Server</h3>
      <p class="get-text">Der Upload-Server zum Selbsthosten. PHP ab 8.1, keine Datenbank.</p>
<?php require __DIR__ . '/_server-download.php'; ?>
      <p><a class="link" href="/server">Einrichtung Schritt für Schritt</a></p>
    </article>
  </div>
</section>

<section class="wrap block">
  <h2 class="h2">Aktuell bleiben</h2>
  <dl class="rows">
    <div class="row"><dt>App</dt><dd>In den Einstellungen unter Info sucht Shot nach einer neuen Version und führt dich zum Download.</dd></div>
    <div class="row"><dt>Server</dt><dd>Die Verwaltung deines Servers zeigt im Reiter Server, wenn es eine neue Version gibt, und spielt sie auf Knopfdruck ein. Deine Dateien, Kurzlinks und Einstellungen bleiben, wie sie sind.</dd></div>
  </dl>
</section>
