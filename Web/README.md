# Seite von Shot

Die Seite unter `https://shot.svx.gg`: stellt die App vor, erklärt die Einrichtung des Upload-Servers und gibt die
Pakete heraus. App und Server fragen hier nach neuen Versionen. PHP 8.1 oder neuer, keine Datenbank, kein Composer.

## Aufbau

```
Web/
  bootstrap.php     Autoloader, Fehlerbehandlung
  .env.example      Vorlage für die .env (die echte .env nie ins Repo)
  .htaccess         leitet alles nach public/, falls das Docroot auf diesen Ordner zeigt
  public/           Docroot
    index.php       Front-Controller
    assets/         site.css, site.js, fonts/ (Lexend, lädt tools/fonts.sh, nicht im Repo)
  src/
    Site.php        Adressen, Einladungscode, Download, Versionen
    Icon.php        Symbole und Bildmarke
  views/            layout, home (Startseite), server (Einrichtung), error
  downloads/        Pakete und ihre Beschreibungen (nicht im Repo, nur die .htaccess)
```

## Adressen

| Adresse | Inhalt |
|---|---|
| `/` | Startseite: App, Tastenkürzel, Laden |
| `/server` | Einrichtung des Upload-Servers, Aktualisieren, Versionen |
| `/download/app` | App als ZIP |
| `/download/server` | Server-Paket als ZIP, je nach `DOWNLOAD_ACCESS` nur mit Einladungscode |
| `/api/app/latest` | neueste Version der App: `version`, `date`, `notes`, `sha256`, `size`, `url` |
| `/api/server/latest` | dasselbe für den Server, dazu `access` (`open`, `code` oder `closed`) |

## Einladungscode

Vorgabe ist `DOWNLOAD_ACCESS=code`: Das Server-Paket bekommt nur, wer einen Code aus `DOWNLOAD_CODE` hat (mehrere
mit Komma, jeder mindestens 12 Zeichen). Ohne hinterlegten Code ist der Download zu. Freunde bekommen den Link
`https://shot.svx.gg/?code=<Code>`; die Seite merkt sich den Code in einem Cookie. Denselben Code tragen sie als
`UPDATE_CODE` in die `.env` ihres Servers ein, dann spielt dessen Verwaltung neue Versionen selbst ein
(`Authorization: Bearer <Code>`). `DOWNLOAD_ACCESS=open` gibt das Paket für alle frei. Die App ist immer frei.

Wer das Paket hat, kann den Quelltext des Servers lesen: PHP wird als Quelltext ausgeliefert.

## Pakete bereitlegen

Die Pakete liegen in `downloads/`, außerhalb des Docroots, und kommen nur über PHP heraus. Zu jedem gehört eine
Beschreibung (`app.php`, `server.php`), die ein Skript schreibt:

- App: `powershell -ExecutionPolicy Bypass -File tools\publish-app.ps1 -Zip <Shot.zip> -Version 1.0 -Notes "..."`
- Server: das Paket-Skript beim Quelltext des Servers. Es legt `shot-server-<Version>-<Zufall>.zip` und
  `server.php` hierher.

Danach lädt der Upload den Ordner mit auf den Webserver. Ohne Beschreibung zeigt die Seite "Noch kein Paket".

## Einrichtung

1. Das Dokumentenverzeichnis der Domain auf `public/` stellen. Zeigt es auf den Ordner selbst, leitet die
   `.htaccess` dort alles nach `public/` weiter.
2. `.env.example` nach `.env` kopieren und `DOWNLOAD_CODE` setzen.
3. `sh tools/fonts.sh` (im Projektordner) legt die Schrift nach `public/assets/fonts`.

## Lokal testen

```
php -S 127.0.0.1:8098 -t Web/public router.php
```

`php -S` liest keine `.htaccess`; ein kleiner Router außerhalb von `Web/` muss echte Dateien unter `public/`
durchreichen und alles andere an `index.php` geben.
