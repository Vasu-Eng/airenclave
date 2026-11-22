# AirEnclave Vault

An air-gapped Linux OS for offline AI on sensitive documents, built with the Yocto
Project. It boots on standard x86-64 laptops from a USB stick, loads itself into RAM
(the stick can then be removed), and has no network, wireless or Bluetooth drivers.
Internal disks are not accessible.

## Repository layout

| Path | Content |
|---|---|
| `meta-airenclave/` | Distro layer: distro policy, kernel policy, images, initramfs. See its README |
| `meta-rag/` | Software layer: offline LLM runtime and RAG tools (in progress). See its README |
| `scripts/airgap-policy-test.sh` | QEMU/OVMF test of the air-gap, storage and boot-to-RAM policy |
| `PROGRESS.md` | Development log, decisions and test results |
| `LICENSE` | MIT |
| `SECURITY.md` | How to report vulnerabilities; current limits |

Branch `wrynose` targets the Yocto Project release of the same name.

## Quick start

See `meta-airenclave/README.md`.

## Maintainer

Vasu-Eng <kesharwanivasudev@gmail.com>. Send patches as pull requests or with `git send-email`.
