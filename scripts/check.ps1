$ErrorActionPreference = 'Stop'
Set-Location -LiteralPath (Split-Path -Parent $PSScriptRoot)
$flutterCommand = Get-Command flutter -ErrorAction SilentlyContinue
$flutterPath = if ($flutterCommand) { $flutterCommand.Source } else { Join-Path $env:USERPROFILE 'flutter\bin\flutter.bat' }
& $flutterPath analyze
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
& $flutterPath test
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
$nodeCommand = Get-Command node -ErrorAction SilentlyContinue
$nodePath = if ($nodeCommand) { $nodeCommand.Source } else { Join-Path $env:USERPROFILE '.cache\codex-runtimes\codex-primary-runtime\dependencies\node\bin\node.exe' }
& $nodePath --test functions/test/core.test.js functions/test/metrics.test.js
exit $LASTEXITCODE
