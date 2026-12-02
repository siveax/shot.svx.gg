<?php

declare(strict_types=1);

namespace Shot;

/**
 * Linien-Symbole von Lucide (lucide-static 0.469.0) als Inline-SVG: 24er Raster, Strich 2, Farbe ueber
 * currentColor.
 *
 * Lucide, ISC-Lizenz: Copyright (c) for portions of Lucide are held by Cole Bemis 2013-2022 as part of
 * Feather (MIT). All other copyright (c) for Lucide are held by Lucide Contributors 2022.
 */
final class Icon
{
    private const PATHS = [
        'download' => '<path d="M21 15v4a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2v-4"/><polyline points="7 10 12 15 17 10"/><line x1="12" x2="12" y1="15" y2="3"/>',
        'external' => '<path d="M15 3h6v6"/><path d="M10 14 21 3"/><path d="M18 13v6a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2V8a2 2 0 0 1 2-2h6"/>',
        'copy' => '<rect width="14" height="14" x="8" y="8" rx="2" ry="2"/><path d="M4 16c-1.1 0-2-.9-2-2V4c0-1.1.9-2 2-2h10c1.1 0 2 .9 2 2"/>',
        'check' => '<path d="M20 6 9 17l-5-5"/>',
        'lock' => '<rect width="18" height="11" x="3" y="11" rx="2" ry="2"/><path d="M7 11V7a5 5 0 0 1 10 0v4"/>',
        'home' => '<path d="M15 21v-8a1 1 0 0 0-1-1h-4a1 1 0 0 0-1 1v8"/><path d="M3 10a2 2 0 0 1 .709-1.528l7-5.999a2 2 0 0 1 2.582 0l7 5.999A2 2 0 0 1 21 10v9a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2z"/>',
    ];

    public static function svg(string $name, string $class = ''): string
    {
        return '<svg class="icon' . ($class !== '' ? ' ' . $class : '') . '" viewBox="0 0 24 24" fill="none" '
            . 'stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" '
            . 'aria-hidden="true" focusable="false">' . (self::PATHS[$name] ?? '') . '</svg>';
    }

    /** Bildmarke: blaue Flaeche, darin Ausschnitt-Ecken wie bei einem Screenshot. */
    public static function logo(string $class = 'mark'): string
    {
        return '<svg class="' . $class . '" viewBox="0 0 32 32" aria-hidden="true" focusable="false">'
            . '<defs><linearGradient id="shot-mark" x1="0" y1="0" x2="1" y2="1">'
            . '<stop offset="0" stop-color="#7AA7F7"/><stop offset="1" stop-color="#3C6CD8"/></linearGradient></defs>'
            . '<rect width="32" height="32" rx="9.3" fill="url(#shot-mark)"/>'
            . '<path d="M9.5 14v-2.5a2 2 0 0 1 2-2H14M18 9.5h2.5a2 2 0 0 1 2 2V14M22.5 18v2.5a2 2 0 0 1-2 2H18M14 22.5h-2.5a2 2 0 0 1-2-2V18" '
            . 'fill="none" stroke="#fff" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round"/>'
            . '<circle cx="16" cy="16" r="1.9" fill="#fff"/></svg>';
    }
}
