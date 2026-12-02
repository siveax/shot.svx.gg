<?php

declare(strict_types=1);

/**
 * Front-Controller: jede Anfrage, die keine echte Datei unter public/ ist,
 * landet hier (siehe .htaccess). Die Pakete liegen ausserhalb von public/ und
 * kommen nur ueber diesen Weg heraus.
 */

require \dirname(__DIR__) . '/bootstrap.php';

\Shot\Site::run();
