# device-lease

Scripts that give each of several concurrently running AI agents its own iOS Simulator and Android emulator.

When agents share a device, an app with the same bundle ID gets overwritten, and screens and logs get mixed up.
With two simulators booted, `xcrun simctl ... booted` does not fail; it silently picks one of them.

## Contents

| File | What it does |
|---|---|
| `scripts/sim` | Creates an iOS Simulator per borrower from a device type (`simctl create`), boots it, and deletes it |
| `scripts/emu` | Lends running Android emulators. A borrower gets one at start and can lease more by AVD name. Leases are made exclusive with `mkdir` |
| `scripts/with-devices` | Leases an emulator, puts it in `ANDROID_SERIAL`, and runs the given command. When the command exits, it returns the simulators and the emulator |
| `scripts/bin/adb` | Refuses a device the borrower has not leased (`-s`, `ANDROID_SERIAL`), and `-e`, `-d`, `-t`. `with-devices` puts it first on `PATH` |
| `scripts/bin/android` | The `android` command does not read `ANDROID_SERIAL`, so this adds `--device`. It also refuses a device the borrower has not leased |
| `SKILL.md` | Instructions for the agent |
| `test.sh` | Tests for `emu`, `with-devices`, `bin/adb`, and `bin/android`, using fake `adb` and `android` |

## Requirements

- macOS and Xcode (for `sim`), and `adb` (for `emu`).
- The borrower is decided by the directory you run from: run under `~/work/<ticket>/...` or `~/work/interactive/<repo>/<timestamp>/...`.
- Set `ACV_WORK` to use a directory other than `~/work`.

## Usage

Put `with-devices` in front of the command that starts the agent.
This example starts the Codex CLI (`codex`); any other agent command works the same way.

```bash
cd ~/work/KAN-15/app
/path/to/device-lease/scripts/with-devices codex
```

Inside the agent, `adb`, `./gradlew`, and `android` use the leased emulator.
`with-devices` leases from the lowest port first, so start phone AVDs before tablet or foldable ones.

To also check on a tablet or a foldable, the agent leases an emulator of that AVD and names it in each command.

```bash
scripts/emu list                     # serial, AVD name, and borrower
scripts/emu use "<AVD>"              # lease one and print its serial
adb -s <serial> install -r app-debug.apk
android layout --device=<serial>
```

For iOS, the agent picks a device type and creates a simulator.

```bash
scripts/sim list               # device types you can create
scripts/sim use "<device>"     # a device type, named as in the list
scripts/sim udid               # the UDID of the simulator you created
```

`sim prune` and `emu prune` clean up after borrowers whose directories are gone.

## Tests

```bash
./test.sh
```
