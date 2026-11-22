SUMMARY = "AirEnclave Vault initramfs: copies the OS into RAM"
DESCRIPTION = "Small initramfs (bundled into the kernel) built on initramfs-framework. \
The airenclave module copies the squashfs OS from the USB stick into RAM, verifies it, \
mounts it with a RAM overlay and hands over to systemd. Without the airenclave.toram \
boot option it falls back to the normal root= mount (used for QEMU tests)."
LICENSE = "MIT"

PACKAGE_INSTALL = " \
    initramfs-framework-base \
    initramfs-module-airenclave-toram \
    initramfs-module-rootfs \
    ${VIRTUAL-RUNTIME_base-utils} \
    base-passwd \
    ${ROOTFS_BOOTSTRAP_INSTALL} \
"

# Same structure as oe-core's core-image-minimal-initramfs
IMAGE_FEATURES = ""
IMAGE_LINGUAS = ""
PACKAGE_EXCLUDE = "kernel-image-*"
IMAGE_NAME_SUFFIX ?= ""
IMAGE_FSTYPES = "${INITRAMFS_FSTYPES}"

inherit core-image

IMAGE_ROOTFS_SIZE = "8192"
IMAGE_ROOTFS_EXTRA_SPACE = "0"
