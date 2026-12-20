$PSNativeCommandUseErrorActionPreference = $true
$ErrorActionPreference = 'Stop'
$env:JAVA_HOME = 'C:\Program Files\Android\Android Studio\jbr'
$sdk = "$env:LOCALAPPDATA\Android\sdk"
$tools = "$sdk\build-tools\37.0.0"
$android = "$sdk\platforms\android-37.0\android.jar"
$out = New-Item -ItemType Directory -Path "$env:TEMP\remedia-fixture-$([guid]::NewGuid())"
New-Item -ItemType Directory "$out\assets" | Out-Null
Copy-Item "$PSScriptRoot\fixture.js" "$out\assets"
Copy-Item "$PSScriptRoot\..\..\android\app\src\main\assets\player.js" "$out\assets"
Push-Location $out
try {
    & "$env:JAVA_HOME\bin\javac.exe" --release 11 -classpath $android -d . "$PSScriptRoot\Check.java"
    & "$env:JAVA_HOME\bin\jar.exe" cf check.jar ba
    & "$tools\d8.bat" --min-api 26 --lib $android check.jar
    & "$tools\aapt2.exe" link -I $android --manifest "$PSScriptRoot\AndroidManifest.xml" -A assets -o check.apk
    & "$tools\aapt.exe" add check.apk classes.dex
    & "$tools\apksigner.bat" sign --ks "$HOME\.android\debug.keystore" --ks-pass env:ANDROID_DEBUG_STORE_PASSWORD check.apk
    adb install -t check.apk
    if ($LASTEXITCODE -ne 0) { throw 'Test installation failed' }
    try {
        $result = adb shell am instrument -w ba.reflect.remedia.filtercheck/.Check
        $result
        if (($result -join " ") -notmatch 'PASS') { throw 'WebView test failed' }
    } finally { adb uninstall ba.reflect.remedia.filtercheck }
} finally { Pop-Location }
