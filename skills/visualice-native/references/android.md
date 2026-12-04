# Android: finding screens, and per-stack notes

The script drives the device the same way whatever the app is written in: deep links,
`uiautomator` for finding what to tap, `screencap` for the shot. What changes per stack
is where the screens are declared and a few build quirks.

## Where the screens are

### Every stack: the manifest

Intent filters with `<data android:scheme=… android:host=… android:path…>` are the deep
links the system will deliver. Read the merged manifest, which includes libraries and
build variants:

- after a build: `app/build/intermediates/merged_manifests/debug/**/AndroidManifest.xml`
  (the folder name varies with the Android Gradle Plugin version: search for it);
- from the APK: `aapt2 dump xmltree <apk> --file AndroidManifest.xml`;
- from the installed app: `adb shell dumpsys package <applicationId>`, under
  "Activity Resolver Table" (schemes, authorities and paths per activity).

`android:exported="true"` activities can also be started directly with
`open_activity .Name`, deep link or not, though some expect extras and crash without them.

### Kotlin/Java with Views or Fragments

- Navigation component: `res/navigation/*.xml`, each `<fragment>` a screen, `<deepLink
app:uri="…">` its link. Fragments without one are reached by tapping from one that has.
- One activity per screen: the manifest is the list.

### Jetpack Compose

- `NavHost { composable("route") { … } }`, or type-safe `composable<Profile> { … }`.
  `deepLinks = listOf(navDeepLink { uriPattern = "myapp://profile/{id}" })` gives a route
  its link; it also needs an intent filter for the scheme in the manifest.
- `Modifier.testTag("save")` shows up as a `resource-id` only when the screen sets
  `Modifier.semantics { testTagsAsResourceId = true }`. Without that, tap by `text` or by
  `desc` (`contentDescription`).

### React Native and Expo

- React Navigation: the `linking` prop of `NavigationContainer` (`prefixes`, and
  `config.screens` mapping screen names to paths). Screens not in `config` have no link.
- Expo Router: the `app/` folder is the route list (`app/settings.tsx` → `/settings`),
  and the scheme is `expo.scheme` in `app.json`.
- **A debug build loads its JavaScript from the Metro dev server.** Start it
  (`npx react-native start` or `npx expo start`) and run
  `adb reverse tcp:8081 tcp:8081` first, or the app shows a red "unable to load script"
  screen. Yellow LogBox warnings at the bottom of the screen show up in the shots: hide
  them in development (`LogBox.ignoreAllLogs()`, with the user's agreement), or build a
  release variant signed with the debug key.

### Flutter

- go_router: the `GoRouter(routes: [GoRoute(path: '/settings', …)])` tree; auto_route
  and Navigator 2.0 apps have an equivalent table. Plain `Navigator.push` screens are
  reached by tapping.
- Deep links only reach the router when the manifest has
  `<meta-data android:name="flutter_deeplinking_enabled" android:value="true" />` and an
  intent filter for the scheme. A new Flutter project has neither, so routes are often
  tap paths. A `redirect` that sends signed-out users to a sign-in route catches deep
  links too: sign in first (see "Signed-in screens").
- Debug builds draw a red "DEBUG" banner in the corner. Build with
  `flutter build apk --profile` (`build/app/outputs/flutter-apk/app-profile.apk`, signed
  with the debug key, runs on an arm64 emulator), or set
  `debugShowCheckedModeBanner: false` (ask first).
- Widgets reach `uiautomator` through Flutter's semantics, as `content-desc` with an
  empty `text`: use `tap desc`. A widget's texts merge into one label, one per line (a
  list tile is `"Kindred\nOctavia E. Butler"`, a tab `"Settings\nTab 3 of 3"`); `tap`
  matches any one line, so `tap desc "Kindred"` works.
- A `TextField`'s label isn't in the dump: the field shows up as an `EditText` with no
  text. Tap it by position among the fields: `tap field 1; type_text "reader"`.
- An uncaught exception replaces the screen with a red error page (grey in profile
  builds) whose dump is empty, so a `wait_for` on the next screen fails rather than
  shooting it. Read the error from the shot or `adb logcat`: it's a bug in the app, not
  the script.

### .NET MAUI and Xamarin

- Shell routes (`Routing.RegisterRoute("settings", typeof(SettingsPage))`, `<ShellContent
Route="…">`), and deep links in `[IntentFilter(…, DataScheme = "myapp")]` attributes on
  `MainActivity.cs`.
- `AutomationId` on a control shows up in the dump as its `content-desc` or `resource-id`
  depending on the version: look at a dump (`adb exec-out uiautomator dump /dev/tty`)
  and tap by whichever it is.

## Screens with no way in

A screen that has no deep link, isn't exported, and sits behind a long or fragile tap
path (a wizard's fourth step, a screen behind a payment): tell the user, and offer a
debug-only way in, for example an intent filter in `src/debug/AndroidManifest.xml` (only
merged into debug builds) pointing at the activity or route. Change the code only with
a yes. Otherwise leave the screen out and say so in the plan.

## Signed-in screens

- A debug login (a deep link, a debug menu, a test account) called from `before_each`
  signs in fresh before each screen: slower, but every shot starts the same way.
- Or sign in once by hand and set `KEEP_DATA=1`: data is no longer cleared between
  screens, so a state can leave things behind for the next one (a draft, a toggled
  setting). Order the states so that doesn't matter, or reset what they change.
- A session held only in memory is gone with every cold start, and `before_each` runs
  before the app is open. Sign in through the form in a function each state starts with:

  ```bash
  signed_in() {
    open_app
    tap field 1; type_text "$APP_USER"
    tap field 2; type_text "$APP_PASSWORD"
    tap desc "Sign in"
    wait_for desc "Home"   # something only the signed-in screen has
  }
  settings() { signed_in; tap desc "Settings"; wait_for desc "Sign out"; }
  ```

- Passwords from environment variables: `type_text "$APP_PASSWORD"`.

## What the UI dump can't see

`tap` and `wait_for` read `uiautomator dump`, the accessibility tree. Not in it:
EditText error popups, some toasts, WebView content, and anything drawn on a canvas
(games, Unity, custom charts). For those, `pause` and check the shot by eye, and when
there's nothing to tap by name, `tap_at <x%> <y%>`, which scales with the device size.

Text in the dump is as displayed, so a button styled in capitals reads `SIGN OUT`;
matching ignores case, so `tap text "Sign out"` still finds it. When a label is on
more than one element (a screen's title and the tab that opens it), `tap` takes the
clickable one.

## System bars in the shots

For the run the script switches the device to gesture navigation, so shots carry a
thin gesture bar instead of back/home/recents buttons, and puts the previous mode back
at the end. At tablet sizes Android 12L and later also show the launcher's **taskbar**
along the bottom, with its app icons. It can't be hidden from adb (users hide it with
a long press, which emulators turn off: they set `ro.test_harness`), and the app is
laid out above it just as on a real tablet, so it stays in the shots. Tell the user
when they ask about it.

## One screen tall

Each shot is the screen as the user sees it, one screen tall. For a long list or form,
add a state that scrolls (`swipe down`) when what's below matters.
