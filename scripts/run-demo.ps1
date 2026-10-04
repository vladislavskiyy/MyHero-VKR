param([string]$Device = 'chrome')
$ErrorActionPreference = 'Stop'
$projectDir = Split-Path -Parent $PSScriptRoot
Set-Location -LiteralPath $projectDir
$flutterCommand = Get-Command flutter -ErrorAction SilentlyContinue
$flutterPath = if ($flutterCommand) { $flutterCommand.Source } else { Join-Path $env:USERPROFILE 'flutter\bin\flutter.bat' }
if (-not (Test-Path -LiteralPath $flutterPath)) { throw 'Install Flutter or add flutter to PATH.' }
& $flutterPath pub get
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
& $flutterPath run -d $Device --dart-define=DEMO_MODE=true
exit $LASTEXITCODE
