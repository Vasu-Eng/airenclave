# Image type "airenclave-os": the root filesystem as a compressed squashfs, prefixed
# by a 4096-byte header that the initramfs uses to copy it into RAM and verify it:
#
#   AIRENCLAVE-OS 1
#   size=<squashfs size in bytes>
#   sha256=<sha256 of the squashfs>
#   <zero padding up to 4096 bytes>
#   <squashfs-zst image>
#
# The wks file writes this file as a raw partition named "airenclave-os"
# (via ${IMAGE_LINK_NAME}.airenclave-os, created by create_symlinks after this task).
#
# Note: a hash stored on the same stick detects corruption (bad stick, bad copy),
# not deliberate tampering: an attacker can change both. Tamper protection needs a
# signed root of trust (Secure Boot + dm-verity), planned for hardening (CP6).

IMAGE_TYPES += "airenclave-os"
IMAGE_TYPEDEP:airenclave-os = "squashfs-zst"

IMAGE_CMD:airenclave-os () {
	# Input via the stable link name: IMAGE_NAME contains the build time, which differs
	# if the squashfs task was not re-run in this build.
	sq="${IMGDEPLOYDIR}/${IMAGE_LINK_NAME}.squashfs-zst"
	out="${IMGDEPLOYDIR}/${IMAGE_NAME}.airenclave-os"
	size=$(stat -L -c %s "$sq")   # -L: size of the target, not of the symlink
	# The initramfs copies in 4096-byte blocks (mksquashfs pads to 4 KiB by default)
	# (uses expr: BitBake's shell parser does not support shell arithmetic expansion)
	if [ "$(expr $size % 4096)" != 0 ]; then
		bbfatal "airenclave-os: squashfs size $size is not a multiple of 4096"
	fi
	sha=$(sha256sum "$sq" | cut -d' ' -f1)
	printf 'AIRENCLAVE-OS 1\nsize=%s\nsha256=%s\n' "$size" "$sha" > "$out"
	truncate -s 4096 "$out"
	cat "$sq" >> "$out"
}
