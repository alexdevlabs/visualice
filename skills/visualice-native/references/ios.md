# iOS: building, finding screens, and per-stack notes

The script drives the Simulator the same way whatever the app is written in: URLs and
launch arguments to open screens, AXe for finding what to tap, `simctl io screenshot`
for the shot. What changes per stack is the build and where the screens are declared.

## Build for the Simulator

A Simulator build is a `.app` folder, not an `.ipa`, and needs no signing team.

| Project                      | Build                                                                                                                                   | .app                                                        |
| ---------------------------- | --------------------------------------------------------------------------------------------------------------------------------------- | ----------------------------------------------------------- |
| Xcode (Swift, SwiftUI, ObjC) | `xcodebuild -scheme <Scheme> -configuration Debug -destination 'generic/platform=iOS Simulator' -derivedDataPath build/visualice build` | `build/visualice/Build/Products/Debug-iphonesimulator/`     |
| With CocoaPods               | `pod install`, then the same with `-workspace <App>.xcworkspace`                                                                        | as above                                                    |
| React Native                 | `cd ios && pod install`, then as CocoaPods from `ios/`                                                                                  | `ios/build/visualice/Build/Products/Debug-iphonesimulator/` |
| Expo                         | `npx expo prebuild -p ios` once, then as React Native                                                                                   | as React Native                                             |
| Flutter                      | `flutter build ios --simulator --debug`                                                                                                 | `build/ios/iphonesimulator/Runner.app`                      |
| .NET MAUI                    | `dotnet build -f net8.0-ios -c Debug -p:RuntimeIdentifier=iossimulator-arm64` (the project's iOS target)                                | `bin/Debug/net8.0-ios/iossimulator-arm64/`                  |

`xcodebuild -list` names the schemes; take the app's, not a test or extension scheme.
The bundle identifier to shoot is the built app's:
`plutil -extract CFBundleIdentifier raw <App>.app/Info.plist`.

## Where the screens are

### Every stack: URL schemes and launch arguments

- **Custom URL schemes** are `CFBundleURLTypes` → `CFBundleURLSchemes` in the app's
  `Info.plist` (or the target's Info tab, saved in the same file), and
  `open_link "myapp://settings"` opens them. Which path goes where is in the app's code (below).
  `open_link` launches the app and lets it settle before opening the URL in it: a URL
  sent to an app that isn't in front stops at an "Open in …?" prompt, which `open_link`
  taps through when AXe is installed. So the app gets the URL while running
  (`.onOpenURL`, `scene(_:openURLContexts:)`), not at launch.
- **Universal links** (`applinks:` in the `.entitlements` file) open the app only when
  the domain's `apple-app-site-association` file verifies, which a Simulator often
  can't: Safari opens instead. Prefer the custom scheme when the app has one.
- **Launch arguments**: `open_app -key value` puts `key` in `UserDefaults` for that
  launch. An app that keeps its tab, onboarding flag or last screen in
  `UserDefaults`/`@AppStorage` opens there with no code change
  (`open_app -hasSeenOnboarding YES`, `open_app -selectedTab 2`). Read the code for the
  keys. Apps also check `ProcessInfo.processInfo.arguments` for flags such as
  `-UITests`: those work the same way.

### SwiftUI

- `.onOpenURL { url in … }` is where links are routed: it shows which paths open which
  screens. `NavigationStack(path:)` with `.navigationDestination` is the screen list;
  `TabView(selection:)` the tabs.
- States: `.sheet`, `.fullScreenCover`, `.alert`, `.confirmationDialog`, `.popover`,
  `.searchable`, and `if` branches on `@State` (inline errors, empty states).
- Labels: a `Text` or a `Button("Save")` is its label; `.accessibilityIdentifier("save")`
  is `tap id save`; `.accessibilityLabel` overrides the label.

### UIKit

- Links arrive in `scene(_:openURLContexts:)` (the scene delegate) or
  `application(_:open:options:)` (the app delegate), usually handed to a router or
  coordinator.
- Storyboards (`*.storyboard`): each scene is a screen, segues the taps between them.
  Programmatic apps push view controllers from a coordinator or the view controllers.
- `accessibilityIdentifier` set in code or in Interface Builder is `tap id`.

### React Native and Expo

- Routes as on Android (React Navigation's `linking`, Expo Router's `app/` folder);
  the scheme is in `ios/<App>/Info.plist` or `expo.scheme`.
- `testID` is the accessibility identifier (`tap id`), `accessibilityLabel` the label.
- **A debug build loads its JavaScript from Metro**: start it (`npx react-native start`
  or `npx expo start`) first; the Simulator reaches it on localhost with no port setup.
  Hide LogBox warnings as on Android, or build the Release configuration.

### Flutter

- Routes as on Android (go_router and friends). Links reach the router only with
  `FlutterDeepLinkingEnabled` set to `YES` in `ios/Runner/Info.plist`, plus a URL type
  for the scheme.
- Simulator builds are debug only, so the red "DEBUG" banner shows: set
  `debugShowCheckedModeBanner: false` (ask first), or keep it and say so.
- Widgets reach the accessibility tree through Flutter's semantics, as labels, merged
  one per line as on Android: `tap label "Kindred"` matches a line of a merged label.

### .NET MAUI and Xamarin

- Shell routes as on Android; the URL scheme is in `Platforms/iOS/Info.plist`, handled
  in `AppDelegate.OpenUrl`.
- `AutomationId` is the accessibility identifier: `tap id`.

## Tapping: AXe

The Simulator has no built-in way to tap or read the screen. `tap`, `type_text`, `key`,
`wait_for` and `swipe` use [AXe](https://github.com/cameroncooke/AXe), installed with
`brew install cameroncooke/axe/axe`. A script with no tapping (links and launch
arguments only) doesn't need it. To see what a screen offers, dump it:
`axe describe-ui --udid <UDID>` (the UDID of the "visualice phone …" simulator,
from `xcrun simctl list devices`).

Matching ignores case. A label matches as a whole, as one of its lines, or as one
comma-separated part, since VoiceOver joins a cell's texts with ", ". When a label is on
more than one element, `tap` takes the first enabled one. A text field's placeholder is
its value, not its label: `tap value "Name"`, or `tap field 1`.

## Simulators

The script shoots on simulators of its own, named "visualice phone (iPhone 17 Pro)" and
"visualice tablet (iPad Pro 13-inch (M5))" by default, created the first time on the
newest iOS runtime and kept for the next run. The user's own simulators are never
touched. It boots them without opening the Simulator app, sets the status bar to 9:41
with full signal and battery (an iPad's status bar still shows today's date), and shuts
down the ones it booted when it ends. The first boot of a new simulator takes a few
minutes; later ones take seconds. Other sizes: any name from
`xcrun simctl list devicetypes` (an iPhone SE for a small screen, an iPhone Pro Max for
a large one).

iPadOS 26 opens apps in resizable windows, which puts a resize handle in the corner of
every iPad shot. The script switches its own iPad simulators to Full Screen Apps once
(Settings › Multitasking & Gestures), rebooting them that one time.

Before each screen the app is uninstalled and installed again, and the simulator's
keychain is reset: a cold start with no data, no sign-in and no permissions. With
`KEEP_DATA=1` it is only stopped, so a signed-in session stays.

## Permission alerts

A permission alert (photos, location, contacts) covers the screen: grant it before the
app opens with `grant photos` in `before_each`. Notifications can't be granted that way:
tap the alert's button in the function (`tap label "Allow"`), or leave the alert in the
shot when it's the state being shown.
