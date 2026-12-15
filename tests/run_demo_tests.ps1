$ErrorActionPreference = 'Stop'
$godot = 'F:\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe'
$proj = (Resolve-Path "$PSScriptRoot\..").Path
& $godot --headless --path $proj --fixed-fps 60 --script "$proj\tests\run_demo_tests.gd"
exit $LASTEXITCODE
