# device-lease

Scripts that give each of several concurrently running AI agents its own iOS Simulator and Android emulator.

When agents share a device, an app with the same bundle ID gets overwritten, and screens and logs get mixed up.
With two simulators booted, `xcrun simctl ... booted` does not fail; it silently picks one of them.

## Contents

| File | What it does |
|---|---|
| `scripts/sim` | Creates an iOS Simulator per borrower from a device type (`simctl create`), boots it, and deletes it |
| `scripts/emu` | Leases Android emulators by port and boots each one the first time it is used. A borrower gets one at start and can lease more by AVD name. Leases are made exclusive with `mkdir`. A returned emulator is stopped |
| `scripts/with-devices` | Reserves an emulator, puts it in `ANDROID_SERIAL`, and runs the given command. It does not wait for the boot. When the command exits, it shuts down the simulators and returns the emulators |
| `scripts/bin/adb` | Refuses a device the borrower has not leased (`-s`, `ANDROID_SERIAL`), and `-e`, `-d`, `-t`. Boots the leased emulator and waits if it is not running yet. `with-devices` puts it first on `PATH` |
| `scripts/bin/android` | The `android` command does not read `ANDROID_SERIAL`, so this adds `--device`. It also refuses a device the borrower has not leased, and boots the leased one |
| `SKILL.md` | Instructions for the agent |
| `test.sh` | Tests for `emu`, `with-devices`, `bin/adb`, and `bin/android`, using fake `adb`, `emulator`, and `android` |

## Requirements

- macOS and Xcode (for `sim`), and the Android SDK's `adb` and `emulator` (for `emu`).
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
You do not start emulators beforehand.
The emulator boots the first time `adb`, `android`, or `emu use` touches it, and stops when it is returned.
Run `scripts/emu use` before `./gradlew`, which does not go through the wrappers.

The wrappers prevent mix-ups; they are not a security boundary.
An agent that calls the SDK's `adb` by its full path can still reach any emulator.

Every emulator boots with `-read-only`, so several can run from the same AVD and nothing is kept after they stop.
The AVDs you can lease are listed in `~/work/.cache/emu-avds`, one per line, and the first one is what `with-devices` reserves.
Without that file, every AVD from `emulator -list-avds` can be leased.

To also check on a tablet or a foldable, the agent leases an emulator of that AVD and names it in each command.

```bash
scripts/emu list                     # AVDs you can lease
scripts/emu use "<AVD>"              # lease one, wait for the boot, and print its serial
scripts/emu leases                   # serial, AVD name, borrower, and state
adb -s <serial> install -r app-debug.apk
android layout --device=<serial>
```

For iOS, the agent picks a device type and creates a simulator.

```bash
scripts/sim list               # device types you can create
scripts/sim use "<device>"     # a device type, named as in the list
scripts/sim udid               # the UDID of the simulator you created
```

The simulators are kept, so running the agent again in the same directory boots the same ones.
Delete them with `sim release <directory>` when you remove the worktree.
`sim prune` and `emu prune` clean up after borrowers whose directories are gone.

## Booting on another machine

When the agents run where the emulator cannot, such as in a macOS VM, create `~/work/.cache/emu-remote` there.
`emu` then writes a boot request into the lease instead of running `emulator`.
A process on the machine that can run emulators reads `emu wants` (serial, AVD name, and whether it should boot), boots each requested AVD on the serial's port, and forwards the port and the port after it.
If a boot fails, it reports the reason with `emu fail <serial> "<message>"`, which the waiting `emu use` prints.
It stops an emulator once its serial disappears from `emu wants`.

Treat the output of `emu wants` as untrusted: an agent can create a lease directory with any name and write anything in it.
Before using a line, accept the serial only if it is `emulator-` followed by an even port from 5600 to 5630, and the AVD name only if it exactly matches one you allow.
Skip every other line, and never put an unchecked value into a shell command or a file path.

The adb on the agents' machine must be trusted by the emulator: give both the same `adbkey` (the emulator reads it from `ANDROID_EMULATOR_HOME`) and boot with `-no-snapshot-load`, because an emulator restored from a snapshot keeps the key it was saved with.
Images with Google Play do not trust a key passed this way.

## Tests

```bash
./test.sh
```
