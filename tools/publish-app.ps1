# Legt eine fertig gebaute App fuer die Seite bereit:
#
#   powershell -ExecutionPolicy Bypass -File tools\publish-app.ps1 -Zip C:\Pfad\Shot.zip -Version 1.0 -Notes "Erste Fassung"
#
# Kopiert das ZIP (die signierte Shot.app, in Xcode archiviert und exportiert) nach Web\downloads und schreibt
# die Beschreibung Web\downloads\app.php. Die Seite bietet die App dann unter /download/app an, und Shot findet
# die neue Version ueber /api/app/latest. Aeltere App-Pakete in dem Ordner werden entfernt.

param(
    [Parameter(Mandatory = $true)][string]$Zip,
    [Parameter(Mandatory = $true)][string]$Version,
    [string[]]$Notes = @(),
    [string]$Date = (Get-Date -Format 'yyyy-MM-dd')
)

$ErrorActionPreference = 'Stop'
if ($Version -notmatch '^\d+(\.\d+){1,3}$') { throw 'Version wie 1.0 oder 1.2.3 angeben' }
if (-not (Test-Path -LiteralPath $Zip)) { throw "Datei fehlt: $Zip" }

$out = Join-Path (Split-Path -Parent $PSScriptRoot) 'Web\downloads'
New-Item -ItemType Directory -Force $out | Out-Null

$name = "Shot-$Version.zip"
$target = Join-Path $out $name
Copy-Item -LiteralPath $Zip -Destination $target -Force

$manifest = [ordered]@{
    version = $Version
    file    = $name
    name    = $name
    sha256  = (Get-FileHash -LiteralPath $target -Algorithm SHA256).Hash.ToLower()
    date    = $Date
    notes   = @($Notes)
}
$json = ConvertTo-Json -InputObject $manifest -Depth 4 -Compress
$b64 = [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($json))
$php = "<?php`n`n// Beschreibung des App-Pakets, erzeugt von tools/publish-app.ps1. Nicht von Hand aendern.`nreturn json_decode((string) base64_decode('$b64'), true);`n"
[IO.File]::WriteAllText((Join-Path $out 'app.php'), $php, (New-Object Text.UTF8Encoding($false)))

Get-ChildItem -LiteralPath $out -Filter 'Shot-*.zip' | Where-Object { $_.Name -ne $name } | Remove-Item -Force

Write-Host "App $Version liegt in $target"
