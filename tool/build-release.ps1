param([switch]$TestBuild, [switch]$NoExplorer)
$ErrorActionPreference = 'Stop'
Set-Location -LiteralPath (Split-Path -Parent $PSScriptRoot)

function Get-LocalSdkPath([string]$key) {
    if (Test-Path -LiteralPath 'android/local.properties') {
        $prefix = "$key="
        foreach ($line in Get-Content -LiteralPath 'android/local.properties') {
            if ($line.StartsWith($prefix)) {
                return $line.Substring($prefix.Length).Replace('\\','\').Replace('\:',':')
            }
        }
    }
}

if (!(Test-Path -LiteralPath 'android/signing.properties')) {
    throw 'Configure local release signing in android/signing.properties first.'
}
$flutterSdk = Get-LocalSdkPath 'flutter.sdk'
$flutter = if ($flutterSdk -and (Test-Path "$flutterSdk/bin/flutter.bat")) {
    "$flutterSdk/bin/flutter.bat"
} else {
    (Get-Command flutter.bat -ErrorAction Stop).Source
}
$sdk = Get-LocalSdkPath 'sdk.dir'
if (!$sdk) { $sdk = $env:ANDROID_HOME }
if (!$sdk) { $sdk = $env:ANDROID_SDK_ROOT }
if (!$sdk) { $sdk = "$env:LOCALAPPDATA\Android\Sdk" }
$tools = Get-ChildItem -LiteralPath "$sdk/build-tools" -Directory |
    Where-Object { $_.Name -match '^\d+\.\d+\.\d+$' -and
        (Test-Path "$($_.FullName)/apksigner.bat") -and (Test-Path "$($_.FullName)/aapt.exe") } |
    Sort-Object { [version]$_.Name } -Descending | Select-Object -First 1
if (!$tools) { throw 'Android SDK Build Tools with apksigner and aapt are required.' }
if (!$env:JAVA_HOME -and (Test-Path "$env:ProgramFiles\Android\Android Studio\jbr\bin\java.exe")) {
    $env:JAVA_HOME = "$env:ProgramFiles\Android\Android Studio\jbr"
}

$spec = (Resolve-Path 'pubspec.yaml').Path
$original = [IO.File]::ReadAllText($spec)
$pattern = [regex]'(?m)^version: (\d+)\.(\d+)\.(\d+)\+(\d+)(?=\r?$)'
if ($pattern.Matches($original).Count -ne 1) { throw 'Expected one version like 1.5.2+8 in pubspec.yaml.' }
$parts = $pattern.Match($original).Groups
$version = '{0}.{1}.{2}' -f $parts[1].Value, $parts[2].Value, ([int]$parts[3].Value + 1)
$code = [int]$parts[4].Value + 1
$root = if ((Split-Path -Leaf $PWD.Path) -eq 'App' -and (Test-Path '../Releases')) {
    (Resolve-Path '../Releases').Path
} else { Join-Path $PWD.Path 'Releases' }
$folder = Join-Path $root $version
$name = "ReMedia-$version-universal.apk"
$target = Join-Path $folder $name
if (!$TestBuild -and (Test-Path -LiteralPath $target)) { throw "Release already exists at $target" }

Write-Host "Building ReMedia $version+$code"
& $flutter build apk --release "--build-name=$version" "--build-number=$code"
if ($LASTEXITCODE -ne 0) { throw 'Flutter build failed.' }
$apk = (Resolve-Path 'build/app/outputs/flutter-apk/app-release.apk').Path
& "$($tools.FullName)/apksigner.bat" verify $apk
if ($LASTEXITCODE -ne 0) { throw 'APK signature verification failed.' }
$info = (& "$($tools.FullName)/aapt.exe" dump badging $apk) -join "`n"
if ($LASTEXITCODE -ne 0 -or !$info.Contains("package: name='ba.reflect.remedia' versionCode='$code' versionName='$version'") -or
    $info.Contains('application-debuggable')) { throw 'Unexpected release package or version.' }
foreach ($abi in 'armeabi-v7a','arm64-v8a','x86_64') {
    if (!$info.Contains("'$abi'")) { throw "Universal APK is missing $abi." }
}
if ($TestBuild) {
    Write-Host "Verified $version+$code. Test mode leaves pubspec.yaml and Releases unchanged."
    exit 0
}

if ([IO.File]::ReadAllText($spec) -cne $original) { throw 'pubspec.yaml changed during the build. Please retry.' }
[IO.Directory]::CreateDirectory($folder) | Out-Null
[IO.File]::Copy($apk, $target, $false)
$hash = (Get-FileHash -LiteralPath $target -Algorithm SHA256).Hash.ToLowerInvariant()
if ($hash -ne (Get-FileHash -LiteralPath $apk).Hash) { throw 'The output copy did not match the build.' }
"$hash  $name" | Set-Content -LiteralPath "$target.sha256" -Encoding ASCII
[IO.File]::WriteAllText($spec, $pattern.Replace($original, "version: $version+$code"), [Text.UTF8Encoding]::new($false))
Write-Host "Verified release saved to $target"
if (!$NoExplorer) { Start-Process explorer.exe -ArgumentList ('/select,"' + $target + '"') }
