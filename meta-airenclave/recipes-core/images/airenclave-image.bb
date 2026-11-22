SUMMARY = "AirEnclave Vault: air-gapped OS that boots from USB into RAM"
DESCRIPTION = "Minimal systemd image for the AirEnclave Vault distro. On genericx86-64 \
it is packed as a squashfs OS partition on a UEFI USB stick; the bundled initramfs \
copies it into RAM so the stick can be removed after boot."
LICENSE = "MIT"

inherit core-image

# Base system + what the machine recommends (kernel modules, curated firmware).
# core-image-minimal only installs packagegroup-core-boot, which ignores
# MACHINE_EXTRA_RRECOMMENDS, so list it explicitly.
IMAGE_INSTALL = "packagegroup-core-boot ${MACHINE_EXTRA_RRECOMMENDS} ${CORE_IMAGE_EXTRA_INSTALL}"
IMAGE_LINGUAS = " "

# Our image type (squashfs + header) and the USB disk layout that uses it
IMAGE_CLASSES += "image_types_airenclave"
IMAGE_FSTYPES:append = " airenclave-os"
IMAGE_TYPEDEP:wic:append = " airenclave-os"
WKS_FILE = "airenclave-usb.wks.in"
