#!/bin/bash
# AirEnclave Vault: air-gap / storage policy test in QEMU.
#
# Boots the genericx86-64 USB image under UEFI (OVMF), attached as a USB stick, together
# with hardware the policy must block: an NVMe SSD, a SATA (AHCI) disk, an Intel e1000e
# NIC and a USB network adapter, plus a second USB stick that must stay usable.
# Logs in on the serial console, collects what the OS can see, and checks it.
#
# Usage: scripts/airgap-policy-test.sh <build-dir> [work-dir]
# Needs: MACHINE=genericx86-64 bitbake core-image-minimal ovmf  (already built), KVM.
set -euo pipefail
B=$(readlink -f "${1:?usage: $0 <build-dir> [work-dir]}")
W=$(readlink -f "${2:-$(mktemp -d)}"); mkdir -p "$W"
D=$B/tmp/deploy/images/genericx86-64
Q=$(ls "$B"/tmp/work/x86_64-linux/qemu-helper-native/*/recipe-sysroot-native/usr/bin/qemu-system-x86_64 | head -1)
echo "work dir: $W"

zstd -qdcf "$D/core-image-minimal-genericx86-64.rootfs.wic.zst" > "$W/boot.wic"
cp "$D/ovmf.qcow2" "$W/ovmf.qcow2"
for d in nvme sata usb; do truncate -s 64M "$W/fake-$d.img"; done
rm -f "$W/in" "$W/console.log"; mkfifo "$W/in"
sleep 900 > "$W/in" & HOLDER=$!
trap 'kill $HOLDER 2>/dev/null || true' EXIT

"$Q" -machine q35,i8042=off -cpu Skylake-Client -enable-kvm -smp 4 -m 512 \
  -drive if=pflash,format=qcow2,file="$W/ovmf.qcow2" \
  -device qemu-xhci,id=xhci0 \
  -drive if=none,id=boot0,format=raw,file="$W/boot.wic" -device usb-storage,bus=xhci0.0,drive=boot0,bootindex=0 \
  -drive if=none,id=us0,format=raw,file="$W/fake-usb.img" -device usb-storage,bus=xhci0.0,drive=us0 \
  -device nvme,drive=nv0,serial=FAKENVME01 -drive if=none,id=nv0,format=raw,file="$W/fake-nvme.img" \
  -device ahci,id=ahci0 -drive if=none,id=sd0,format=raw,file="$W/fake-sata.img" -device ide-hd,drive=sd0,bus=ahci0.0 \
  -netdev user,id=n1,restrict=on -device e1000e,netdev=n1 \
  -netdev user,id=n2,restrict=on -device usb-net,bus=xhci0.0,netdev=n2 \
  -snapshot -nographic -serial mon:stdio < "$W/in" > "$W/console.log" 2>&1 &
QPID=$!

for i in $(seq 1 240); do grep -aqE "login: *$" "$W/console.log" && break; sleep 1; done
printf 'root\n' > "$W/in"; sleep 5; printf '\n' > "$W/in"; sleep 1
OFF=$(stat -c %s "$W/console.log")
printf '%s\n' 'echo "@NET $(ls /sys/class/net | tr "\n" " ")"; echo "@DISKS $(for b in /sys/block/sd* /sys/block/nvme* /sys/block/vd*; do [ -e $b ] || continue; case $(readlink -f $b/device) in */usb*) t=usb;; */ata*) t=ata;; */nvme*) t=nvme;; */virtio*) t=virtio;; *) t=other;; esac; echo -n "$(basename $b):$t "; done)"; echo "@BT $(ls /sys/class/bluetooth 2>/dev/null | wc -l)"; echo "@STATE $(systemctl is-system-running)"; echo "@ID $(. /etc/os-release; echo $ID)"; echo @DONE' > "$W/in"
for i in $(seq 1 30); do tail -c +$((OFF+1)) "$W/console.log" | grep -aq "^@DONE" && break; sleep 1; done
R=$(tail -c +$((OFF+1)) "$W/console.log" | tr -d '\r' | grep -a "^@")
printf 'poweroff\n' > "$W/in"; wait $QPID || true
echo "$R"

fail=0
check() { if eval "$2"; then echo "PASS: $1"; else echo "FAIL: $1"; fail=1; fi; }
NET=$(echo "$R" | sed -n 's/^@NET //p'); DISKS=$(echo "$R" | sed -n 's/^@DISKS //p')
check "distro is airenclave"                  '[ "$(echo "$R" | sed -n "s/^@ID //p")" = airenclave ]'
check "only loopback network interface"       '[ "$(echo $NET)" = lo ]'
check "no bluetooth"                          '[ "$(echo "$R" | sed -n "s/^@BT //p")" = 0 ]'
check "two USB disks visible (boot + data)"   '[ "$(echo $DISKS | tr " " "\n" | grep -c ":usb")" = 2 ]'
check "no NVMe/SATA/virtio disks visible"     '! echo "$DISKS" | grep -qE ":(ata|nvme|virtio)"'
check "systemd running"                       '[ "$(echo "$R" | sed -n "s/^@STATE //p")" = running ]'
exit $fail
