# Security policy

This repository contains the Yocto layers `meta-airenclave` (distro AirEnclave Vault)
and `meta-rag`.

## Reporting a vulnerability

Please report security issues **privately** by email to the maintainer:
`kesharwanivasudev@gmail.com`. Do not open a public issue for an unfixed
vulnerability. Include the affected branch and commit, how to reproduce, and the impact.
You will get an acknowledgement, and a fix or mitigation plan will be agreed before
public disclosure.

Vulnerabilities in upstream components (Linux kernel, OpenEmbedded-Core, BusyBox,
systemd, llama.cpp, ...) should also be reported to the respective upstream project.

## Supported branches

| Branch | Supported |
|---|---|
| `wrynose` | yes (current development) |

## Security design and current limits

Design goals: no network, wireless or Bluetooth drivers in the kernel; internal disks
not accessible (no NVMe/SATA/SCSI-HBA drivers); the OS runs from RAM and the boot
medium can be removed; user data only on chosen external USB/SD storage.

Known limits at this stage:
- **Development images allow passwordless root login on the local console.** Do not
  deploy them.
- The OS image SHA-256 check detects corruption, not deliberate tampering. Secure Boot
  and dm-verity are planned but not implemented.
- User data encryption (LUKS) is planned but not implemented.
- No security certification or accreditation is claimed.
