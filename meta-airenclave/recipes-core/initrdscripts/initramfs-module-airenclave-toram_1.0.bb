SUMMARY = "AirEnclave Vault initramfs module: copy the OS into RAM"
DESCRIPTION = "initramfs-framework module that copies the squashfs OS from the USB stick \
into RAM, verifies its sha256, and mounts it with a tmpfs overlay, so the stick can be \
removed after boot. Enabled with the kernel option airenclave.toram."
LICENSE = "MIT"
LIC_FILES_CHKSUM = "file://${COMMON_LICENSE_DIR}/MIT;md5=0835ade698e0bcf8506ecda2f7b4f302"

SRC_URI = "file://airenclave"

S = "${UNPACKDIR}"

inherit allarch

do_install() {
    install -d ${D}/init.d
    # 85: before 90-rootfs, which then finds the root already mounted
    install -m 0755 ${S}/airenclave ${D}/init.d/85-airenclave
}

FILES:${PN} = "/init.d/85-airenclave"
RDEPENDS:${PN} = "initramfs-framework-base busybox"
