# AirEnclave Vault kernel policy, applied only when DISTRO = "airenclave".
#
# The policy is a small kernel-metadata ("kmeta") directory with one feature:
#   files/airenclave-kmeta/features/airenclave/airenclave-policy.scc
#     -> airenclave-no-comms.cfg         : no network, wireless or Bluetooth drivers
#     -> airenclave-usb-storage-only.cfg : no internal-disk drivers; USB (+UAS) and SD only
#     -> airenclave-ramboot.cfg          : squashfs, overlayfs, loop for booting from RAM
#
# Why KERNEL_FEATURES and not plain .cfg files in SRC_URI: SRC_URI fragments are
# merged *before* KERNEL_FEATURES, so later features (e.g. qemu's cfg/virtio.scc,
# which sets CONFIG_VSOCKETS=y) silently overrode them. Appending our feature last
# makes the policy win.
# Conditional on the distro: kernel-yocto checksums every kernel fragment found in
# FILESEXTRAPATHS directories, so an unconditional path would change linux-yocto's
# signatures for every distro (caught by yocto-check-layer test_signatures).
FILESEXTRAPATHS:prepend:airenclave := "${THISDIR}/files:"

SRC_URI:append:airenclave = " file://airenclave-kmeta;type=kmeta;name=airenclave-kmeta;destsuffix=airenclave-kmeta"
KERNEL_FEATURES:append:airenclave = " features/airenclave/airenclave-policy.scc"
