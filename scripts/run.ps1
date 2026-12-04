# Runs PinGames. Extra arguments are passed to the game, e.g.:
#   scripts/run.ps1 --layout=windowed --game=breakout
# Godot binary: $env:GODOT_BIN, else the default path below.
$ErrorActionPreference = 'Stop'
$godot = $env:GODOT_BIN
if (-not $godot) { $godot = 'C:\Users\Phoenixfox\Dev\Godot\Godot_v4.7.2-stable_win64_console.exe' }
$root = Split-Path -Parent $PSScriptRoot
if (-not (Test-Path (Join-Path $root '.godot'))) {
    & $godot --headless --path $root --import
}
# D-759: a test run's temporary override.cfg (scripts/dev_run.sh) would start
# this game off the desktop, without focus: never run with one.
$override = Join-Path $root 'override.cfg'
if ((Test-Path $override) -and (Select-String -Path $override -Pattern 'dev_run.sh' -Quiet)) {
    Remove-Item $override -Force
    Write-Host 'Removed a test run''s override.cfg (D-759).'
}
& $godot --path $root -- @args
exit $LASTEXITCODE
