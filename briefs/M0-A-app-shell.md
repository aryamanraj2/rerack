# M0-A: app shell

**Worktree:** `/Users/aryamanjaiswal/Downloads/Github_pulls/Gym_app/worktrees/m0-a`
**Simulator:** `rerack-m0a`. Create it with
`xcrun simctl create rerack-m0a com.apple.CoreSimulator.SimDeviceType.iPhone-18-Pro com.apple.CoreSimulator.SimRuntime.iOS-27-3`

## Goal

An Xcode project that builds with no warnings and launches on the simulator, with the four tabs, the local package linked, the shared data files in the bundle, and a working call to the local server. Every later builder adds files to this project without ever opening the project file, so the project setup is the real product here.

## You may touch

- `ReRack.xcodeproj/`
- `ReRack/`
- `ReRackTests/`
- `ReRack-Info.plist`
- `scripts/run_app.sh`

## Skills

| Stage | Use | Take from it |
|---|---|---|
| Writing the project file | `axiom:axiom-build`, `skills/xcode-debugging.md` | how to tell a broken project from a stale cache |
| Actor isolation settings | `axiom:axiom-concurrency`, `skills/swift-concurrency.md` | what main-actor by default means for the `ServerClient` and for `Codable` types |
| Tabs and screens | `swiftui-expert-skill`, `references/modern-apis.md` and `references/state-management.md` | `Tab` API, `@State` with `@Observable`, `.task`, `.refreshable` |
| Tab structure | `axiom:axiom-swiftui`, `skills/nav.md` | one `NavigationStack` per tab |
| Choosing symbols | `axiom:axiom-design`, `skills/sf-symbols.md` | check that each symbol exists on iOS 18 |
| Health call | `axiom:axiom-networking`, `skills/networking-discipline.md` | timeouts, no reachability check before the call |
| Tests | `axiom:axiom-testing`, `skills/swift-testing.md` | `#expect`, `#require`, async tests |
| Build fails twice for the same reason | agent `axiom:build-fixer` | environment causes before code causes |

**Audits when done:** `axiom:concurrency-auditor`, `axiom:networking-auditor`.

**This brief wins over the skills on:** no design tokens, no theme and no extra architecture yet, even where a skill suggests setting them up first. The project file itself has no test. `Bundled`, `Health` and `ServerClient` do.

## Project setup

Write `ReRack.xcodeproj/project.pbxproj` by hand. XcodeGen and Tuist are not installed. Do not install them.

- `objectVersion = 77`, with `PBXFileSystemSynchronizedRootGroup` for `ReRack`, `ReRackTests` and `data`. No `PBXFileReference` for any single Swift file.
- Two targets: `ReRack` (application) and `ReRackTests` (unit tests, hosted in the app, using Swift Testing).
- The `data` synchronized group belongs to the `ReRack` target, so `enums.json`, `config.json`, `exercises.json` and `seed.json` are copied into the app bundle.
- Local package: `XCLocalSwiftPackageReference` with `relativePath = Packages/SessionCore`, and the `SessionCore` product linked to `ReRack` and `ReRackTests`.
- A shared scheme `ReRack` in `xcshareddata/xcschemes`, with run and test actions.

Build settings:

| Setting | Value |
|---|---|
| `PRODUCT_BUNDLE_IDENTIFIER` | `dev.rerack.app`, tests `dev.rerack.app.tests` |
| `IPHONEOS_DEPLOYMENT_TARGET` | `18.0` |
| `TARGETED_DEVICE_FAMILY` | `1` |
| `SWIFT_VERSION` | `6.0` |
| `SWIFT_DEFAULT_ACTOR_ISOLATION` | `MainActor`, app target only |
| `SWIFT_APPROACHABLE_CONCURRENCY` | `YES` |
| `GENERATE_INFOPLIST_FILE` | `YES`, with `INFOPLIST_FILE = ReRack-Info.plist` for the keys below |
| `INFOPLIST_KEY_UILaunchScreen_Generation` | `YES` |
| `INFOPLIST_KEY_UISupportedInterfaceOrientations` | portrait only |
| `INFOPLIST_KEY_NSCameraUsageDescription` | `Take a photo of a protein tub to read its label.` |
| `INFOPLIST_KEY_CFBundleDisplayName` | `ReRack` |
| `MARKETING_VERSION`, `CURRENT_PROJECT_VERSION` | `1.0`, `1` |
| `CODE_SIGN_STYLE` | `Automatic`, no team id |

`ReRack-Info.plist` sits in the repo root, outside every synchronized group, and holds only `NSAppTransportSecurity` with `NSAllowsLocalNetworking = true`. Do not add `NSAllowsArbitraryLoads`.

If Xcode says the project is damaged, check it with `plutil -lint ReRack.xcodeproj/project.pbxproj` and `xcodebuild -list -project ReRack.xcodeproj` before changing anything else.

## App code

Keep it tiny. Real screens come later.

- `ReRack/ReRackApp.swift`: the `@main` app with one `WindowGroup` showing `RootView`.
- `ReRack/RootView.swift`: a native `TabView` using the `Tab` API with Home (`house`), Gym (`dumbbell`), Tub (`takeoutbag.and.cup.and.straw` or a better SF Symbol that exists on iOS 18), History (`clock.arrow.circlepath`). There is no Workout tab. Workout will be a full-screen cover opened from Home.
- `ReRack/Home/HomeView.swift`, `ReRack/Gym/GymView_.swift` and so on: one folder per screen. Each screen is a `NavigationStack` with its title and a native `ContentUnavailableView` holding one plain sentence. Watch the name clash: SessionCore already has a type called `GymView`, so name the screens `HomeScreen`, `GymScreen`, `TubScreen`, `HistoryScreen`, in files of the same name.
- `ReRack/Data/Bundled.swift`: loads the bundled JSON with `Wire.decoder`: `static let config: Config` and `static let exercises: [Exercise]`. These files ship inside the app, so a failure to load is a build mistake. This is the one place where `preconditionFailure` with a clear message is right.
- `ReRack/Data/ServerClient.swift`: a small struct with `baseURL` and `func health() async throws -> Health`, where `Health` has `ok`, `sarvamKey` and `serverTime` as in the contract. Timeout 2 seconds. Base URL from `UserDefaults` key `serverURL`, default `http://127.0.0.1:8000`.
- The Gym screen shows one quiet line under its text: "Server on", "Server on, no Sarvam key" or "Server off", each with an SF Symbol as well as text. It checks when the screen appears and on pull to refresh. "Server off" is a normal state, not an error, so no alert and no red.

Do not add SwiftData models, colours, fonts, an app icon or any design ideas. That is later work.

## Tests

In `ReRackTests`, using Swift Testing:

- The four bundled JSON files are in the app bundle and `Bundled.config` and `Bundled.exercises` load.
- `Health` decodes from the exact JSON in the contract.

## `scripts/run_app.sh`

`scripts/run_app.sh <simulator name> [launch arguments...]` boots that simulator if needed, builds Debug into `.derived`, installs, launches with the arguments, waits 2 seconds and writes `shots/<simulator name>-<HHMMSS>.png`, then prints the path. `set -euo pipefail`. It must work from any folder, must take the bundle id from one variable, and must touch only the named simulator. Later builders depend on it.

## Acceptance checks

1. `xcodebuild -list -project ReRack.xcodeproj` shows both targets and the shared scheme.
2. `xcodebuild -project ReRack.xcodeproj -scheme ReRack -destination 'platform=iOS Simulator,name=rerack-m0a' -derivedDataPath .derived build` succeeds with **zero** warnings. Count them with grep and give the number.
3. The same command with `test` passes. Give the number of tests.
4. Create a new file `ReRack/Home/Probe.swift` with an empty struct, build, confirm it compiled without touching the project file, then delete it. This proves the folder sync works.
5. `scripts/run_app.sh rerack-m0a` prints a screenshot path. Take light and dark (`xcrun simctl ui rerack-m0a appearance dark`) of Home, and one of each other tab, with the server off. Switch tabs with `axe tap --label Gym --udid $UDID`.
6. A throwaway server proves the network path. In another shell run
   `python3 -c "import http.server,json;H=type('H',(http.server.BaseHTTPRequestHandler,),{'do_GET':lambda s:(s.send_response(200),s.send_header('Content-Type','application/json'),s.end_headers(),s.wfile.write(json.dumps({'ok':True,'sarvam_key':False,'server_time':1798200000.12}).encode()))});http.server.HTTPServer(('127.0.0.1',8000),H).serve_forever()"`
   and confirm the Gym screen says "Server on, no Sarvam key". Stop it afterwards. If port 8000 is taken, another builder may be using it. Do not kill it: use another port and set `serverURL` with a `-serverURL` launch argument, which `UserDefaults` reads by itself.
7. The built app's Info.plist contains `NSAllowsLocalNetworking` and the camera text. Show the `plutil -p` lines.

## Out of scope

Any real screen, SwiftData, the WebSocket, theming, an icon, UI tests, CI, SwiftLint.
