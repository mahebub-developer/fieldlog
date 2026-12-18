# Fieldlog

A two-screen Flutter app for logging shop visits during a route. The agent can save a visit in airplane mode, close the app and return to the same pending visit.

[Watch the offline visit sync automatically (9-second recording)](reconnect.mp4)

On a Pixel 6 Android emulator I saved Maple Market in airplane mode, force-stopped the app and reopened it. The note and outcome survived. The clip shows the pending visit changing to synced when connectivity returned. The count stayed at one.

## Run

With Flutter installed (developed with Flutter 3.47.9), start an Android emulator or connect a phone. From the repository root run

```sh
flutter run
```

Flutter resolves dependencies automatically. The first build needs internet access for packages and build tools. No API key, server or account is required. The iOS project is included but unverified.

## Try the offline path

1. Launch the app, then turn off Wi-Fi and mobile data. Wait for **Offline**.
2. Tap **Log a visit**, enter a shop, choose an outcome, add a note and save. Look for **Pending**.
3. Force-close and reopen the app while offline. Check the shop and note are still there.
4. Restore connectivity. The same visit should change to **Synced**. Tap the sync icon to retry immediately.

To test a failed request with a working connection, enable **⋮ → Simulate sync failure** before saving. Disable it to trigger a retry. The switch resets on launch.

## How it works

- `lib/form.dart` waits for a successful SQLite insert before returning to the list. A failed save leaves the draft open.
- `lib/store.dart` stores timestamps as epoch milliseconds. The list uses local midnight boundaries. The pending count includes older visits so yesterday's unsent work still gets retried.
- `lib/sync.dart` processes pending rows sequentially and marks each synced only after acknowledgement. A failed row stays pending. Overlapping triggers request another pass.
- `lib/main.dart` triggers sync on launch, save, resume, connectivity changes, manual refresh and every 15 seconds while active. No background worker runs after exit.

**Synced** means a local stub accepted the visit. It inserts a receipt keyed by visit ID into a separate SQLite table. Replaying the same ID after an interruption is harmless. Nothing leaves the device. Connectivity reports an available network interface and cannot guarantee internet access.

## Checks

Run `flutter test` for retry across queue recreation, overlapping requests and draft preservation after a failed save. Run `flutter analyze` for static checks. The queue tests use in-memory fakes. The steps above cover the separate device persistence check.

## Next change

For a real deployment I would replace the local receipt with an authenticated API using a client-generated UUID as the idempotency key. Device-local integer IDs can collide across agents. I would also back off repeated failures to save battery.

Built with Codex. I prioritized offline persistence and retry tests over photo capture.
