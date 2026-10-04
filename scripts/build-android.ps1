param(
    [ValidateSet('debug', 'release')]
    [string]$Mode = 'debug',
    [string]$FirebaseConfig = ''
)

$ErrorActionPreference = 'Stop'
$projectDir = Split-Path -Parent $PSScriptRoot
Set-Location -LiteralPath $projectDir
$env:DEBUG = ''
$flutterCommand = Get-Command flutter -ErrorAction SilentlyContinue
$flutterPath = if ($flutterCommand) { $flutterCommand.Source } else { Join-Path $env:USERPROFILE 'flutter/bin/flutter.bat' }
if (-not (Test-Path -LiteralPath $flutterPath)) { throw 'Install Flutter and add it to PATH.' }

$localSdk = Join-Path $projectDir '.tools/android-sdk'
if (Test-Path -LiteralPath (Join-Path $localSdk 'platform-tools/adb.exe')) {
    $env:ANDROID_HOME = $localSdk
    $env:ANDROID_SDK_ROOT = $localSdk
}
$javaDir = Join-Path $projectDir '.tools/java'
if (Test-Path -LiteralPath $javaDir) {
    $localJava = Get-ChildItem -LiteralPath $javaDir -Directory | Select-Object -First 1
    if ($localJava) { $env:JAVA_HOME = $localJava.FullName }
}
$env:GRADLE_USER_HOME = Join-Path $projectDir '.tools/gradle'
if ($env:JAVA_HOME) { $env:PATH = (Join-Path $env:JAVA_HOME 'bin') + ';' + $env:PATH }

$buildArgs = @('build', 'apk', "--$Mode")
if ($FirebaseConfig) {
    if (-not (Test-Path -LiteralPath $FirebaseConfig)) { throw 'Firebase configuration file was not found.' }
    $buildArgs += "--dart-define-from-file=$FirebaseConfig"
} else {
    $buildArgs += '--dart-define=DEMO_MODE=true'
}
if ($Mode -eq 'release' -and -not (Test-Path -LiteralPath 'android/key.properties')) {
    throw 'Configure android/key.properties before creating a signed release.'
}
& $flutterPath @buildArgs
exit $LASTEXITCODE
