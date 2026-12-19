# BreakGuard

A macOS app that enforces regular breaks. You work, the screen gradually dims to black, a full-screen break starts, and your screen comes back when it ends. By default that is 30 minutes of work, 5 minutes of break, and dimming over the last 2 minutes of work.

It works offline, has no account, and stores only its own settings and timer state. It never closes, pauses or changes other apps.

## Build and install

You need macOS 14 or later and the Xcode Command Line Tools (`xcode-select --install`).

```
scripts/build-app.sh      # creates dist/BreakGuard.app
```

Drag `dist/BreakGuard.app` to Applications and open it. The app is signed only for the Mac that built it. Sharing it with others needs an Apple Developer ID and notarization.

## How it behaves

| Situation | What happens |
|---|---|
| Pause | The current cycle finishes, including its break. Then nothing is enforced until you press Continue, even after a restart. |
| Sleep or screen lock while working | The timer freezes. If you were away for at least one break length, a new work interval starts. |
| Sleep or screen lock during a break | Counts as rest, so the countdown continues. |
| App closed and reopened | The same interval continues with the time it had left. |
| Mac shut down | Treated like sleep. |
| Changed durations | Apply from the next cycle. |
| Quit | Unavailable while the screen is dimming or during a break. Logout, shutdown and Force Quit always work. |

**Emergency escapes.** You get one in each half of the day, and unused ones don't carry over. Using one means typing at least two full sentences. The day resets at midnight unless you change it in Settings, and a new reset time applies once the current escape day ends.

## Limits

- This is a commitment aid, not tamper-proof. Force Quit always works, and the state file can be edited.
- Changing the system clock while the Mac is running doesn't restore escapes. Being offline, BreakGuard can't detect a clock that is set forward before a restart.
- Suggestion windows for some input methods (such as Chinese or Japanese) may be hidden behind the break screen.

Data is stored in `~/Library/Application Support/BreakGuard/state.json`.

## Development

- `Sources/BreakGuardCore`: timer, escape and text rules, with no UI.
- `Sources/BreakGuard`: windows, menu bar item and system events.
- `scripts/test.sh`: runs the unit tests.
- `scripts/build-app.sh debug`: creates `dist/BreakGuard-debug.app`, which accepts these environment variables:
  - `BREAKGUARD_TIME_SCALE=40` runs the timer 40 times faster.
  - `BREAKGUARD_DATA_DIR=<folder>` keeps test data separate.
  - `BREAKGUARD_SELFTEST=<folder>` checks the break screen and saves images of each window.
  - `BREAKGUARD_SELFTEST_ESCAPE=1` also uses an emergency escape during the self-test.

```
open -n dist/BreakGuard-debug.app --stdout /tmp/breakguard.log \
  --env BREAKGUARD_TIME_SCALE=40 --env BREAKGUARD_DATA_DIR=/tmp/breakguard
```

The minimum escape text length is set in `AcknowledgementValidator.swift`.
