---
name: leasing-devices
description:
  このチケット専用の iOS シミュレータを作る。Android のエミュレータは、このチケットに 1 台が割り当て済みで、初めて使うときに起動する。アプリを動かして確かめる前に使う。
---

# 端末

元からあるシミュレータと、ほかのチケットの端末は使わない。

## iOS

```bash
S=~/.agents/skills/leasing-devices/scripts/sim
"$S" list                          # 作れる機種
"$S" use "<機種名>"                 # list の名前で機種を指定する
```

`use` は、このチケット専用のシミュレータを作って起動し、名前を出す。
同じ機種でもう一度 `use` すると、同じものを返す。

チケットに機種の指定があれば、その機種を使う。無ければ、`list` の iPhone から選ぶ。
iPhone と iPad の両方で確かめるときは、機種ごとに `use` する。

- Xcode MCP では、`XcodeSwitchRunDestination` に、その名前を `displayTitle` として渡してから、`RunProject` や `DeviceInteractionStartWorkspaceSession` を使う。
- `xcrun simctl` では、`booted` ではなく `"$("$S" udid)"` を渡す。2 台以上あるときは `"$S" udid "<機種名>"`。

## Android

```bash
E=~/.agents/skills/leasing-devices/scripts/emu
"$E" use                           # このチケットのエミュレータの起動を待つ
"$E" list                          # 借りられる AVD
"$E" use "<AVD名>"                  # その AVD のエミュレータを借り、起動を待って、シリアルを出す
```

`adb`、`./gradlew`、`android` は、このチケットのエミュレータを使う。端末の指定（`-s`、`--device`）は付けない。
エミュレータは、初めて使うときに起動する（1 分ほど）。`adb` と `android` は起動を待つ。`./gradlew` の前には `"$E" use` を実行する。

タブレットや折りたたみなど、ほかの機種でも確かめるときは、その AVD のエミュレータを借りる。

借りた台は、`adb -s <シリアル>`、`android <コマンド> --device=<シリアル>` で指定する。
インストールは、`./gradlew assembleDebug` のあと `adb -s <シリアル> install -r <APK>`。

`adb` が `device 'no-free-emulator' not found` で失敗したとき、`emu use` がエラーを出したときは、エミュレータを使えない。ビルドと単体テストまでで止め、確かめられなかったことを PR 本文の「実機で見てほしいこと」に書く。
