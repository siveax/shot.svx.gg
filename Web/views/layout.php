<?php
/**
 * Seitenrahmen.
 *
 * @var string $content
 * @var string $title
 * @var string $path
 */

use Shot\Icon;
use Shot\Site;

$here = static fn (string $p): string => $path === $p ? ' aria-current="page"' : '';
?><!doctype html>
<html lang="de">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title><?= e($title === 'Shot' ? 'Shot - Bildschirmfotos für den Mac' : $title . ' - Shot') ?></title>
<meta name="description" content="Shot nimmt am Mac Bereich, Fenster oder Bildschirm auf, markiert im Editor und lädt auf den eigenen Server hoch. Der Link liegt danach in der Zwischenablage.">
<meta name="theme-color" content="#151515">
<meta name="color-scheme" content="dark">
<link rel="icon" href="<?= e(asset('favicon.ico')) ?>" sizes="32x32">
<link rel="icon" href="<?= e(asset('favicon.svg')) ?>" type="image/svg+xml">
<link rel="stylesheet" href="<?= e(asset('assets/site.css')) ?>">
<script src="<?= e(asset('assets/site.js')) ?>" defer></script>
</head>
<body>
<a class="skip" href="#inhalt">Zum Inhalt</a>
<header class="top">
  <div class="wrap top-in">
    <a class="brand" href="/"><?= Icon::logo() ?><span>Shot</span></a>
    <nav class="nav" aria-label="Seiten">
      <a href="/#funktionen">Funktionen</a>
      <a href="/#kuerzel">Tastenkürzel</a>
      <a href="/server"<?= $here('/server') ?>>Server</a>
      <a href="/#laden">Laden</a>
    </nav>
  </div>
</header>
<main id="inhalt"><?= $content ?></main>
<footer class="foot">
  <div class="wrap foot-in">
    <p>Shot ist ein privates Projekt, gebaut für Freunde.</p>
    <a href="<?= e(Site::REPO) ?>" rel="noopener">Quelltext der App auf GitHub</a>
  </div>
</footer>
</body>
</html>
