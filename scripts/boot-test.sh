#!/bin/sh
# SPDX-License-Identifier: GPL-3.0-or-later
# Boots a Cannux ISO in QEMU and waits until the system reports it has started.
#
# The kernel and initrd are taken from the ISO and booted directly, with the serial console
# on, so the test sees every boot message without depending on the boot menu. The rest of the
# system (the squashfs root, live-boot, systemd) is loaded from the ISO as on real hardware.
# Success is the line "CANNUX-BOOT-OK" that cannux-boot-check.service writes to the serial port
# after checking that the live user can log in; "CANNUX-BOOT-FAIL <reason>" fails at once.
#
# Usage: scripts/boot-test.sh <image.iso> [timeout-seconds]
set -eu

iso=${1:?usage: boot-test.sh <image.iso> [timeout-seconds]}
timeout=${2:-}
work=$(mktemp -d)
log=${BOOT_LOG:-boot.log}
trap 'kill "$qpid" 2>/dev/null || true; rm -rf "$work"' EXIT

[ -f "$iso" ] || { echo "error: $iso not found" >&2; exit 2; }

# Use KVM when the machine allows it; otherwise emulate, which is much slower.
if [ -w /dev/kvm ]; then
    accel="-accel kvm -cpu host"
    : "${timeout:=300}"
else
    accel="-accel tcg"
    : "${timeout:=1200}"
    echo "note: /dev/kvm not available, using software emulation (slow)"
fi

xorriso -osirrox on -indev "$iso" \
    -extract /live/vmlinuz "$work/vmlinuz" \
    -extract /live/initrd.img "$work/initrd.img" >/dev/null 2>&1 \
  || { echo "error: could not extract /live/vmlinuz and /live/initrd.img from $iso" >&2; exit 2; }

: > "$log"
# shellcheck disable=SC2086
qemu-system-x86_64 $accel -m 2048 -smp 2 \
    -nographic -no-reboot \
    -drive file="$iso",media=cdrom,readonly=on \
    -kernel "$work/vmlinuz" -initrd "$work/initrd.img" \
    -append "boot=live components hostname=cannux username=cannux console=ttyS0,115200n8 panic=10" \
    -serial file:"$log" -monitor none -display none &
qpid=$!

echo "Booting $iso (timeout ${timeout}s)..."
elapsed=0
while [ "$elapsed" -lt "$timeout" ]; do
    if grep -q "CANNUX-BOOT-FAIL" "$log"; then
        echo "FAIL: $(grep -m1 'CANNUX-BOOT-FAIL' "$log" | tr -d '\r')" >&2
        exit 1
    fi
    if grep -q "CANNUX-BOOT-OK" "$log"; then
        echo "PASS: $(grep -m1 'CANNUX-BOOT-OK' "$log" | tr -d '\r')"
        echo "Booted in about ${elapsed}s. Full console log: $log"
        exit 0
    fi
    if ! kill -0 "$qpid" 2>/dev/null; then
        echo "FAIL: QEMU stopped before the system finished starting." >&2
        tail -n 40 "$log" >&2
        exit 1
    fi
    if grep -qE "Kernel panic|end Kernel panic|Unable to find a medium containing a live file system" "$log"; then
        echo "FAIL: boot error." >&2
        tail -n 40 "$log" >&2
        exit 1
    fi
    sleep 5
    elapsed=$((elapsed + 5))
done

echo "FAIL: no CANNUX-BOOT-OK after ${timeout}s." >&2
tail -n 40 "$log" >&2
exit 1
