<?php
/**
 * Fehlerseite.
 *
 * @var int $status
 * @var string $heading
 * @var string $message
 */

use Shot\Icon;
?>
<section class="wrap lone">
  <p class="lone-code"><?= (int) $status ?></p>
  <h1 class="lone-title"><?= e($heading) ?></h1>
  <p class="lone-text"><?= e($message) ?></p>
  <p><a class="btn" href="/"><?= Icon::svg('home') ?><span>Zur Startseite</span></a></p>
</section>
