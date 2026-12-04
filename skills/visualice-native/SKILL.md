---
name: visualice-native
description: Catalogue every screen of a native Android app that is the current project (Kotlin, Java, Jetpack Compose, React Native, Flutter, .NET MAUI or any other stack that builds an APK) — find its screens and deep links in the source, shoot each screen and state on phone and tablet sizes with adb, and browse them on visualice's zoomable canvas. Use when the user wants to screenshot, visually catalogue or "see every screen" of the Android app in the repo they're working in. Not for apps without their source, and not for websites or WebView apps (the visualice skill covers those).
---

# Visualice for native apps

Catalogue the screens of the native app **in the current project**: you read its
source to find every screen and how to open it, write the screen list as a shell
script, run it to shoot each screen on each device size, look at every shot, and open
the result in the visualice viewer. You do the crawling; there is no crawl command.

Only for an app whose source is right here and that you can build. For an app the
user doesn't have the source to, say native crawling needs the project's source and
stop. A website, an Electron app or a WebView app (Capacitor, Ionic, Cordova) goes to
the `visualice` skill instead. iOS and native desktop apps aren't supported yet: say
so rather than trying.

## 1. Preflight

- `adb version`. Not on the PATH: look in `$ANDROID_HOME/platform-tools` (or
  `~/Library/Android/sdk`, `/opt/homebrew/share/android-commandlinetools`) and use the
  full path. No SDK at all: tell the user what's missing and stop.
- `adb devices` lists exactly one device or emulator. None: list emulators with
  `emulator -list-avds` and boot one (`emulator -avd <name> -no-snapshot-save &`, then
  `adb wait-for-device`). No emulator either: ask before creating one, since a system
  image is a download of over a gigabyte. Several devices: pick one with
  `ANDROID_SERIAL=<serial>`.
- **A personal phone:** each screen starts with the app's data cleared (`pm clear`).
  Ask first, or set `KEEP_DATA=1`, or use an emulator. For the run, the phone also
  changes screen size and switches to gesture navigation; both are put back.
- `node --version` (the script writes the run with node) and a JDK for the build.

## 2. Build the app

Find the build system and make a debug build:

| Project                        | Build                                                                    | APK                                           |
| ------------------------------ | ------------------------------------------------------------------------ | --------------------------------------------- |
| Gradle (Kotlin, Java, Compose) | `./gradlew :app:assembleDebug`                                           | `app/build/outputs/apk/debug/*.apk`           |
| React Native                   | `cd android && ./gradlew assembleDebug`                                  | `android/app/build/outputs/apk/debug/`        |
| Expo                           | `npx expo prebuild` once, then as React Native                           | as React Native                               |
| Flutter                        | `flutter build apk --debug`                                              | `build/app/outputs/flutter-apk/app-debug.apk` |
| .NET MAUI                      | `dotnet build -f net8.0-android -c Debug` (the project's Android target) | `bin/Debug/net8.0-android/*-Signed.apk`       |

A build that fails is the project's to fix: show the user the error, and change build
files only with a yes (a project last built with an older toolchain often needs its
Gradle or plugin versions raised).

The package to shoot is the build's **applicationId**, which can differ from the
manifest's `package` (an `applicationIdSuffix` such as `.debug`, flavors). Check it:
`aapt2 dump badging <apk> | head -1`, or `adb shell pm list packages | grep <name>`
after installing. Per-stack gotchas (React Native's Metro server, Flutter's debug
banner) are in [`references/android.md`](references/android.md).

## 3. Find the screens

Read the source for every screen the app has and how to reach each from a cold
start, in this order of preference:

1. **A deep link** (`myapp://settings`): the manifest's intent filters, the navigation
   graph's `<deepLink>`s, Compose `navDeepLink`, React Navigation's `linking` config,
   go_router, Shell routes. Confirm the merged list on the device with
   `adb shell dumpsys package <applicationId> | grep -A3 -i scheme`.
2. **An exported activity** started directly (`open_activity .SettingsActivity`).
3. **A tap path** from the launcher (`open_app; tap text "Settings"`).

Then the **states** worth a shot on each screen, as a QA reviewer would pick them:
dialogs and bottom sheets, menus, inline form errors, empty and filled lists, tabs,
signed-in views. Where each one is in the code tells you how to bring it up.
[`references/android.md`](references/android.md) has where each stack keeps its
routes, and what to do about screens with no way in.

Show the user the plan before shooting: the screens, the states on each, how each is
reached, and the shot count (**states × devices**; phone and tablet by default). Ask
once, and mention any screen you can't reach.

## 4. Write the screen script

Copy [`references/android-template.sh`](references/android-template.sh) to
`visualice.native.sh` at the project root, unchanged, then edit only its top two
sections:

- **The app:** `PKG` (the applicationId), `APK` (the debug build, relative to the
  project root), `SITE`, `TITLE`, `DEVICES`, `KEEP_DATA`, and `before_each` for
  anything every screen needs (granting runtime permissions so their dialogs don't
  cover the screen, a signed-in session).
- **The screens:** one small function per state saying how to get there from a cold
  start, and a `screens` list of `route <url> <title>` lines, each followed by its
  `state <id> <kind> <label> <function>` lines. A route's url is its deep-link path
  (`/settings`), or a path you name for a screen without one (`/about`); state ids are
  one word (`sign-out-dialog`). Every route needs a `default` state.

```bash
settings()  { open_link "myapp://app/settings"; }
sign_out()  { settings; tap text "Sign out"; wait_for text "Sign out?"; }
about()     { open_app; tap text "About"; wait_for text "Version"; }

screens() {
  route /settings "Settings"
  state default default "Settings" settings
  state sign-out-dialog modal "Sign out? dialog" sign_out
  route /about "About"
  state default default "About" about
}
```

Prefer `tap text`/`tap desc`/`tap id` and `wait_for` over `pause` and `tap_at`: they
work on every device size and fail loudly when the screen isn't what you expected. A
text field with no label in the dump is `tap field <n>`, the nth field on screen. To
see what a screen offers, dump it: `adb exec-out uiautomator dump /dev/tty`.
Never edit below "The machinery": it writes the run in the format the viewer reads.

Add `visualice.native.sh` to the project (it's how the catalogue reruns without you),
and make sure `.visualice/` is gitignored.

## 5. Probe each screen, and look

Shoot one route on one device without making a run:

```bash
ONLY=/settings ONLY_DEVICE=phone bash visualice.native.sh
```

Then **look at every image** in `.visualice/native-probe/screenshots/` (Read the PNG).
A step finishing doesn't mean the shot is right. Check each for:

- the right screen, fully loaded: no spinner, skeleton or blank list;
- the state actually showing: the dialog open, the error message visible (some errors
  only show while their field has focus);
- nothing in the way: a permission prompt, a system dialog ("isn't responding",
  "keeps stopping"), the keyboard, a debug overlay or banner, onboarding or a
  "what's new" sheet;
- no framework error screen (Flutter's red error page, React Native's red box): that's
  a bug in the app to tell the user about, not something to shoot.

Fix the function (a `wait_for` on something only the loaded screen has, a `pause`,
a permission in `before_each`) and probe again until every route looks right.

## 6. Shoot and view

```bash
bash visualice.native.sh
```

It shoots every state on every device into `.visualice/sites/<SITE>/runs/<id>/`,
makes thumbnails, writes the run and points `latest` at it. A failed state is kept as
a placeholder carrying its error, and the script says which. Look at the tablet shots
of a few screens too: layouts that only break at that width are what the tablet
column is for. The taskbar along the bottom of tablet shots is the device's
launcher, not the app ([`references/android.md`](references/android.md)).

Open it in the viewer:

```bash
npx -y visualice@0.3.0 serve --site=<SITE> --open
```

(`visualice serve` if the installed CLI is 0.3.0 or newer; in a source checkout of
visualice itself, `npm run vc -- serve`.) A row per state, a column per device, the
same canvas as a website's catalogue.

## Later runs

After code changes, run `bash visualice.native.sh` again (build first): a new run
next to the old ones, and the viewer's version picker switches between them. For
new screens or states, add them to the script the same way (§3–§5).

## Guardrails

- Only the app in the current project, built from its source.
- Don't change the app's code (deep links, test tags, debug routes) without asking.
  When a screen has no way in, suggest the change, and keep it out of release builds
  (`src/debug/AndroidManifest.xml`, a debug-only flag).
- Clearing data and uninstalling delete the app's data on the device: never uninstall
  without asking, and ask before clearing data on a personal phone (§1).
- Don't tap anything that writes to a real backend (pay, send, delete, publish) unless
  the user says so. Prefer a debug build pointed at a local, staging or mock server.
- Credentials come from environment variables (`"$APP_PASSWORD"` in `before_each`),
  never written into the script.
- The script puts the device back (screen size, density, animations, status bar,
  navigation mode) when it ends, even on failure. If it was killed hard, run
  `adb shell wm size reset; adb shell wm density reset` and
  `adb shell am broadcast -a com.android.systemui.demo -e command exit`, and set the
  navigation mode back in Settings › System › Gestures (or
  `adb shell cmd overlay disable com.android.internal.systemui.navbar.gestural` if it
  was the default 3-button).
