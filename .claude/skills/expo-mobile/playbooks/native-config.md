# App config, native modules and SDK upgrades

## First, find out how the project handles native code

Run `git ls-files ios android`. **Nothing tracked:** the native folders are generated, so change app config or a config plugin and never hand-edit them. **Files tracked:** native settings in app config may not reach them, and `npx expo prebuild --clean` would wipe hand-made changes, so don't run it there without the user's yes.

## App config and permissions

- In `app.config.js` or `app.json`, request only the permissions the feature uses, each with a usage string that says why in plain words. Vague strings and unused permissions get apps rejected.
- Treat the bundle identifier, Android package and URL scheme as permanent once released. Never invent or change one.
- `npx expo config` shows the resolved config. It prints any secret the config reads, so check the config file first.
- A change to permissions, icons, splash, scheme, entitlements or plugins needs a new build. Say so.

## Adding a native module

1. Take the first that works: nothing new, an Expo SDK module, a maintained community module with a config plugin, a thin config plugin of your own, a small Expo Modules API bridge to a well-documented library. Beyond that is native specialist work.
2. Confirm that it supports the project's SDK, its React Native architecture and both platforms. If you can't confirm, say so before installing.
3. Install with `npx expo install <package>`, which picks the version matched to the SDK.
4. Expo Go runs only the native modules it ships with. Anything else needs a development build (`expo-dev-client`), so say who has to rebuild.
5. Going bare means the team maintains native projects from then on. Don't do it where a config plugin would serve; it is the user's call.

Done when the dependency check passes, the module is proven in a development build on each platform or reported as not, and the reply says a new build is needed.

## Upgrading the SDK

1. Start from a clean branch with passing checks, and go one SDK version at a time.
2. Get the release notes and upgrade guide for that step read before changing code (a helper names the URLs). List the breaking changes that hit this project.
3. List every third-party native module and whether it supports the target. One unsupported module can block the upgrade, so find out first.
4. Upgrade `expo`, run `npx expo install --fix`, then `npx expo-doctor`. Find the cause of a peer dependency conflict; don't silence it with `--force` or `--legacy-peer-deps`.
5. Generated native folders are regenerated. Tracked ones need the native changes applied by hand.
6. Rebuild development clients, and test launch, sign-in, navigation, push and each native module on both platforms.
7. The new SDK needs a new runtime version and a store release. It can't reach existing installs over the air.
