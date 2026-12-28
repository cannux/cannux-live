#!/bin/sh
# SPDX-License-Identifier: GPL-3.0-or-later
# Boots a Cannux ISO the way a PC with Secure Boot does, and checks Secure Boot was on.
#
# Unlike scripts/boot-test.sh, which loads the kernel directly, this boots the ISO through UEFI
# firmware (OVMF, from Debian's ovmf package) with Secure Boot enforced and Microsoft's keys
# enrolled, as on most PCs. The firmware checks shim, shim checks GRUB, and GRUB checks the kernel:
# if any of them isn't properly signed, nothing boots and the test times out. The boot menu has no
# serial output, so the test presses Enter through QEMU's monitor every few seconds for the first
# three minutes, which chooses its first entry; once the system is starting, an Enter is harmless.
#
# Success is CANNUX-BOOT-OK from cannux-boot-check.service with "secureboot=on".
#
# Usage: scripts/secure-boot-test.sh <image.iso> [timeout-seconds]
set -eu

iso=${1:?usage: secure-boot-test.sh <image.iso> [timeout-seconds]}
timeout=${2:-}
work=$(mktemp -d)
log=${BOOT_LOG:-secure-boot.log}
trap 'kill "$qpid" 2>/dev/null || true; rm -rf "$work"' EXIT

[ -f "$iso" ] || { echo "error: $iso not found" >&2; exit 2; }

# Debian's ovmf package: firmware with Secure Boot support, and variables with Microsoft's keys
# enrolled and Secure Boot enabled. The variables are copied, because the firmware writes to them.
code=/usr/share/OVMF/OVMF_CODE_4M.secboot.fd
vars=/usr/share/OVMF/OVMF_VARS_4M.ms.fd
for f in "$code" "$vars"; do
    [ -f "$f" ] || { echo "error: $f not found (install the ovmf package)" >&2; exit 2; }
done
cp "$vars" "$work/vars.fd"

# Secure Boot firmware needs SMM, which software emulation runs very slowly.
if [ -w /dev/kvm ]; then
    accel="-accel kvm -cpu host"
    : "${timeout:=300}"
else
    accel="-accel tcg"
    : "${timeout:=1800}"
    echo "note: /dev/kvm not available, using software emulation (very slow)"
fi

press_enter() {
    python3 - "$work/monitor" <<'PY'
import socket, sys
s = socket.socket(socket.AF_UNIX)
s.connect(sys.argv[1])
s.sendall(b"sendkey ret\n")
s.close()
PY
}

: > "$log"
# shellcheck disable=SC2086
qemu-system-x86_64 $accel -m 2048 -smp 2 \
    -machine q35,smm=on \
    -global driver=cfi.pflash01,property=secure,value=on \
    -drive if=pflash,format=raw,unit=0,readonly=on,file="$code" \
    -drive if=pflash,format=raw,unit=1,file="$work/vars.fd" \
    -drive file="$iso",media=cdrom,readonly=on \
    -no-reboot -display none \
    -serial file:"$log" \
    -monitor unix:"$work/monitor",server,nowait &
qpid=$!

echo "Booting $iso with Secure Boot (timeout ${timeout}s)..."
elapsed=0
while [ "$elapsed" -lt "$timeout" ]; do
    # Choose the boot menu's first entry, whenever it appears.
    if [ "$elapsed" -lt 180 ] && [ -S "$work/monitor" ]; then
        press_enter 2>/dev/null || true
    fi
    if grep -q "CANNUX-BOOT-FAIL" "$log"; then
        echo "FAIL: $(grep -m1 'CANNUX-BOOT-FAIL' "$log" | tr -d '\r')" >&2
        exit 1
    fi
    if grep -q "CANNUX-BOOT-OK" "$log"; then
        line=$(grep -m1 'CANNUX-BOOT-OK' "$log" | tr -d '\r')
        case "$line" in
            *secureboot=on*)
                echo "PASS: $line"
                echo "Booted with Secure Boot in about ${elapsed}s. Full console log: $log"
                exit 0 ;;
            *)
                echo "FAIL: the system started, but Secure Boot was not on: $line" >&2
                exit 1 ;;
        esac
    fi
    if ! kill -0 "$qpid" 2>/dev/null; then
        echo "FAIL: QEMU stopped before the system finished starting." >&2
        tail -n 40 "$log" >&2
        exit 1
    fi
    if grep -qE "Kernel panic|Unable to find a medium containing a live file system" "$log"; then
        echo "FAIL: boot error." >&2
        tail -n 40 "$log" >&2
        exit 1
    fi
    sleep 5
    elapsed=$((elapsed + 5))
done

echo "FAIL: no CANNUX-BOOT-OK after ${timeout}s. With Secure Boot on, this usually means the" >&2
echo "firmware or shim refused a boot loader or kernel that isn't properly signed." >&2
tail -n 40 "$log" >&2
exit 1
