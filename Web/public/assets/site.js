/* Seite von Shot: Massangabe der Auswahl im Kopf, Kopieren der Befehle. Ohne Abhaengigkeiten. */
(function () {
  'use strict';

  document.documentElement.classList.add('js');

  // Die Auswahl im Kopf zeigt ihre echte Groesse in Pixeln, wie beim Aufnehmen
  var shot = document.querySelector('[data-shot]');
  var size = document.querySelector('[data-size]');
  if (shot && size) {
    var measure = function () {
      var r = shot.getBoundingClientRect();
      size.textContent = Math.round(r.width) + ' x ' + Math.round(r.height);
    };
    measure();
    if ('ResizeObserver' in window) {
      new ResizeObserver(measure).observe(shot);
    } else {
      window.addEventListener('resize', measure);
    }
  }

  // Befehle kopieren
  var fallback = function (text) {
    var area = document.createElement('textarea');
    area.value = text;
    area.setAttribute('readonly', '');
    area.style.position = 'fixed';
    area.style.opacity = '0';
    document.body.appendChild(area);
    area.select();
    var ok = false;
    try { ok = document.execCommand('copy'); } catch (e) { ok = false; }
    document.body.removeChild(area);
    return ok;
  };
  document.addEventListener('click', function (ev) {
    var btn = ev.target.closest ? ev.target.closest('[data-copy]') : null;
    if (!btn) { return; }
    var code = btn.parentNode.querySelector('code');
    if (!code) { return; }
    var text = code.textContent;
    var done = function () {
      btn.classList.add('is-done');
      window.setTimeout(function () { btn.classList.remove('is-done'); }, 1400);
    };
    if (navigator.clipboard && navigator.clipboard.writeText) {
      navigator.clipboard.writeText(text).then(done, function () { if (fallback(text)) { done(); } });
    } else if (fallback(text)) {
      done();
    }
  });
})();
