#!/bin/bash
set -euo pipefail
ROOT=$(cd "$(dirname "$0")" && pwd)

# emu と with-devices。adb は偽物
EMU_T=$(mktemp -d)
mkdir -p "$EMU_T/bin" "$EMU_T/work/T-1/r" "$EMU_T/work/T-2/r" "$EMU_T/work/T-3/r"
cat > "$EMU_T/bin/adb" <<'EOS'
#!/bin/bash
case "$*" in
  devices) printf 'List of devices attached\nemulator-5556\tdevice\nemulator-5554\tdevice\nemulator-5558\toffline\n' ;;
  "-s emulator-5554 shell getprop ro.boot.qemu.avd_name") printf 'Pixel_10_Pro\r\n' ;;
  "-s emulator-5556 shell getprop ro.boot.qemu.avd_name") printf 'Pixel_10_Pro_Fold\r\n' ;;
esac
EOS
chmod +x "$EMU_T/bin/adb"
emu() { (cd "$EMU_T/work/$1/r" && shift && PATH="$EMU_T/bin:$PATH" ACV_WORK="$EMU_T/work" "$ROOT/scripts/emu" "$@"); }
e1=$(emu T-1 use); e2=$(emu T-2 use)
[ "$e1" != "$e2" ] || { echo "emu: 2 つのチケットに同じエミュレータを貸しました" >&2; exit 1; }
[ "$(emu T-1 use)" = "$e1" ] && [ "$(emu T-1 serial)" = "$e1" ] || { echo "emu: 同じチケットに別のエミュレータを返しました" >&2; exit 1; }
! emu T-3 use 2>/dev/null || { echo "emu: 空きが無いのに貸しました" >&2; exit 1; }
emu T-1 release "$EMU_T/work/T-1"
[ "$(emu T-3 use)" = "$e1" ] || { echo "emu: 返したエミュレータを貸せません" >&2; exit 1; }
rm -rf "$EMU_T/work/T-2"
emu T-3 prune
[ "$(emu T-3 use Pixel_10_Pro_Fold)" = "emulator-5556" ] || { echo "emu: ワークスペースが消えた貸し出しが残りました" >&2; exit 1; }
emu T-3 release "$EMU_T/work/T-3"
f1=$(emu T-1 use); f2=$(emu T-1 use Pixel_10_Pro_Fold)
[ "$f1" = emulator-5554 ] || { echo "emu: ポートの小さい順に貸していません" >&2; exit 1; }
[ "$f2" = emulator-5556 ] || { echo "emu: 同じチケットで、機種を指定して 2 台目を借りられません" >&2; exit 1; }
[ "$(emu T-1 serial Pixel_10_Pro_Fold)" = "$f2" ] && ! emu T-1 serial 2>/dev/null || { echo "emu: 2 台借りたときの serial が違います" >&2; exit 1; }
emu T-1 release "$EMU_T/work/T-1"
[ "$(emu T-3 use Pixel_10_Pro_Fold)" = "$f2" ] || { echo "emu: release で 2 台目を返していません" >&2; exit 1; }
emu T-3 release "$EMU_T/work/T-3"
mkdir -p "$EMU_T/work/T-4/r"
w=$(cd "$EMU_T/work/T-1/r" && PATH="$EMU_T/bin:$PATH" ACV_WORK="$EMU_T/work" \
  "$ROOT/scripts/with-devices" /bin/sh -c 'echo "$ANDROID_SERIAL"')
[ "$w" = "$e1" ] || { echo "with-devices: ANDROID_SERIAL が $w です" >&2; exit 1; }
[ "$(emu T-1 use)" = "$e1" ] || { echo "with-devices: 終わったあと返していません" >&2; exit 1; }
emu T-3 use >/dev/null
w=$(cd "$EMU_T/work/T-4/r" && PATH="$EMU_T/bin:$PATH" ACV_WORK="$EMU_T/work" \
  "$ROOT/scripts/with-devices" /bin/sh -c 'echo "$ANDROID_SERIAL"')
[ "$w" = no-free-emulator ] || { echo "with-devices: 空きが無いのに $w を渡しました" >&2; exit 1; }
printf '#!/bin/bash\necho "$*"\n' > "$EMU_T/bin/android"
chmod +x "$EMU_T/bin/android"
an() { PATH="$ROOT/scripts/bin:$EMU_T/bin:$PATH" ANDROID_SERIAL=emulator-5556 android "$@"; }
[ "$(an layout --flat)" = "layout --device=emulator-5556 --flat" ] &&
  [ "$(an input tap x)" = "input --device=emulator-5556 tap x" ] &&
  [ "$(an screen capture -o a.png)" = "screen capture --device=emulator-5556 -o a.png" ] &&
  [ "$(an run --device=emulator-5554)" = "run --device=emulator-5554" ] &&
  [ "$(an emulator list)" = "emulator list" ] || { echo "bin/android: --device の足し方が違います" >&2; exit 1; }
rm -rf "$EMU_T"
echo OK
