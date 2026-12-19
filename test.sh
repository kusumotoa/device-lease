#!/bin/bash
set -euo pipefail
ROOT=$(cd "$(dirname "$0")" && pwd)

# emu と with-devices。adb は偽物で、起動を頼まれた台（boot がある台）は、すぐ起動したことにする
EMU_T=$(mktemp -d)
mkdir -p "$EMU_T/bin" "$EMU_T/work/.cache" "$EMU_T/work/T-1/r" "$EMU_T/work/T-2/r" "$EMU_T/work/T-3/r"
printf 'Pixel_10_Pro\nPixel_10_Pro_Fold\n' > "$EMU_T/work/.cache/emu-avds"
touch "$EMU_T/work/.cache/emu-remote"
cat > "$EMU_T/bin/adb" <<EOS
#!/bin/bash
L="$EMU_T/work/.cache/emu-leases"
echo "\$*" >> "$EMU_T/adb.log"
case "\$*" in
  "-s "*" shell getprop sys.boot_completed") [ -f "\$L/\$2/boot" ] && [ ! -f "$EMU_T/never" ] && echo 1 ;;
  "-s "*" get-state") [ -f "\$L/\$2/boot" ] && echo device || exit 1 ;;
  "-s "*" shell getprop ro.boot.qemu.avd_name") cat "\$L/\$2/avd" 2>/dev/null ;;
  devices) echo "List of devices attached"; cat "$EMU_T/running" 2>/dev/null; for d in "\$L"/*/boot; do [ -f "\$d" ] && printf '%s\tdevice\n' "\$(basename "\$(dirname "\$d")")"; done; true ;;
  *) echo "adb \$*" ;;
esac
EOS
chmod +x "$EMU_T/bin/adb"
emu() { (cd "$EMU_T/work/$1/r" && shift && PATH="$EMU_T/bin:$PATH" ACV_WORK="$EMU_T/work" "$ROOT/scripts/emu" "$@"); }
fails() { echo "emu: $1" >&2; exit 1; }
printf 'emulator-5600\tdevice\n' > "$EMU_T/running"
[ "$(emu T-1 reserve)" = emulator-5602 ] || fails "返されたあと、まだ動いている台のポートを予約しました"
emu T-1 release "$EMU_T/work/T-1"
rm -f "$EMU_T/running"
r1=$(emu T-1 reserve); r2=$(emu T-2 reserve)
[ "$r1" = emulator-5600 ] && [ "$r2" = emulator-5602 ] || fails "予約したポートが $r1 と $r2 です"
[ "$(emu T-1 reserve)" = "$r1" ] || fails "同じチケットに別のポートを予約しました"
[ ! -f "$EMU_T/work/.cache/emu-leases/$r1/boot" ] || fails "予約だけで起動を頼みました"
[ "$(emu T-1 use)" = "$r1" ] && [ -f "$EMU_T/work/.cache/emu-leases/$r1/boot" ] || fails "use で予約した台を起動していません"
f1=$(emu T-1 use Pixel_10_Pro_Fold)
[ "$f1" = emulator-5604 ] && [ "$(emu T-1 serial Pixel_10_Pro_Fold)" = "$f1" ] || fails "AVD を指定して 2 台目を借りられません"
! emu T-1 serial 2>/dev/null || fails "2 台借りたのに serial が 1 台を返しました"
! emu T-1 use Nexus 2>/dev/null || fails "一覧に無い AVD を借りました"
[ "$(emu T-1 wants | awk -F'\t' '$3 == 1' | wc -l | tr -d ' ')" = 2 ] || fails "wants が起動してほしい台を 2 台出しません"
emu T-1 release "$EMU_T/work/T-1"
! emu T-1 wants | grep -q "^$r1" || fails "release で返していません"
r3=$(emu T-3 reserve)
touch "$EMU_T/never"
! EMU_BOOT_TIMEOUT=2 emu T-3 use 2>/dev/null || fails "起動しないのに成功しました"
(EMU_BOOT_TIMEOUT=20 emu T-3 use > /dev/null 2> "$EMU_T/err" &)
sleep 1
emu T-3 fail "$r3" "ホストで失敗"
for _ in 1 2 3 4 5; do grep -q "ホストで失敗" "$EMU_T/err" && break; sleep 1; done
grep -q "ホストで失敗" "$EMU_T/err" || fails "ホストの失敗を伝えていません"
rm -f "$EMU_T/never"
rm -rf "$EMU_T/work/T-2"
emu T-3 prune
! emu T-3 wants | grep -q "^$r2" || fails "ワークスペースが消えた予約が残りました"
mkdir -p "$EMU_T/work/T-4/r"
w=$(cd "$EMU_T/work/T-4/r" && PATH="$EMU_T/bin:$PATH" ACV_WORK="$EMU_T/work" \
  "$ROOT/scripts/with-devices" /bin/sh -c 'echo "$ANDROID_SERIAL"')
case "$w" in emulator-56*) ;; *) fails "with-devices: ANDROID_SERIAL が $w です" ;; esac
! emu T-3 wants | grep -q "^$w" || fails "with-devices: 終わったあと返していません"
cp "$EMU_T/work/.cache/emu-avds" "$EMU_T/avds" && : > "$EMU_T/work/.cache/emu-avds"
w=$(cd "$EMU_T/work/T-4/r" && PATH="$EMU_T/bin:$PATH" ACV_WORK="$EMU_T/work" \
  "$ROOT/scripts/with-devices" /bin/sh -c 'echo "$ANDROID_SERIAL"')
[ "$w" = no-free-emulator ] || fails "with-devices: 予約できないのに $w を渡しました"
cp "$EMU_T/avds" "$EMU_T/work/.cache/emu-avds"
printf '#!/bin/bash\necho "$*"\n' > "$EMU_T/bin/android"
chmod +x "$EMU_T/bin/android"
mkdir -p "$EMU_T/work/T-1/r"
s1=$(emu T-1 use); s3=$(emu T-3 use); n3=$(emu T-3 reserve Pixel_10_Pro_Fold)
shim() { PATH="$ROOT/scripts/bin:$EMU_T/bin:$PATH" ACV_WORK="$EMU_T/work" \
  DEVICE_LEASE_WS="$EMU_T/work/T-3" ANDROID_SERIAL=${SER:-$s3} "$@"; }
[ "$(shim android layout --flat)" = "layout --device=$s3 --flat" ] &&
  [ "$(shim android input tap x)" = "input --device=$s3 tap x" ] &&
  [ "$(shim android screen capture -o a.png)" = "screen capture --device=$s3 -o a.png" ] &&
  [ "$(shim android emulator list)" = "emulator list" ] || { echo "bin/android: --device の足し方が違います" >&2; exit 1; }
! shim android run --device="$s1" 2>/dev/null && ! shim android layout --device "$s1" 2>/dev/null ||
  { echo "bin/android: 借りていない台を通しました" >&2; exit 1; }
[ "$(shim adb shell ls)" = "adb shell ls" ] && [ "$(shim adb -s "$s3" shell ls)" = "adb -s $s3 shell ls" ] &&
  [ "$(shim adb devices | head -1)" = "List of devices attached" ] || { echo "bin/adb: 借りた台を通しません" >&2; exit 1; }
! shim adb -s "$s1" shell ls 2>/dev/null && ! shim adb -e shell ls 2>/dev/null &&
  ! SER=$s1 shim adb shell ls 2>/dev/null || { echo "bin/adb: 借りていない台を通しました" >&2; exit 1; }
[ ! -f "$EMU_T/work/.cache/emu-leases/$n3/boot" ] && [ "$(shim adb -s "$n3" shell ls)" = "adb -s $n3 shell ls" ] &&
  [ -f "$EMU_T/work/.cache/emu-leases/$n3/boot" ] || { echo "bin/adb: 起動前の台の起動を頼みません" >&2; exit 1; }
[ "$(shim "$ROOT/scripts/emu" use Pixel_10_Pro_Fold)" = "$n3" ] || fails "bin/adb を通して止まりました"
rm "$EMU_T/work/.cache/emu-remote"
printf '#!/bin/bash\necho "$*" >> "%s/emulator.log"\n' "$EMU_T" > "$EMU_T/bin/emulator"
chmod +x "$EMU_T/bin/emulator"
mkdir -p "$EMU_T/work/T-5/r"
l=$(emu T-5 use)
for _ in 1 2 3 4 5; do [ -s "$EMU_T/emulator.log" ] && break; sleep 1; done
grep -q -- "-avd Pixel_10_Pro -port ${l#emulator-} -read-only" "$EMU_T/emulator.log" || fails "この機械の emulator で起動していません"
emu T-5 release "$EMU_T/work/T-5"
grep -q -- "-s $l emu kill" "$EMU_T/adb.log" || fails "この機械で起動した台を、返すときに止めていません"
touch "$EMU_T/work/.cache/emu-remote"
emu T-3 reset
[ ! -d "$EMU_T/work/.cache/emu-leases" ] || fails "reset で貸し出しが残りました"
rm -rf "$EMU_T"

echo OK
