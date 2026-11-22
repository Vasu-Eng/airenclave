# meta-airenclave

Distro layer for **AirEnclave Vault**: an air-gapped Linux OS for offline AI on
sensitive documents. It boots from a USB stick, copies itself into RAM, and the stick
can then be removed. Built with the Yocto Project / OpenEmbedded.

## What this layer provides

| Item | Purpose |
|---|---|
| `conf/distro/airenclave.conf` | Distro `airenclave` ("AirEnclave Vault"), standalone on OE-Core. `DISTRO_FEATURES` **allowlist** (no bluetooth, wifi, 3g, nfc, zeroconf, nfs, ipv6, x11, wayland), systemd without networkd/resolved/timesyncd, kernel with bundled initramfs |
| `recipes-kernel/linux/` | `linux-yocto` bbappend + kmeta feature (`files/airenclave-kmeta/`) `features/airenclave/airenclave-policy.scc`, applied last: **no network, wireless or Bluetooth drivers**, **no internal-disk drivers** (NVMe, SATA/AHCI, SCSI HBAs), USB storage (+UAS) and SD only, squashfs/overlayfs for booting from RAM |
| `recipes-core/images/airenclave-image.bb` | Product image (squashfs OS + UEFI USB `.wic`) |
| `recipes-core/images/airenclave-initramfs.bb` | Initramfs bundled into the kernel |
| `recipes-core/initrdscripts/initramfs-module-airenclave-toram` | initramfs-framework module: copies the OS into RAM, verifies its SHA-256, mounts it with a RAM overlay |
| `classes-recipe/image_types_airenclave.bbclass` | Image type `airenclave-os` (header + squashfs) |
| `files/wic/airenclave-usb.wks.in` | USB layout: EFI system partition + raw `airenclave-os` partition |
| `conf/templates/airenclave/` | Build configuration template (`TEMPLATECONF`) |

All kernel changes only apply when `DISTRO = "airenclave"`. Adding this
layer without selecting the distro changes nothing.

## Dependencies

- openembedded-core, branch `wrynose` (layer `core`)
- For the `genericx86-64` machine: meta-yocto-bsp (`meta-yocto`, branch `wrynose`)

Release: `LAYERSERIES_COMPAT_airenclave = "wrynose"` (branch `wrynose` of this repository).

## Usage

```sh
TEMPLATECONF=$PWD/airenclave/meta-airenclave/conf/templates/airenclave \
    source source/oecore/oe-init-build-env build
MACHINE=genericx86-64 bitbake airenclave-image
```

The USB image is `tmp/deploy/images/genericx86-64/airenclave-image-genericx86-64.rootfs.wic.zst`.
Write it with `bmaptool copy` to a **USB stick you have identified with `lsblk`**.

`scripts/airgap-policy-test.sh <build-dir>` (repository root) boots the image in QEMU/OVMF
with emulated NVMe, SATA and network devices and checks the policy. It needs
`MACHINE=genericx86-64 bitbake airenclave-image ovmf` and KVM.

## Status and limits

Development stage. **The image currently allows passwordless root login on the local
console (development setting in local.conf). It is not a hardened production image.**
The SHA-256 check in the initramfs detects corruption, not tampering (no Secure Boot or
dm-verity yet). No security certification is claimed. See `../SECURITY.md`.

## Maintainer

Vasu-Eng <kesharwanivasudev@gmail.com>

## Contributing / sending patches

Send patches as pull requests on the project repository, or with `git send-email`
to the maintainer address above. Use the subject prefix `[meta-airenclave][wrynose]`.
Patches to files outside this repository must carry an `Upstream-Status:` tag, as
described in the OpenEmbedded patch guidelines.

## License

MIT, see `../LICENSE`. Recipes describe the licences of the software they build;
check the image's license manifest and SPDX SBOM for the full list.
