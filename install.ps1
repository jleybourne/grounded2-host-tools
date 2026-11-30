# Copies HostTools into an existing UE4SS install for Grounded 2 and enables it.
param([string]$GameDir = "D:\Games\Steam\steamapps\common\Grounded2")
$mods = Join-Path $GameDir "Augusta\Binaries\Win64\ue4ss\Mods"
if (-not (Test-Path $mods)) { throw "UE4SS not found at $mods. Install UE4SS v4 first." }
$dest = Join-Path $mods "HostTools"
if (Test-Path $dest) { Remove-Item -Recurse -Force $dest }
Copy-Item -Recurse (Join-Path $PSScriptRoot "HostTools") $dest
$list = Join-Path $mods "mods.txt"
$text = Get-Content $list -Raw
if ($text -notmatch "(?m)^HostTools\s*:") {
    $text = $text -replace "(?m)^; Built-in keybinds", "HostTools : 1`r`n`r`n; Built-in keybinds"
    Set-Content -Path $list -Value $text -Encoding utf8 -NoNewline
}
Write-Host "Installed HostTools to $dest"
