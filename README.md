<p align="center">
  <img src="assets/icon.png" width="72" alt="ReMedia logo">
</p>

<h1 align="center">ReMedia</h1>

<p align="center">
  <strong>Play a video link and keep listening with the screen off.</strong><br>
  An Android player for YouTube, YouTube Music, Instagram Reels and TikTok.
</p>

<p align="center">
  <a href="https://remedia.reflect.ba/"><strong>Website</strong></a>
  &nbsp;&middot;&nbsp;
  <a href="#install"><strong>Install on Android</strong></a>
  &nbsp;&middot;&nbsp;
  <a href="#development"><strong>Development</strong></a>
</p>

<p align="center">
  Android 7.0+ &nbsp;&bull;&nbsp; One 48.0 MiB universal APK &nbsp;&bull;&nbsp; Version 1.5.2
</p>

<p align="center">
  <img src="https://remedia.reflect.ba/assets/home-mockup.png" width="300" alt="ReMedia Home mock-up with the animated lake, link field and Browse YouTube button">
</p>

## From a shared link to playback

Open a video in a message, choose **Share → ReMedia**, or paste its address and tap **Play**. To make supported links open directly, choose **Open links in ReMedia** and select the addresses you want Android to send to the player.

Use **Browse YouTube** to open the mobile site without a video link. Sign in through YouTube’s menu and tap the clock in ReMedia’s toolbar to see your watch history. If the shortcut is hidden after signing out, paste `https://m.youtube.com/` to open the site again.

In **Preferences**, choose whether playback starts muted. Under **Use embedded player**, turn on Instagram or TikTok for embedded playback. Turn either switch off to use that service’s website inside ReMedia. Each setting applies to the next link.

## Highlights

- ✓ **Listen in the background.** Pause, resume and seek with Android’s media controls while using another app or with the screen locked.
- ✓ **Watch Shorts vertically.** Open a Shorts link in YouTube’s vertical viewer and return to it from History with Android Back.
- ✓ **Pick up on another device.** With YouTube history enabled, watch a video here and find it in the same YouTube account elsewhere.
- ✓ **Control public clips.** Tap to pause and resume, change speed, repeat a clip or visit the creator’s profile where supported.
- ✓ **Choose which links open here.** Keep music links in YouTube Music while sending regular YouTube links to ReMedia.
- ✓ **Filter YouTube ads.** ReMedia filters known ad requests and player placements. Some ads may still appear, and YouTube may restrict playback.

### Size, memory, and performance

| ReMedia metric | Result |
| --- | --- |
| Universal APK | **48.0 MiB** for version 1.5.2, covering ARM64, ARMv7 and x86-64 |
| Home animation | **15 seconds** per loop, drawn in Flutter with reduced-motion support |
| Playback on Pixel 8 Pro | YouTube playback continued with the screen off. A signed-in test video appeared in desktop History with a matching resume point. |
| Verification | **45 Flutter tests** and **12 JavaScript tests** passed for 1.5.2. Static analysis reported no issues. |

The APK size measures the download. Runtime memory and battery use depend on the webpage, media stream and device. No controlled memory or battery benchmark has been run.

## Local by default

ReMedia saves playback preferences on the device. Public playback needs an internet connection and can work without a ReMedia account. The hosting website receives requests and may store cookies in Android WebView.

YouTube handles its own sign-in and watch history. ReMedia remembers the last sign-in status reported by YouTube for up to a day to decide whether to show the Home shortcut. If that status is unknown, the shortcut remains available. The separate Firebase account feature is on hold.

## Install

**ReMedia 1.5.2** supports **Android 7.0 or later**. The [ReMedia website](https://remedia.reflect.ba/) hosts the signed universal APK.

1. Download [ReMedia.apk](https://remedia.reflect.ba/ReMedia.apk) to your phone, or [build it locally](#build-the-android-release).
2. Open the APK in Files and follow Android’s installation prompts. Updates require the same signing certificate as the installed app.
3. Open ReMedia and paste a link. Follow the [Android setup guide](https://remedia.reflect.ba/guide.html) to configure individual addresses.

## How it works

```text
Android link / Share / Paste → Flutter link parser → Android WebView
                                                       ├─ YouTube and YouTube Music
                                                       └─ Instagram and TikTok → Embed or website
Playback state → Android media session → Notification and lock screen
```

Flutter renders Home, Preferences and playback controls. The Android host manages navigation, the WebView and the media service. Player scripts report playback state on supported sites. Google account pages are kept separate from those scripts.

## Development

The Android application lives at the repository root. The [website](https://remedia.reflect.ba/) and release downloads are maintained separately.

### Prerequisites

- Flutter with Dart 3.14 or later in the 3.x series. The tested toolchain used Flutter 3.50.3 and Dart 3.14.3.
- Android SDK 37, JDK 21 and a device with USB debugging enabled for physical tests.
- Node.js with the built-in test runner for player tests.

### Run locally

Run these commands from the repository root with an Android device connected.

```sh
flutter doctor
flutter pub get
flutter run
```

The debug package uses a separate application ID. Account tests use the Firebase Authentication emulator. Guest playback does not require production credentials.

### Quality checks

```sh
dart format --output=none --set-exit-if-changed lib test
flutter analyze
flutter test
node --test test/player.test.cjs test/social.test.cjs
```

On a device, test a regular watch link, a Short, a music track and a public clip from each social service. Check the media notification, background playback and link selections after restarting the app.

### Build the Android release

Configure local signing as described by the release block in [the Android build file](android/app/build.gradle.kts). Keep the signing configuration and key material outside version control. Without a local signing configuration the release output is unsigned.

```sh
flutter build apk --release
adb install -r build/app/outputs/flutter-apk/app-release.apk
```

### Prepare a release update

On Windows, run [build-release.bat](build-release.bat) from the project root. It increments the patch version and Android build number, builds a universal APK and checks the signature, version, package and processor support. After verification it saves the new version in `pubspec.yaml` and opens File Explorer with the APK selected.

The output folder is `Releases/<version>` with a SHA-256 checksum beside the APK. In the original workspace the script uses the existing Releases folder beside App. Pass `-NoExplorer` for unattended builds or `-TestBuild` to build and verify without updating the version or creating a release folder.

Test the upgrade before distributing an approved release. The script leaves the website download unchanged. Keep APKs and signing files outside version control.

## Tech stack

- Flutter and Dart for the interface, link parser and animated Home screen.
- Kotlin, Android WebView and Android media sessions for playback.
- JavaScript for site-specific player controls and filtering.
- HTML, CSS and Canvas for the offline website preview.

## Current scope

ReMedia is an Android app. Website changes, account restrictions and embedding permissions can affect individual videos. Google may require verification again when a session expires. ReMedia is independent of YouTube, Instagram and TikTok.

---

<p align="center">
  Built by <a href="https://reflect.ba/">Reflect DEV</a>.
</p>
