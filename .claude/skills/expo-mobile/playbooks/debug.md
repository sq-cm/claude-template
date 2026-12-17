# Debug a crash, a failed build or a slow screen

1. **Get the evidence.** The full error and stack, platform, OS, device, app version, and whether it happens in Expo Go, a development build or release. Ask for what is missing. For a build failure, find the first error in the log; the last lines are usually fallout. Remove secrets before quoting a log.
2. **Place the fault.**
   - JS error: React Native DevTools, then the stack.
   - The app closes with no JS error: a native crash. Use Xcode or `adb logcat`.
   - Module missing or null: the installed build predates the module, or this is Expo Go. Rebuild before touching code.
   - Release only: try `npx expo start --no-dev --minify`. Suspect missing environment variables, stripped code or a bad OTA update.
   - One platform only: permissions, keyboard, shadow or elevation, fonts, back handling, cleartext HTTP.
   - EAS build only: compare Node and package manager versions, environment variables and git-ignored files, then credentials, then native compile errors.
   - Dependency mismatch: `npx expo-doctor` and `npx expo install --check`.
   - Stale code or module resolution: `npx expo start --clear`, once. If the fault comes back, look at the Metro config, path aliases or duplicate packages.
3. **If one pass doesn't find the cause,** run the `diagnosing-bugs` skill. Change one thing at a time; don't upgrade packages in hope.
4. **Fix the root cause** with the smallest change, then repeat the failing steps. If you never reproduced the fault, say the fix is unconfirmed.
5. **Check the other platform,** and say whether the fix can go over the air or needs a build ([release.md](release.md)). Urgency doesn't replace the user's yes.

## Slow screens

Measure in a release-like build on a physical device, preferably a low-end Android; development mode is always slow. Find which thread is busy, JS or UI, with the DevTools profiler for renders and a Hermes profile for JS. Usual causes: unvirtualised lists, oversized images, whole-store subscriptions that re-render a screen, and heavy work during a transition. Memoise only what the profile shows. Give before and after figures, or say you have none.

## Crash reporting

Use the project's tool, or propose Sentry (`@sentry/react-native`) if it has none. It is useful only once source maps are uploaded for each build and each OTA update, and a test event arrives with a readable stack. The upload token is a credential. Strip personal data from events.
