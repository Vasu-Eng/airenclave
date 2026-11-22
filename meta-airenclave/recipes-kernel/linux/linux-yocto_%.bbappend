# AirEnclave Vault kernel policy, applied only when DISTRO = "airenclave":
#  - airenclave-no-comms.cfg       : no network, wireless or Bluetooth drivers
#  - airenclave-usb-storage-only.cfg: no internal-disk drivers; USB (+UAS) and SD only
FILESEXTRAPATHS:prepend := "${THISDIR}/files:"

SRC_URI:append:airenclave = " \
    file://airenclave-no-comms.cfg \
    file://airenclave-usb-storage-only.cfg \
"
