$ErrorActionPreference = 'Stop'
$projectDir = Split-Path -Parent $PSScriptRoot
Set-Location -LiteralPath $projectDir
$nodeCommand = Get-Command node -ErrorAction SilentlyContinue
$nodePath = if ($nodeCommand) { $nodeCommand.Source } else { Join-Path $env:USERPROFILE '.cache\codex-runtimes\codex-primary-runtime\dependencies\node\bin\node.exe' }
if (-not (Test-Path -LiteralPath $nodePath)) { throw 'Install Node.js 22 and add it to PATH.' }
$env:PATH = (Split-Path -Parent $nodePath) + ';' + $env:PATH
if (-not (Get-Command java -ErrorAction SilentlyContinue)) {
    $localJava = Get-ChildItem -LiteralPath (Join-Path $projectDir '.tools/java') -Directory -ErrorAction SilentlyContinue | Select-Object -First 1
    if (-not $localJava) { throw 'Install Java 21 and add java to PATH.' }
    $env:PATH = (Join-Path $localJava.FullName 'bin') + ';' + $env:PATH
}
$env:DEBUG = ''
$env:FIREBASE_EMULATORS_PATH = Join-Path $projectDir '.tools/firebase-emulators'
& $nodePath functions/node_modules/firebase-tools/lib/bin/firebase.js emulators:exec --only firestore --project demo-myhero 'node --test --test-concurrency=1 functions/test/rules.emulator.js functions/test/storage.emulator.js'
exit $LASTEXITCODE
