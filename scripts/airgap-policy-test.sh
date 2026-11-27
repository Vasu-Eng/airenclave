#!/bin/bash
# AirEnclave Vault: air-gap, storage and boot-to-RAM test in QEMU.
#
# Boots the genericx86-64 USB image (airenclave-image) under UEFI (OVMF), attached as a
# USB stick, together with hardware the policy must block: an NVMe SSD, a SATA (AHCI)
# disk, an Intel e1000e NIC and a USB network adapter, plus a second USB stick that
# must stay usable. Logs in on the serial console and checks what the OS can see.
# Then it unplugs the boot stick (QEMU monitor "device_del") and checks that the
# system keeps running from RAM.
# With MEM >= 4096 (MiB) it also checks the language model: the initramfs must have
# loaded a verified model into RAM, and llama.cpp must answer a fixed question with it.
#
# Usage: [MEM=4096] scripts/airgap-policy-test.sh <build-dir> [work-dir]   (default MEM=1024)
# Needs: MACHINE=genericx86-64 bitbake airenclave-image ovmf  (already built), KVM.
set -euo pipefail
B=$(readlink -f "${1:?usage: $0 <build-dir> [work-dir]}")
W=$(readlink -f "${2:-$(mktemp -d)}"); mkdir -p "$W"
MEM=${MEM:-1024}
D=$B/tmp/deploy/images/genericx86-64
IMG=$D/airenclave-image-genericx86-64.rootfs.wic.zst
Q=$(ls "$B"/tmp/work/x86_64-linux/qemu-helper-native/*/recipe-sysroot-native/usr/bin/qemu-system-x86_64 | head -1)
echo "work dir: $W"
echo "image:    $(readlink -f "$IMG")"

zstd -qdcf "$IMG" > "$W/boot.wic"
cp "$D/ovmf.qcow2" "$W/ovmf.qcow2"
for d in nvme sata usb; do truncate -s 64M "$W/fake-$d.img"; done
rm -f "$W/in" "$W/console.log"; mkfifo "$W/in"
sleep 1200 > "$W/in" & HOLDER=$!
trap 'kill $HOLDER 2>/dev/null || true' EXIT

"$Q" -machine q35,i8042=off -cpu Skylake-Client -enable-kvm -smp 4 -m $MEM \
  -drive if=pflash,format=qcow2,file="$W/ovmf.qcow2" \
  -device qemu-xhci,id=xhci0 \
  -drive if=none,id=boot0,format=raw,file="$W/boot.wic" -device usb-storage,id=bootstick,bus=xhci0.0,drive=boot0,bootindex=0 \
  -drive if=none,id=us0,format=raw,file="$W/fake-usb.img" -device usb-storage,id=datastick,bus=xhci0.0,drive=us0 \
  -device nvme,drive=nv0,serial=FAKENVME01 -drive if=none,id=nv0,format=raw,file="$W/fake-nvme.img" \
  -device ahci,id=ahci0 -drive if=none,id=sd0,format=raw,file="$W/fake-sata.img" -device ide-hd,drive=sd0,bus=ahci0.0 \
  -netdev user,id=n1,restrict=on -device e1000e,netdev=n1 \
  -netdev user,id=n2,restrict=on -device usb-net,bus=xhci0.0,netdev=n2 \
  -snapshot -nographic -serial mon:stdio < "$W/in" > "$W/console.log" 2>&1 &
QPID=$!

# run a command on the guest console, print lines starting with "@" (timeout $2, default 30 s)
guest() {
  local off; off=$(stat -c %s "$W/console.log")
  printf '%s; echo @DONE\n' "$1" > "$W/in"
  for i in $(seq 1 ${2:-30}); do tail -c +$((off+1)) "$W/console.log" | grep -aq "^@DONE" && break; sleep 1; done
  tail -c +$((off+1)) "$W/console.log" | tr -d '\r' | grep -a "^@" | grep -v "^@DONE" || true
}
probe='echo "@NET $(ls /sys/class/net | tr "\n" " ")"; echo "@DISKS $(for b in /sys/block/sd* /sys/block/nvme* /sys/block/vd*; do [ -e $b ] || continue; case $(readlink -f $b/device) in */usb*) t=usb;; */ata*) t=ata;; */nvme*) t=nvme;; */virtio*) t=virtio;; *) t=other;; esac; echo -n "$(basename $b):$t "; done)"; echo "@BT $(ls /sys/class/bluetooth 2>/dev/null | wc -l)"; echo "@STATE $(systemctl is-system-running)"; echo "@ID $(. /etc/os-release; echo $ID)"; echo "@ROOT $(awk "\$2==\"/\"{print \$3}" /proc/mounts | tail -n 1)"; echo "@USBMOUNTS $(grep -c "^/dev/sd" /proc/mounts)"'

for i in $(seq 1 300); do grep -aqE "login: *$" "$W/console.log" && break; sleep 1; done
grep -aq "You can now remove the USB drive" "$W/console.log" && RAMMSG=1 || RAMMSG=0
printf 'root\n' > "$W/in"; sleep 5; printf '\n' > "$W/in"; sleep 1
R1=$(guest "$probe")

# Unplug the boot stick via the QEMU monitor (Ctrl-A c toggles serial/monitor)
printf '\001c' > "$W/in"; sleep 1
printf 'device_del bootstick\n' > "$W/in"; sleep 2
printf '\001c' > "$W/in"; sleep 3; printf '\n' > "$W/in"; sleep 1
R2=$(guest "$probe; echo \"@WORKS \$(ls /usr/bin | wc -l)\"")
# Language model (after the unplug, so it must run from RAM): which one was loaded, and does llama.cpp answer correctly (greedy decoding)
RM=$(guest 'echo "@MODEL $(basename $(readlink /run/airenclave/model) 2>/dev/null)"; echo "@ANSWER $(llama-completion -m /run/airenclave/model/model.gguf -c 4096 -no-cnv --temp 0 -n 12 -p "The capital of France is" 2>/dev/null | tr "\n" " ")"' 240)

printf 'poweroff\n' > "$W/in"; wait $QPID || true
echo "--- before unplugging the boot stick"; echo "$R1"
echo "--- after unplugging the boot stick";  echo "$R2"
echo "--- language model";  echo "$RM"

fail=0
v() { echo "$1" | sed -n "s/^@$2 //p"; }
check() { if eval "$2"; then echo "PASS: $1"; else echo "FAIL: $1"; fail=1; fi; }
check "distro is airenclave"                        '[ "$(v "$R1" ID)" = airenclave ]'
check "boot message: you can remove the USB drive"  '[ $RAMMSG = 1 ]'
check "root filesystem is the RAM overlay"          '[ "$(v "$R1" ROOT)" = overlay ]'
check "USB stick is not mounted"                    '[ "$(v "$R1" USBMOUNTS)" = 0 ]'
check "only loopback network interface"             '[ "$(echo $(v "$R1" NET))" = lo ]'
check "no bluetooth"                                '[ "$(v "$R1" BT)" = 0 ]'
check "two USB disks visible (boot + data)"         '[ "$(v "$R1" DISKS | tr " " "\n" | grep -c ":usb")" = 2 ]'
check "no NVMe/SATA/virtio disks visible"           '! v "$R1" DISKS | grep -qE ":(ata|nvme|virtio)"'
check "systemd running"                             '[ "$(v "$R1" STATE)" = running ]'
check "after unplug: only the data stick remains"   '[ "$(v "$R2" DISKS | tr " " "\n" | grep -c ":usb")" = 1 ]'
check "after unplug: system still running"          '[ "$(v "$R2" STATE)" = running ]'
check "after unplug: programs still work"           '[ "$(v "$R2" WORKS)" -gt 10 ]'
if [ "$MEM" -ge 4096 ]; then
  check "a verified model was loaded into RAM"        '[ -n "$(v "$RM" MODEL)" ] && grep -aq "model .* loaded and verified" "$W/console.log"'
  check "llama.cpp answers: Paris"                    'v "$RM" ANSWER | grep -q Paris'
else
  check "no model loaded with too little RAM"         '[ -z "$(v "$RM" MODEL)" ] && grep -aq "not enough for any model" "$W/console.log"'
fi
exit $fail
