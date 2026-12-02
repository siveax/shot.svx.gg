<?php
/**
 * Kasten "Shot-Server laden", auf der Startseite und auf der Seite zum Server.
 *
 * @var string $path
 * @var string $access  open, code oder closed
 * @var bool $unlocked
 * @var bool $wrong
 * @var array<string,mixed>|null $server
 */

use Shot\Icon;
use Shot\Site;
?>
<?php if ($server === null): ?>
      <p class="get-state">Noch kein Paket veröffentlicht.</p>
<?php else: ?>
      <p class="get-version">Version <?= e($server['version']) ?><?= $server['date'] !== '' ? ', ' . e(Site::date($server['date'])) : '' ?>, <?= e(Site::bytes($server['size'])) ?></p>
<?php if ($unlocked): ?>
      <p><a class="btn btn-primary" href="/download/server"><?= Icon::svg('download') ?><span>Server laden</span></a></p>
      <p class="get-sum">SHA-256 <code><?= e($server['sha256']) ?></code></p>
<?php elseif ($access === 'closed'): ?>
      <p class="get-state"><?= Icon::svg('lock') ?><span>Der Download ist noch nicht freigeschaltet.</span></p>
<?php else: ?>
      <form class="code" method="post" action="/code">
        <input type="hidden" name="back" value="<?= e($path) ?>">
        <label class="code-label" for="code">Einladungscode</label>
        <div class="code-row">
          <input class="input" id="code" name="code" type="text" required minlength="12" maxlength="200" autocomplete="off" autocapitalize="off" spellcheck="false"<?= $wrong ? ' aria-invalid="true" aria-describedby="code-error"' : '' ?>>
          <button class="btn btn-primary" type="submit"><?= Icon::svg('lock') ?><span>Freischalten</span></button>
        </div>
<?php if ($wrong): ?>
        <p class="code-error" id="code-error" role="alert">Dieser Code gilt nicht. Groß- und Kleinschreibung zählen.</p>
<?php endif; ?>
        <p class="code-hint">Den Code bekommst du von dem, der dir Shot gezeigt hat.</p>
      </form>
<?php endif; ?>
<?php endif; ?>
