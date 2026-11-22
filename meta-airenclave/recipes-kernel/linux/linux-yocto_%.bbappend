# AirEnclave Vault kernel policy, applied only when DISTRO = "airenclave".
#
# The policy is a small kernel-metadata ("kmeta") directory with one feature:
#   airenclave-kmeta/features/airenclave/airenclave-policy.scc
#     -> airenclave-no-comms.cfg         : no network, wireless or Bluetooth drivers
#     -> airenclave-usb-storage-only.cfg : no internal-disk drivers; USB (+UAS) and SD only
#
# Why KERNEL_FEATURES and not plain .cfg files in SRC_URI: SRC_URI fragments are
# merged *before* KERNEL_FEATURES, so later features (e.g. qemu's cfg/virtio.scc,
# which sets CONFIG_VSOCKETS=y) silently overrode them. Appending our feature last
# makes the policy win.
FILESEXTRAPATHS:prepend := "${THISDIR}:"

SRC_URI:append:airenclave = " file://airenclave-kmeta;type=kmeta;name=airenclave-kmeta;destsuffix=airenclave-kmeta"
KERNEL_FEATURES:append:airenclave = " features/airenclave/airenclave-policy.scc"
