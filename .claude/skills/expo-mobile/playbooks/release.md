# Builds, updates and store release

Prepare everything; run nothing that leaves the machine until the user says yes (hard rule 2). Store rules and EAS behaviour change often, so check current official docs before relying on any line here.

## Over the air, or a new build?

**OTA carries JavaScript and assets only.** A change to a native module, the SDK, a permission, plugin, icon, splash or entitlement needs a new build. An OTA update also must not change what the app was reviewed as; that needs store review.

## `eas.json`

- Keep three profiles: development (dev client, internal), preview (internal, production-like) and production (store). Give each its own channel and environment, so a test build never takes a production update or the reverse.
- Secrets go in EAS environment variables, not in `eas.json`. Keep any store key file outside git.
- Set `releaseStatus` to `draft` in the Android submit profile until the app is published on Google Play, and confirm the rule in the EAS docs.
- The iOS build number and Android version code must rise with every upload. Let one place own them.

## OTA update

1. Confirm that the diff is JS and assets only, and that its runtime version matches the installed builds it should reach. New JS on an old native build can crash at launch.
2. Confirm which branch the channel points to. Don't assume.
3. Confirm that the environment variables at publish time are the target channel's. Public variables are baked in then, not read from the installed build.
4. Plan the same update on the preview channel first, tested on both platforms. Publishing there needs its own yes.
5. Give the user the command, who it reaches, a gradual rollout if one is available, and the rollback command. Then wait for the yes.

## Credentials

EAS-managed credentials are the default. Use manual ones only if the client requires them, and say who then holds and renews them. Rotation timing is the client's call. Before any change, say what it breaks: losing the Android signing key can end updates to the app, and revoking an iOS certificate or push key affects everything that uses it. Keystore backups stay with the client, outside the repo.

## Store submission

Put the client's own steps in the order they can be done: accounts, project link, app records, app signing, then store keys. Mark each line ready, missing or not checked:

- [ ] The client's developer accounts and agreements exist and are in their name
- [ ] The app is linked to the client's Expo project
- [ ] The app records exist in App Store Connect and Play Console
- [ ] App signing is set up for both platforms, and the client knows who holds the keys
- [ ] Store upload keys are stored in EAS credentials, not in a file or message
- [ ] The exact build being submitted was tested on a physical iPhone and Android phone, through TestFlight and a Play testing track
- [ ] Version and build numbers are higher than the last upload; identifiers are right
- [ ] API URLs and OTA channel are production
- [ ] Permission strings and entitlements match what the app does
- [ ] iOS privacy manifest, App Store privacy answers and Play Data safety match what the app and its SDKs collect, with wording from the `legal-copy` skill and checked by its review job
- [ ] Screenshots and metadata show the real app at the currently required sizes
- [ ] Reviewer notes are ready, and the user enters any demo login in the store console, never in a file
- [ ] No placeholder content, broken links or crashes; account deletion and sign-in options meet current rules
- [ ] Crash reporting receives a test event
- [ ] The QA Gate has passed

A first Play release may need a manual upload. A staged rollout applies to updates, not first publication, and doesn't widen by itself. Recommend a staged or manual release over an automatic one, and say how to halt it.

**After a rejection:** read the exact guideline and reviewer message, fix the cause or draft a factual reply, and let the user choose between resubmitting and appealing. Never resubmit unchanged.

## Handoff

The app's README covers how to run it, environment variable names, how to build, how to publish an update and roll it back, and who holds the accounts.
