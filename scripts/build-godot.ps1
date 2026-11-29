# Test ed esportazione di release\PinballStudio3D.exe (un solo file). Richiede Godot in tools\godot.
param([switch]$SkipTests)
$ErrorActionPreference = 'Continue'
Set-Location (Split-Path $PSScriptRoot)

$godot = Get-ChildItem tools\godot\Godot_v*_win64_console.exe -ErrorAction SilentlyContinue | Select-Object -First 1
if (-not $godot) { Write-Error 'Godot non trovato in tools\godot (vedi README).'; exit 1 }

& $godot.FullName --headless --path godot --import | Out-Null
if (-not $SkipTests) {
    & $godot.FullName --headless --fixed-fps 60 --path godot -s tests/run_tests.gd
    if ($LASTEXITCODE -ne 0) { Write-Error 'Test falliti: esportazione annullata.'; exit 1 }
}

New-Item -ItemType Directory -Force release | Out-Null
Remove-Item release\PinballStudio3D.exe -ErrorAction SilentlyContinue
& $godot.FullName --headless --path godot --export-release Windows ..\release\PinballStudio3D.exe
if ($LASTEXITCODE -ne 0 -or -not (Test-Path release\PinballStudio3D.exe)) { Write-Error 'Esportazione fallita.'; exit 1 }
Get-Item release\PinballStudio3D.exe | Select-Object FullName, @{ n = 'MB'; e = { [math]::Round($_.Length / 1MB, 1) } }
