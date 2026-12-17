# Build or change a feature

1. **Settle the inputs.** The design or the existing screen to match, the API contract (endpoint, response shape, auth, pagination, errors), the platforms, and where the screen sits in navigation. For a multi-screen feature, plan navigation, state and the contract with the `writing-plans` skill. If an interaction is unproven, try it with the `prototype` skill first.
2. **Build it**, using the notes below for each area the change touches.
3. **Check it.** Type check, lint and existing tests pass. Non-trivial logic has one test. Then run it on iOS and Android, or report each as not run. `npx expo export --output-dir <temp folder>` proves that it bundles, nothing more.

Done when every state (loading, empty, error, success, offline) is either handled or listed as a gap.

## Screens

- Take insets from the project's safe-area library. Check that the keyboard covers no input or submit button; iOS and Android need different handling.
- Long or unbounded lists use `FlatList` or `SectionList` with stable keys, never `.map` in a `ScrollView`, and never nested in a `ScrollView` of the same direction.
- Android has a back button or gesture: give every `Modal` an `onRequestClose`, and check back from each new screen.
- `{count && <X />}` renders a bare `0` outside `<Text>` and crashes; compare explicitly.
- Every touchable has a role, a label if it has no text, and a target of about 44pt (iOS) or 48dp (Android). Let text scale; don't lock heights around it.
- Run gestures and complex animation on the UI thread (`react-native-reanimated`, `react-native-gesture-handler`) if they are installed; `Animated` with the native driver is enough for a simple fade or slide. Respect reduced motion.
- Load custom type with `expo-font` and handle the moment before it is ready. Export raster assets at @1x, @2x and @3x.

## Navigation and deep links

- For a new app, Expo Router is the default. Use React Navigation directly where the app already does, or where navigation doesn't map to files. Never mix two root navigators.
- Type the route params. Link params are untrusted strings: validate them, and pass an ID, not an object.
- Hold the splash or a loading state until the stored session is read, so signed-in users don't see a flash of login. Guard protected routes in one place, at the layout or navigator.
- A deep link must work from cold start, from background and when signed out (keep the target, continue after login). A new custom scheme needs a new build. Universal and app links also need files on the client's web domain, so ask their backend team early.

## State

- If the project has no state library: local state first, TanStack Query for server data, Zustand for client state shared across screens, Jotai only where atoms clearly fit. Redux Toolkit is overkill outside large apps.
- Server data lives in the query cache only. Don't copy it into a store.
- Model request state as a discriminated union, not a set of booleans that can disagree.

## API calls

- Put calls in typed service functions, with the base URL from config so dev, staging and production need no code change. Validate responses where a wrong shape would crash or lose data.
- `fetch` has no reliable default timeout: set one. Retry only requests that are safe to repeat, with backoff. TanStack Query's refetch on focus and reconnect needs wiring up in React Native.
- WebSockets drop when the app is backgrounded: reconnect and catch up on return. Use GraphQL only where the backend already does.
- **Anything in the app bundle is public**, including `EXPO_PUBLIC_` variables and `extra` in app config. A secret key belongs on the backend; if the brief puts one in the app, say so and don't build it that way.
- Keep session tokens in `expo-secure-store`, never AsyncStorage. Clear tokens and cached user data on sign-out. Never log tokens or personal data.
- Tell the backend team what mobile needs: small paginated payloads, background work that the OS may delay or skip, and link routing.

## Push notifications

- Ask for permission when the user can see why, not at first launch, and keep the app working after a "no".
- The app gets and registers the device token and handles it changing; the backend stores it and sends through APNs and FCM. Handle a tap from cold start, background and foreground.
- Android needs a notification channel. Only a real push to a physical device on each platform proves the flow; until then report it untested.

## Tests

Use the project's runner, usually Jest with `@testing-library/react-native`. Test what the user sees and does. Add Maestro or Detox only if it is already there or the brief asks.
