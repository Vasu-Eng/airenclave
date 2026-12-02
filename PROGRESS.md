# meta-rag — Progress

Offline Voice + RAG Assistant: Yocto image for x86-64, booting from USB.

## Current checkpoint

**CP3 — LLM runtime: IN PROGRESS.** Done: llama-cpp recipe, Granite tiers, model recipes, one partition per model,
model copied into RAM and verified at boot, QEMU test 14/14 (see "CP3" below). Hardware test done on the
ASUS Vivobook 16 (2026-12-02): model M loaded into RAM at boot, runs with the USB stick removed, see "Benchmarks".
Next: `-t 4,6,8` + `-tb`, RAM under load, open-source Vulkan (Intel + NVK), signature verification on the build host.
CP2 — Layer foundation: DONE (tag `cp-2`, 2026-11-23).

## Product decisions (from the user)

- **2026-11-22: scope = OS + benchmark-driven RAG pipeline (the USP).** Voice (STT/TTS), Bluetooth audio and
  the kiosk web UI are deferred. The interface for now is a CLI. The business context is in `yocto_project/plan.pdf`
  ("Tier 1: Sovereign AI Live USB"). Target users: defence and research.
- **2026-11-22: no wireless or wired communication at all**: no Bluetooth, Wi-Fi, Ethernet, USB network
  adapters (usbnet/RNDIS/CDC/r8152, phone tethering), PPP/WWAN, NFC, Thunderbolt networking. Enforced in
  the **kernel** (drivers not built), not only by disabling services. Loopback (`lo`) stays for local IPC.
  This **supersedes** the earlier "keep Bluetooth for headphones" decision.
- **2026-11-22: storage policy: user data only on external USB storage.** The OS asks where to store
  files and offers only USB mass-storage devices. Internal SSD/HDD (NVMe, SATA/AHCI, eMMC) must never be
  usable. Enforce in the kernel by not building the internal-disk drivers, with udev/app filtering as
  a second layer.
- **2026-11-22: "boot, then remove the stick" (copy-to-RAM).** The user plugs in the USB, it boots, the whole OS is
  loaded into RAM, and a message says the USB can now be removed. Planned for CP6. Design notes:
  - rootfs shipped as a compressed read-only **squashfs** file on the stick. An **initramfs** (bundled into the
    kernel) copies it into tmpfs, verifies its checksum, mounts it from RAM with a tmpfs overlay for writes,
    **unmounts the stick completely**, then switch_root to systemd, which shows the "you can remove the USB" message.
  - The model must also be in RAM. llama.cpp mmaps the model, so a file on tmpfs is not loaded twice.
  - Consequence: user documents/index cannot live on the boot stick if it is removed. They go on a separate USB
    drive or SD card (storage chooser, CP4), or the user keeps the stick in. Decide in CP4.
  - Boot time depends on stick speed (~2.5 GB: ~12 s at 200 MB/s on USB 3, ~90 s at 30 MB/s on cheap USB 2). Show progress.
- **2026-11-23: focus = military/defence product (AirEnclave Vault).** A Windows/Linux "local AI studio" app idea
  is parked (not in scope).
- **2026-11-23: interface.** RAG app with a branded **TUI** (keyboard, full-screen text) in CP4, plus a CLI mode for
  scripting and benchmarks. Console branding (GRUB title, clean boot, banner) in CP6. A GUI only if customers ask,
  and then **native (Qt/Slint), never a browser engine. No browser components in the product, ever.**
- **2026-11-23: hardware target.** **Minimum 4 GB RAM supported; 8 GB recommended** (state this clearly in docs and
  on the boot report). Test hardware now: 16 GB laptops only (TUF F15; Meteor Lake laptop); 8 GB and 4 GB machines
  later. Until then, low-end is simulated in QEMU (`-m 4G/8G`, `-smp 2`, `-cpu` models without AVX2).
- **2026-11-23: benchmark-based model configuration (core of the USP).** Design:
  - Several model **tiers** on the stick (illustrative sizes, actual models chosen in CP3 after licence checks):
    S ~0.5-1.5B Q4 (~0.4-1 GB) for 4 GB / no-AVX2 laptops; M ~3-4B Q4 (~2-2.5 GB) for 8 GB; L ~7-8B Q4 (~4.5-5 GB)
    for 16 GB+ or a usable GPU.
  - At boot: **probe** (RAM total/free, CPU cores + AVX2/AVX-512/VNNI, GPU + VRAM), then a few-second
    **`llama-bench`** per tier that fits; pick the **largest tier meeting the speed target**; show a hardware/benchmark
    report on screen.
  - **Copy only the chosen model into RAM** (tiers stored separately on the stick), so 4 GB laptops never load L.
  - Save the chosen config on the user's data stick, keyed by a hardware fingerprint, so the next boot skips the benchmark.
  - llama.cpp built with **all CPU variants + runtime dispatch** (baseline x86-64 up to AVX-512), so old CPUs work.
  - RAG parameters (context length, top-k, batch sizes) scale with the tier (CP4/CP5).
  - Speed target: the user has not set one yet. **Default proposal: generation >= 5 tokens/s and first answer
    <= ~10 s, configurable.**
  - Split: CP3 = runtime with all CPU variants + llama-bench, 2-3 licence-checked tiers, separate model storage,
    manual benchmarks per tier on the TUF. CP5 = automatic probe/benchmark/selection + saved config + RAG benchmark report.
- **2026-11-23: GPU strategy.** (1) **Open-source Vulkan first** in the standard image: llama.cpp Vulkan backend,
  Mesa ANV (Intel iGPU) + **NVK** (NVIDIA, e.g. the TUF's RTX 3050 Ti; needs a Mesa bbappend because oe-core's Mesa
  does not offer the nouveau Vulkan driver) + nouveau kernel driver + NVIDIA GSP firmware. The benchmark chooses CPU
  vs GPU per laptop. (2) **Next variant: `airenclave-image-nvidia` with NVIDIA's proprietary driver + CUDA.** Read the
  current CUDA EULA / driver licence (redistributable files and conditions) before building it. Costs noted:
  ~1-2 GB extra (RAM boot!), an out-of-tree kernel module, closed binaries (an audit trade-off).
- **2026-11-23: selection weighs speed and answer quality,** tuned from the benchmark (user: "both").
- **2026-11-23: model family = IBM Granite only** (Apache-2.0 per HF metadata; official IBM GGUF files with `.sig`
  signatures; RAG/enterprise focus). Rejected: Llama (Meta AUP lists military/warfare as prohibited; confirmed in HF
  metadata), Gemma (gated custom terms), Qwen2.5-3B (Qwen Research License, non-commercial). Qwen3 (Apache-2.0)
  considered as a second family, but the user chose Granite alone. Phi-4-mini (MIT) is a possible later extra.
- **2026-11-23: model tiers (user chose option C for L: ship both, the benchmark picks).** All Q4_K_M, Apache-2.0,
  values read directly from `https://huggingface.co/api/models/ibm-granite/<repo>?blobs=true` (LFS sha256 + size):

  | Tier | Model (repo `ibm-granite/…-GGUF`, file `…-Q4_K_M.gguf`) | Arch (GGUF) | Bytes | sha256 | Repo commit |
  |---|---|---|---|---|---|
  | S (4 GB) | granite-4.0-h-1b | granitehybrid | 901162208 | da3d737121a96f3c9a316685212376257a7f167b74380855666dd488d6af3bcb | 408580999f394d67b425c1e99ae9fe4a540c9672 |
  | M (8 GB) | granite-4.2-3b | granite (dense) | 2244011552 | e0406663965846ae22a403456eb826ccce5f450840491f71952f18a7cb78e7d5 | c40945d71cd90f249a56985e8155551a9188dc30 |
  | L-fast | granite-4.0-h-tiny (MoE 64 experts, 6 active) | granitehybrid | 4230976352 | 5a38b08c441ae1adbafb1d2b8a7167e0d48734d83af68b268cefea1eec553dcd | 240a43d5efe7bdcfa4205b0019bb95e4cc6e5315 |
  | L-quality | granite-4.2-8b | granite (dense) | 5347917952 | 16a9369d0805f80b7377d25d87f937a90c05dc04ad79173a52001e42c9aab311 | 93f3f6a8938ee922b784cf4e5b4203cd3428df8f |

  Total ~12.7 GB of models, so the **USB stick must be 32 GB**. Only the chosen tier is copied into RAM.
  Architecture checked from the first 8 KB of each GGUF (`general.architecture`); llama.cpp b12634 `src/llama-arch.cpp`
  has both `granite` and `granitehybrid`. Rejected: granite-4.0-h-micro (4.2-3b is much stronger for +0.3 GB),
  granite-4.1 (superseded, and its repos have no signature).
  Quality (IBM model cards, MMLU-Pro): 4.0 h-micro 43.5, h-tiny 44.9; 4.2-3b 67.8, 4.2-8b 74.0. Different eval setups
  (4.2 likely in thinking mode), so this is not an exact comparison. Our own benchmark decides.
  4.2 "thinks" by default (`<think>`); it also has non-thinking and low-effort modes. Choose per tier from the benchmark.
- **Model signatures (`.sig`, 4.2: `model.sig`)**: Sigstore bundle v0.3, DSSE in-toto, predicate
  `https://model_signing/signature/v1.0` (OpenSSF `model_signing`), listing file names + sha256.
  4.0: X.509 code-signing certificate "International Business Machines Corporation", issued by DigiCert Trusted G4
  Code Signing RSA4096 SHA384 2021 CA1, no transparency-log entry. 4.2: Sigstore keyless, Fulcio certificate SAN
  `Granite-sign@ibm.com`, 1 Rekor entry + timestamp. The signed digests equal the HF sha256 above (checked for
  h-1b and 4.2-3b). **So far only decoded, not cryptographically verified.** Plan: verify with `model_signing` on the
  build host (never on the device) and keep the bundle and its result in the evidence pack.
- **Models: permissive licences only** (Apache-2.0 / MIT, checked per model). No Llama (its acceptable use policy forbids military use).

## Checkpoint plan (revised 2026-11-22)

| CP | Content | Status |
|---|---|---|
| CP0 | Inspect workspace and host | ✅ `cp-0` |
| CP1 | Minimal bootable x86-64 image (QEMU + USB) | ✅ `cp-1` |
| CP1.5 ✅ `cp-1.5` | Own distro (user writes it, guided): air-gap policy (no NTP/DNS/network services), DISTRO_FEATURES, licence policy; **kernel fragments: no BT/Wi-Fi/LAN/USB-net, no internal-disk drivers (NVMe/SATA/eMMC)**; enable UAS for fast USB storage | next |
| CP1.6 ✅ `cp-1.6` | Boot to RAM: initramfs copies the squashfs OS into RAM, USB removable after boot | done |
| CP2 ✅ `cp-2` | meta-rag layer foundation, `yocto-check-layer` clean (was CP3) | |
| CP3 | llama.cpp runtime + model package; tok/s and RAM (was CP4) | |
| CP4 | RAG pipeline (text, CLI) + **storage chooser: pick an external USB drive** for documents/index (was CP5) | |
| CP5 | Benchmark-driven tuning (USP): boot-time hardware probe + auto model/backend; RAG benchmark suite + report | |
| CP6 | Production image and hardening: RAM-only/read-only root, LUKS data, internal disks never mounted (was CP7) | |
| CP7 | Compliance and publishing: SBOM, CVE, no-network evidence, CI, Layer Index (was CP8) | |
| Later | STT, TTS, voice loop, kiosk web UI | deferred |

### Kernel facts that drive CP1.5 (linux-yocto 6.18.24 genericx86-64 `.config`, CP1 build)
Built in (`=y`): NET, INET, BT, WIRELESS, WLAN, ETHERNET (E1000E), RFKILL, NVME_CORE, BLK_DEV_NVME, ATA,
SATA_AHCI, MMC, MMC_SDHCI, MMC_SDHCI_PCI, SCSI, BLK_DEV_SD, USB_STORAGE. Modules: PPP, USB_NET_DRIVERS,
USB_USBNET, USB_RTL8152. Not set: USB_UAS.

- **2026-11-22: no networking in the product.** No SSH, no Wi-Fi, no Ethernet services. SSH is not a pass
  criterion. The dev-only SSH setting stays in the CP1 config (as tested) and is removed when the
  production/dev images are split (CP7) or earlier if convenient.
- **2026-11-22: keep Bluetooth, for headphones/headsets** (audio in/out for the voice loop). This changes
  the original CP7 plan ("Bluetooth left out"). Implications:
  - Kernel: BT is built in (`CONFIG_BT=y`); check the BT HCI USB/Intel drivers. The firmware
    `linux-firmware-ibt` must be added back (removed in CP1 as unused). The TUF has Intel CNVi (AX-series).
  - Userspace: BlueZ plus an audio bridge (bluez-alsa or PipeWire). Choose in CP2/CP6 (trade-off, ask the user).
  - A BT headset mic uses the HFP profile (narrowband, 8 kHz CVSD or 16 kHz mSBC). Whisper wants 16 kHz, so
    mSBC is OK but quality is lower than the built-in or USB mic. Offline pairing needs a local UI or CLI
    (`bluetoothctl`).

## Workspace

- The workspace root is `~/Projects/yocto_project` (shared with the earlier RPi5 learning project).
  Since CP1.5 the git repo is `yocto_project/airenclave/` (branch `wrynose`). It holds two layers:
  `meta-rag/` (software recipes: llama.cpp, RAG tools, later) and `meta-airenclave/` (distro policy,
  kernel policy, wks, build templates), plus `scripts/` and this file. (Before CP1.5 the repo was
  `yocto_project/meta-rag/`, a single layer.)
- The build directory is `yocto_project/build/` (reused for this project).
- The earlier RPi5 build output was backed up to `~/Projects/backup/yocto_build_backup/`
  (downloads 8.0 GB, sstate-cache 3.7 GB, tmp 43 GB).

## Layer stack and release

The release is **`wrynose`** (OE-Core `LAYERSERIES_CORENAMES`, DISTRO_VERSION 6.0.2,
BitBake 2.18.0). There is no `poky` repo for wrynose (no `wrynose` branch on
git.yoctoproject.org/poky). It is split into bitbake + openembedded-core + meta-yocto.

| Layer | Path | Pinned commit | How verified |
|---|---|---|---|
| bitbake | `source/bitbake` | `acfe02fa38b5da9e6a36c6cedcf91d4fcbefbfbd` | tarball `backup/yocto_source_backup/bitbake-<sha>.tar.bz2`, `diff -rq` against the tree: identical (ignoring `__pycache__`) |
| openembedded-core | `source/oecore` | `5d1aa5c806c061a2994f4decb59016610f093213` | same method, identical |
| meta-yocto (meta-poky, meta-yocto-bsp) | `source/meta-yocto` | `24c24cef5d1523fefe43a3e3d34667b37ae551f3` | same method, identical |
| meta-openembedded | not yet cloned | `wrynose` tip at inspection: `c0fcd7cca3760ef24e087ac4a31b8f357cb204da` | `git ls-remote` |
| meta-whisper | not yet cloned | `main` tip: `6d7cb57d893a22e42745965295f5bd35394edd81` (2024-07-02) | `git ls-remote` + scratch clone |
| meta-rag | `meta-rag/` | this repo | — |

The `wrynose` branch tips seen on 2026-11-20 were oe-core `33a6bd6c…` and meta-yocto `b6051154…`.
We are pinned to older commits.

## Host / test laptop (detected 2026-11-20)

- CPU: Intel Core i7-12700H, 6P+8E = 14 cores / 20 threads. AVX, AVX2, AVX-VNNI, FMA, F16C. **No AVX-512.**
- RAM: 15 GiB (+29 GiB swap on the host).
- GPU: Intel Iris Xe Alder Lake-P `[8086:46a6]` and NVIDIA RTX 3050 Ti Mobile 4 GB `[10de:25a0]`.
- Audio: Intel PCH HDA `[8086:51c8]` on `snd_hda_intel` (legacy HDA, not SOF). USB C-Media audio
  `0b05:6203` is the mic fallback. The NVIDIA HDMI audio is unused.
- Network (to be left out of production): Intel CNVi Wi-Fi `[8086:51f0]`, Intel I219-LM Ethernet `[8086:1a1e]`.
- Internal disks (**the image must never mount or write these**): `nvme1n1` (Intel 512 GB, host OS) and `nvme0n1` (Crucial P3 500 GB).
- Firmware: UEFI, Secure Boot disabled.
- KVM: `/dev/kvm` rw for user `dev` (ACL).
- Disk: /home has 54 GB free, `/` has 76 GB free. **Below the ~100 GB target.**

Suggested parallelism: `BB_NUMBER_THREADS = "10"`, `PARALLEL_MAKE = "-j 10"`, so large C++ builds
don't push 15 GiB into swap. Revisit once we have measurements.

## meta-whisper assessment (read only, not yet built)

- It provides Python **openai-whisper** (`whisper_git.bb`), not whisper.cpp. It depends on PyTorch, numba,
  llvmlite (prebuilt wheel), tiktoken (Rust), ffmpeg, plus Intel oneAPI/MKL/compute-runtime/IGC recipes
  under non-free licences (EULA, ISSL).
- `LAYERSERIES_COMPAT_meta-whisper = "scarthgap"`, so it is **incompatible with wrynose** as is.
- Its README needs `meta-python-ai` (zboszor), but `LAYERDEPENDS` only lists `core`.
- `ffmpeg_6.1.%.bbappend` matches no recipe on wrynose (ffmpeg is 8.0.1), so it will fail to parse.
- Its models are PyTorch `.pt` files (pinned by sha256), which whisper.cpp can't use.
- To be formally tried in CP2. A `whisper-cpp` recipe in meta-rag is the likely alternative.

## Model size guidance (from RAM/VRAM)

- LLM: 3–4B Q4_K_M (about 2–2.5 GB) is comfortable and fits fully in 4 GB VRAM. 7–8B Q4_K_M (about 4.5–5 GB) is the upper limit (CPU or partial offload).
- Whisper: base/small; medium is the limit.
- Embeddings: about 100–350 MB class model.
- Final choices (and licences) in CP4/CP5.

## Done

- [x] CP0: workspace, layers and host inspected; meta-rag repo initialised (tag `cp-0`).
- [x] CP1: build config, a minimal `conf/layer.conf`, and a safe USB wks
  (`files/wic/offline-ai-usb.wks.in`: no swap, `--use-uuid` on all partitions).
  wrynose requires wks files under `files/wic/` (sanity check error otherwise).
- [x] CP1: build config kept as a TEMPLATECONF template in `conf/templates/offline-ai/`.
  Recreate a build dir with:
  `TEMPLATECONF=$PWD/meta-rag/conf/templates/offline-ai source source/oecore/oe-init-build-env build`
  (since CP1.5: `TEMPLATECONF=$PWD/airenclave/meta-airenclave/conf/templates/airenclave source source/oecore/oe-init-build-env build`)
- [x] CP1: `core-image-minimal` for qemux86-64 built: 5628 tasks, 0 errors, 4 warnings
  (3 upstream fetch failures resolved from mirrors, plus the expected "no bb files in meta-rag").

### CP1 build configuration (summary)

- DISTRO `poky` 6.0.2, `INIT_MANAGER = "systemd"`, `INHERIT += "rm_work"`.
- `BB_NUMBER_THREADS = "10"`, `PARALLEL_MAKE = "-j 10"`.
- `DL_DIR` = `yocto_project/downloads`, `SSTATE_DIR` = `yocto_project/sstate-cache` (new and shared; not the backup).
- `DEFAULTTUNE:qemux86-64 = "core2-64"`, so QEMU uses the same generic baseline as
  genericx86-64 (upstream qemux86-64 default is x86-64-v3 / AVX2) and both share packages.
- DEV ONLY: `ssh-server-openssh allow-empty-password empty-root-password allow-root-login` (removed in CP7).
- genericx86-64: `WKS_FILE = "offline-ai-usb.wks.in"`, `EFI_PROVIDER = "grub-efi"`. The full
  `linux-firmware` is replaced by **i915 + rtl-nic only**: the linux-yocto kernel has no IWLWIFI or
  DRM_AMDGPU, so their firmware is dead weight (172 MB down to 75 MB `.wic.zst`).
- genericx86-64: `CORE_IMAGE_EXTRA_INSTALL:append = " ${MACHINE_EXTRA_RRECOMMENDS}"`.
  core-image-minimal only installs packagegroup-core-boot, which ignores MACHINE_EXTRA_RRECOMMENDS,
  so without this there are no kernel modules (i915, snd-hda-intel, r8169) and no firmware.
  Replaced by a proper image recipe in CP7.
- Checked: `udev-extraconf` (automounter) is not in the image dependency list.

### CP1 USB image under UEFI in QEMU (2026-11-20)

`runqemu genericx86-64 tmp/deploy/images/genericx86-64/core-image-minimal-genericx86-64.rootfs.wic.zst ovmf kvm nographic slirp snapshot`
(after `MACHINE=genericx86-64 bitbake ovmf`)
- Partition table: GPT. p1 = EFI System Partition (`C12A7328…`, label `esp`), p2 = ext4 rootfs, no swap.
  Upstream's p1 was "Microsoft basic data", so we fixed it with `--part-type`.
- GRUB `root=PARTUUID=<rootfs PARTUUID>`. fstab mounts `/boot` by FAT UUID only.
- OVMF (EDK II, EFI 2.7), then GRUB-EFI, kernel, systemd `running`, no failed units ✅. Console login and SSH ✅.
- `/usr/lib/firmware` has i915 (10 `adlp_*` blobs for the laptop's Alder Lake-P iGPU) and rtl_nic. 453 kernel modules plus modules.dep.
- Image: `core-image-minimal-genericx86-64.rootfs-20261119222449.wic.zst`, 75 MB, sha256 `b490ee50cc17960f9e7831b2cd3091c9c9b892cc859d37891accaddfb9104aec`.

### Kernel config findings (linux-yocto 6.18.24, genericx86-64 standard)

- Built in: E1000E (laptop Ethernet, no firmware needed), NVMe, xHCI, usb-storage, VFAT, EFI_STUB, BT.
- Modules: DRM_I915, SND_HDA_INTEL, R8169, CFG80211.
- **Not set**: IWLWIFI, DRM_AMDGPU, DRM_NOUVEAU, DRM_XE, **SND_USB_AUDIO** (so the USB mic fallback needs a
  kernel fragment in CP2), USB_UAS, SOF.

### CP1 QEMU test (2026-11-20, `runqemu qemux86-64 kvm nographic slirp snapshot`)

- `.zst` rootfs images need the `snapshot` option for runqemu.
- Kernel 6.18.24-yocto-standard. Reached `multi-user.target`, `systemctl is-system-running` = running, no failed units.
- Serial console login as root ✅
- SSH: `ssh -p 2222 root@localhost` ✅, `sshd.socket` active.
- Rootfs 126 MB (98 MB used). The guest has about 217 MB RAM by default.

### CP1.5 — AirEnclave Vault distro (2026-11-22)

Files (all in `meta-airenclave/`):
- `conf/distro/airenclave.conf`: standalone on OE-Core (poky no longer in bblayers). DISTRO_FEATURES allowlist
  via `DISTRO_FEATURES_DEFAULTS = "acl xattr ext2 vfat pci ipv4 seccomp ldconfig alsa"` (+ systemd usrmerge).
  systemd without networkd/resolved/nss-resolve/timesyncd. TARGET_VENDOR `-airenclave`. Hash equivalence.
  Kernel debug info for SPDX. `INCOMPATIBLE_LICENSE` (GPLv3) prepared but commented: **decision pending**.
- `recipes-kernel/linux/linux-yocto_%.bbappend` + `airenclave-kmeta/features/airenclave/`:
  `airenclave-policy.scc` -> `airenclave-no-comms.cfg`, `airenclave-usb-storage-only.cfg`, added through
  `KERNEL_FEATURES:append:airenclave`, so it is merged **after** all BSP features.
  - **Lesson:** as plain `.cfg` in SRC_URI they were merged *before* KERNEL_FEATURES, and qemu's `cfg/virtio.scc`
    silently re-enabled VSOCKETS and SCSI_LOWLEVEL. `do_kernel_configcheck` did not report it, because
    the last value matched the .config. Always verify the final `.config`, not just the audit.
  - The audit now reports ~85 "did not make it" notes. These are all upstream feature options (Ethernet
    vendors, Wi-Fi, BT sub-options, USB-net, SATA, ISDN) forced off by our parent options. Expected.
- No-comms: NETDEVICES (all NICs incl. USB-net/tethering, PPP, virtio-net, Thunderbolt-net), WIRELESS, WLAN,
  RFKILL, BT, NFC, WWAN, IEEE802154, CAN, VSOCKETS, USB_GADGET, IPV6 (auto-created `sit0`), NET_IPIP,
  NET_IPGRE_DEMUX, NFSD, NFS_FS all off. INET stays (loopback).
- Storage: BLK_DEV_NVME, NVME_CORE, ATA (SATA/AHCI/PATA), SCSI_LOWLEVEL (SAS/RAID HBAs, virtio-scsi) off.
  USB_STORAGE + **USB_UAS** (new) on. SD: MMC, MMC_BLOCK, SDHCI PCI/ACPI, Realtek RTSX PCI/USB readers on.
  **Open:** internal eMMC uses the same SDHCI driver, so filter in userspace (mmc type "MMC" vs "SD") in CP4/CP6.
- Build config: DISTRO airenclave, no SSH (dev image keeps passwordless console root), firmware i915 only.
  USB image `.wic.zst` = 63 MB (`core-image-minimal-genericx86-64.rootfs-20261122153538.wic.zst`,
  sha256 `ecab1a1f22a8d46e4810c3ef9f532fc9cef5617e232b915cc0bf0f4004ccb62d`).

Verification (QEMU):
- qemux86-64: "Welcome to AirEnclave Vault 0.1.0!", os-release `ID=airenclave`, `/sys/class/net` = `lo` only
  (127.0.0.1), no `/sys/class/bluetooth` or `/sys/class/rfkill`, `timedatectl`: NTP service n/a, systemd running,
  no failed units, no nvme/ahci drivers, usb-storage + uas drivers present.
- genericx86-64 USB image: `scripts/airgap-policy-test.sh <build-dir>` boots it under OVMF **as a USB stick**
  with an emulated NVMe SSD, SATA/AHCI disk, e1000e NIC and USB network adapter, plus a second USB stick.
  Result: **6/6 PASS**: only `lo`; disks = `sda:usb sdb:usb` (NVMe/SATA not visible, their PCI devices have no
  driver); no BT; systemd running. (runqemu's default attaches the disk via virtio-scsi, which the policy
  now blocks, so the script starts qemu directly.)
- Still enabled, harmless: `systemd-network-generator.service` (it has nothing to act on without networkd). Mask it in CP6.

### CP1.6 — Boot to RAM, remove the USB (2026-11-22)

Build target is now **`airenclave-image`** (meta-airenclave), not core-image-minimal:
`MACHINE=genericx86-64 bitbake airenclave-image ovmf`.

Boot chain: UEFI → GRUB → `bzImage-initramfs` (kernel with **bundled** `airenclave-initramfs`)
→ `/init` (initramfs-framework) → `85-airenclave` → `90-rootfs` (finds root already mounted) → `99-finish` → systemd.

Files (meta-airenclave):
- `classes-recipe/image_types_airenclave.bbclass`: custom image type `airenclave-os` = 4096-byte header
  (`AIRENCLAVE-OS 1`, `size=`, `sha256=`) + `squashfs-zst`. Uses `${IMAGE_LINK_NAME}` (stable) and `stat -L`.
- `recipes-core/images/airenclave-image.bb`: packagegroup-core-boot + MACHINE_EXTRA_RRECOMMENDS; adds the type,
  `IMAGE_TYPEDEP:wic += airenclave-os`, `WKS_FILE = airenclave-usb.wks.in` (moved out of local.conf).
- `recipes-core/images/airenclave-initramfs.bb`: initramfs-framework-base + our module + 90-rootfs (fallback) + busybox.
- `recipes-core/initrdscripts/initramfs-module-airenclave-toram_1.0.bb` + `airenclave` script (installed as
  `/init.d/85-airenclave`). Enabled by kernel option `airenclave.toram`. It finds the GPT partition named `airenclave-os`
  via sysfs `PARTNAME=` (no udev), copies it in 16 MiB steps with percent progress into a tmpfs (size 90 percent of RAM),
  checks the sha256, mounts the squashfs (loop, ro) plus a tmpfs overlay on `$ROOTFS_DIR`, writes
  `/etc/issue.d/80-airenclave-ram.issue`. Messages go to **all** active consoles (`/sys/class/tty/console/active`).
  Without `airenclave.toram` it does nothing.
- `files/wic/airenclave-usb.wks.in`: ESP (bootimg_efi, bundled kernel) + raw partition `--part-name airenclave-os`
  (`--part-type` Linux data, so Windows does not offer to format it). No ext4 rootfs partition, no fstab entries.
  Cmdline `airenclave.toram`.
- kernel fragment `airenclave-ramboot.cfg`: SQUASHFS, SQUASHFS_ZSTD, OVERLAY_FS, BLK_DEV_LOOP, DEVTMPFS, TMPFS,
  BLK_DEV_INITRD (=y; the initramfs has no modules).
- distro: `INITRAMFS_IMAGE = "airenclave-initramfs"`, `INITRAMFS_IMAGE_BUNDLE = "1"`.

Lessons (bugs found while testing):
- wic `--label` on a rawcopy partition sets a *filesystem* label (dosfslabel, max 11 chars). Use `--part-name` for the GPT name.
- `IMAGE_NAME` contains the build time. Referencing it across image-type tasks breaks when one is not re-run, so use `IMAGE_LINK_NAME`.
- `stat` on the `IMAGE_LINK_NAME` symlink returned 65 (the link length). Use `stat -L`.
- The initramfs BusyBox has no `dd conv=` and no `truncate`. Append with `dd ... >> file`; oe-core already enables
  `sha256sum` (sha256sum.cfg), so no busybox bbappend was needed (a redundant one was removed).
- BitBake's shell parser rejects arithmetic expansion in recipe shell code. Use `expr`.
- `/dev/console` is only the *last* `console=`; write messages to every active console.
- Test hygiene: never run two test instances on the same work dir (shared FIFO).

Verification (QEMU/OVMF, `scripts/airgap-policy-test.sh`, image booted as a USB stick): **12/12 PASS**: distro, the
"you can remove the USB drive" message, root = overlay, USB not mounted, only `lo`, no BT, only USB disks visible
(NVMe/SATA blocked), systemd running; **after `device_del` of the boot stick**: only the data stick left, still
running, programs still work. OS image 42 MiB (squashfs-zst); kernel+initramfs 15 MiB.
USB image: `airenclave-image-genericx86-64.rootfs-20261122180255.wic.zst`, 57M, sha256 `d8581510da53b815faa10a8656058527956385bfc4e05e1ef23b1d84da17a212`.
Known, harmless: at power-off systemd cannot detach `/dev/loop0` (it backs the running root in RAM).

### CP3 — LLM runtime (in progress)
Files:
- `meta-rag/recipes-ai/llama-cpp/llama-cpp_git.bb`: llama.cpp b12634, shared libs, all 14 x86 CPU variants loaded at runtime.
- `meta-rag/classes-recipe/gguf-model.bbclass` + `meta-rag/recipes-ai/models/gguf-granite-*.bb` (4 models): fetch the
  GGUF, signature and model card from one pinned HF commit, sha256 checked by the fetcher and again in do_deploy.
  LIC_FILES_CHKSUM tracks the card's `license: apache-2.0` line. Package `${PN}` = model.info/model.sig/README.md in
  `/usr/share/airenclave/models/<pn>/` (licence manifest!). do_deploy = hard link to DL_DIR, `SSTATE_SKIP_CREATION`
  (a model takes disk space once until the .wic). `EXCLUDE_FROM_WORLD` (yocto-check-layer must not fetch GBs).
- Distro: `AIRENCLAVE_MODELS` ("<recipe>:<min RAM MiB>", preference order). local.conf (dev): S + M only.
- Image: installs llama-cpp + model packages, writes `/usr/share/airenclave/models/tiers`, adds one raw GPT partition
  per model via `${AIRENCLAVE_MODEL_PARTS}` in the wks (Python function in the image recipe). meta-airenclave now
  `LAYERDEPENDS = "core rag"`.
- initramfs `85-airenclave`: `airenclave_load_model`: `airenclave.model=auto|none|<recipe>`; auto = last tier whose
  min RAM <= MemTotal. Copies the partition into the RAM tmpfs (`/run/airenclave/models/<pn>/model.gguf`), checks
  size + sha256 from model.info (inside the verified OS image), `/run/airenclave/model` -> active model. A bad or
  missing model never stops the boot. Runs before the "remove the USB" message.
Lessons:
- **llama.cpp without `-c` uses the model's full 128K context: ~3 GB extra RAM for the 0.9 GB h-1b model, OOM-killed
  in 4 GB QEMU.** With `-c 4096` it runs. Context size per tier is a CP5 benchmark parameter (decides if a tier fits).
- Editing a class while BitBake runs gives many "basehash changed when reparsing" errors; not real nondeterminism
  (clean rerun: 0 errors).
- HF `resolve/<commit>/<file>` URLs redirect to a CDN with byte-range support: the GGUF header (`general.architecture`)
  can be checked from the first 8 KB without downloading the model.
- granite-4.2-8b: main's model.sig does not match the files (see the model decision above), pinned the signed build.
Verification (2026-11-28, QEMU, genericx86-64 image with S + M, 3.16 GB .wic.zst):
- `MEM=1024 scripts/airgap-policy-test.sh build`: 13/13 PASS (no model with too little RAM, boot continues).
- `MEM=4096 scripts/airgap-policy-test.sh build`: 14/14 PASS. Boot: OS 53 MiB + model h-1b 859 MiB copied and
  verified, then "remove the USB". After the unplug: `llama-completion -c 4096 --temp 0` -> "The capital of France is Paris."
- Licence manifest: gguf-granite-4.0-h-1b / -4.2-3b Apache-2.0, llama-cpp MIT & BSD-2-Clause & Unlicense & PD.
- Not yet: speed and RAM on real hardware, Vulkan/GPU, model M and L at boot, signature verification.

### CP2 — Layer foundation (2026-11-23)

Files: `LICENSE` (MIT; body copied verbatim from oe-core `meta/files/common-licenses/MIT`, copyright Vasu-Eng),
`SECURITY.md` (private reporting, supported branch, **known limits**: passwordless dev root, hash is not tamper
protection, no Secure Boot/dm-verity/LUKS yet, no certification claimed), `README.md` (repo overview),
`meta-rag/README.md`, `meta-airenclave/README.md` (purpose, contents, dependencies, branch, usage, limits,
maintainer, how to send patches, licence).
Maintainer contact (user's choice, "for now"): `Vasu-Eng <kesharwanivasudev@gmail.com>`. **This is public once published.**

`yocto-check-layer` (run in a clean build dir `yocto_project/build-check`, oe-core defaults, nodistro, qemux86-64):
`source source/oecore/oe-init-build-env build-check && yocto-check-layer ../airenclave/meta-rag ../airenclave/meta-airenclave`
- Run 1: meta-rag 8/9 (README email), meta-airenclave 9/11 (README email + **test_signatures**).
- **Signature bug:** the linux-yocto bbappend set `FILESEXTRAPATHS:prepend := "${THISDIR}:"` unconditionally.
  kernel-yocto checksums every kernel fragment in FILESEXTRAPATHS dirs, so `linux-yocto:do_kernel_metadata` (and 129
  dependent tasks) changed for every distro. Fix: `FILESEXTRAPATHS:prepend:airenclave := "${THISDIR}/files:"` and
  move the kmeta dir to `recipes-kernel/linux/files/airenclave-kmeta/` (the bbappend itself is no longer in the scanned dir).
- Final run: **meta-rag PASS (9/9), meta-airenclave PASS (11/11)**, incl. test_signatures, test_world,
  test_world_inherit_class, test_distro_defines_distros, test_distro_no_set_distros.
- After the move: rebuilt airenclave-image, kernel policy still in effect (config.queue has the 3 airenclave
  fragments), `scripts/airgap-policy-test.sh` 12/12 PASS.

## Tested on hardware

### CP3 LLM runtime on the ASUS Vivobook 16 X1607CA (user test, photos Pictures/5.jpeg, 6.jpeg, 2026-12-02)

Hardware: Intel Core Ultra 5 225H per ASUS spec (4 P + 8 E + 2 LP-E = 14 cores, no SMT; confirm via
`/proc/cpuinfo`), 32 GB DDR5. `nproc` = 14 matches.
- ✅ Boot: `gguf-granite-4.2-3b` (auto tier) copied into RAM and verified; `/run/airenclave/models/` holds it.
- ✅ USB stick removed, `llama-cli` chat works (correct answers), `llama-bench` see "Benchmarks".
- ✅ Loader behaved as designed on a damaged model: sha256 mismatch -> model skipped, OS booted without it.
- ⚠️ Console shows UTF-8 as mojibake (`â€™`): console/locale is not UTF-8. Fix in the image later.
- ⚠️ Granite 4.2 chat output contains empty `<think></think>` tags. Hide in the CP4 app (reasoning format option).
- ⏳ `free -m` under load not recorded yet.

Flashing lessons (SanDisk Ultra 128 GB, flashed on the build host = TUF F15):
- First flash: the 3b model partition was damaged (sha256 mismatch on the Vivobook and on the host read-back),
  most likely the stick dropped or was removed before the write finished.
- Second flash went into a **regular file `/dev/sda`** (3.2 GB in devtmpfs/RAM): the stick was disconnected at that
  moment, so bmaptool created a file. Check `ls -l /dev/sdX` shows `b` before flashing; remove the stray file
  with `sudo rm /dev/sda`, then replug.
- Third flash: `cannot synchronize '/dev/sda': Input/output error` at 22 %, the stick dropped off the bus.
- Fourth flash on another USB port: success; read-back `sudo head -c <size> /dev/sda4 | sha256sum` matches model.info.
- Always verify with a read-back: bmaptool checks the image it reads, not what reached the stick.

### CP1.6 boot to RAM on the ASUS TUF F15 (user test, 2026-11-23)

- ✅ The new USB image boots (SanDisk 128 GB stick); the user reports it "running fine".
- ✅ Copy into RAM (42 MiB OS) is effectively immediate ("immediately").
- ✅ **USB pulled out after boot: the OS keeps working and is stable** (user confirmed).

### CP1.5 AirEnclave Vault on the TUF F15 (user test, 2026-11-22)

- ✅ `dmesg | grep -iE "nvme|ahci|sata|ata[0-9]"`: **zero output**. The kernel never probes the internal NVMe SSDs.
- ✅ An SD card inserted appears in `/sys/class/block` (`mmcblk0` + partition), as intended (SD allowed). Not mounted.
- ✅ `ls /sys/class/net` = **`lo` only** (user confirmed).
- ✅ The user reports zero output for the dmesg checks (internal storage, and NIC/Wi-Fi/Bluetooth drivers).
- Not tested: `/sys/block/mmcblk0/device/type` (SD vs eMMC). The TUF has no eMMC; the SD-vs-eMMC filter is CP4 work.
  `/proc/partitions` and `/sys/class/bluetooth` were not reported separately; the dmesg results cover the same ground.

### CP1 USB boot on ASUS TUF F15 FX507ZE (user test, photos in yocto_project/Pictures/, 2026-11-21)

- Stick: SanDisk Ultra 128 GB, flashed with bmaptool; partitions/PARTUUIDs verified to match the image.
- ✅ UEFI boot from USB, root console login on the laptop screen.
- ✅ i915: Alder Lake-P (46a6) detected; DMC adlp_dmc v2.20, GuC adlp_guc_70 70.49.4, HuC tgl_huc 7.9.3 loaded and authenticated.
- ✅ HDA: Intel PCH (card1) and NVIDIA HDMI (card0) controllers probed.
- ⚠️ i915: `[ENCODER:261:DDI A/PHY A] failed to retrieve link info, disabling eDP` and `Cannot find any crtc or sizes`.
  The console still shows (EFI framebuffer). Investigate in CP4 (MUX/Optimus panel wiring?).
- ⚠️ `regulatory.db` missing (Wi-Fi only, harmless).
- ❌ **Rootfs I/O errors after some time**: `EXT4-fs warning (device sda2): dx_probe:791 ... error -5 reading
  directory block`, and `ls: Input/output error`. The block device returned EIO, so the USB stick most likely
  dropped off the bus or reset.
  **Resolved (2026-11-22):** after moving the stick to a different USB port on the TUF, it runs without
  errors (user confirmed). The original port or its contact was the cause, not the image.
- ⏳ SSH over Ethernet not tested yet.

### CP1 USB boot on a second laptop: ASUS, Intel Meteor Lake (photo Pictures/4.jpeg, 2026-11-22)

- ✅ Same stick boots via UEFI and root login works. User reports **no I/O errors / stick does not drop**
  on this machine. So the EIO on the TUF F15 looks host/port specific, not an image defect.
- ✅ i915: Meteor Lake (7dd1) detected; mtl DMC v2.23, GuC 70.53.0, HuC 8.5.4, GSC 102.1.15 loaded;
  `i915drmfb` is the primary framebuffer (KMS display works).
- ✅ HDA analog codec: Realtek ALC256 autoconfigured by `snd_hda_codec_alc269` (speaker, headphone,
  headset mic). Good sign for CP2.
- ⚠️ `GSC proxy ... missing mei component`: the kernel lacks the Intel MEI GSC proxy. This affects only HuC/media on MTL. Optional fragment later.
- ⚠️ Many `ACPI BIOS Error ... AE_ALREADY_EXISTS / AE_NOT_FOUND`: these are vendor firmware table bugs and harmless.
- ⚠️ `[CRTC:88:pipe A] DSB 0 poll error`: minor i915 message, display works.

## Open issues

1. Confirm the pinned oe-core / meta-yocto / bitbake commits are on the `wrynose` branches (fetch and `git branch --contains`).
2. ~~Disk space~~: the user deleted the backup `tmp/` (43 GB). /home had 97 GB free; 63 GB free after the QEMU build (build/tmp 21 GB, downloads 8 GB, sstate 5 GB).
3. ~~DL_DIR/SSTATE_DIR~~: new dirs in `yocto_project/` (user's choice).
4. ~~Parent repo `build/conf` changes~~: the user decided to drop the RPi5 config and the build/conf is now the x86 one (the template in meta-rag is the source of truth).
5. The parent repo sees `meta-rag/` as an untracked nested repo. Decide between `.gitignore` and a submodule.
7. CP2: add a kernel config fragment (`.bbappend` on linux-yocto in meta-rag) for SND_USB_AUDIO, and
   check the laptop's HDA codec. CP4: GPU drivers (i915 is present; Vulkan via Mesa; NVIDIA decision).
8. The kernel has NVMe built in, so internal disks are visible as block devices (nothing mounts them:
   no automounter, fstab uses USB UUIDs only). Revisit in CP7 hardening.
9. Dev image: root has no password and SSH is enabled. Use it on a trusted network only.
6. NVIDIA GPU strategy: decide in CP4.
10. USB dropouts only on the TUF F15 (CP1 EIO, CP3 flash I/O error at 22 %); the Vivobook and the Meteor Lake
    laptop read the stick fine. If it recurs on a good port, replace the stick (`f3probe`).
11. CP3 follow-up on the Vivobook: `llama-bench -t 4,6,8`, confirm `-t <best> -tb 14`, `free -m` under load,
    confirm the CPU model.

## Benchmarks

### CP3: granite-4.2-3b Q4_K_M (2.09 GiB, 3.66 B), ASUS Vivobook 16, Core Ultra 5 225H, CPU only, from RAM (2026-12-02)

llama.cpp b12634, backend `libggml-cpu-alderlake.so` (picked at runtime; the AVX-VNNI variant).

| threads | pp512 (tok/s) | tg128 (tok/s) |
|---|---|---|
| 6 (4 P + 2 E) | 55.05 ± 1.10 | **16.71 ± 0.08** |
| 14 (all) | **91.45 ± 0.87** | 6.42 ± 0.35 |

- Generation is memory-bandwidth bound (~2.1 GB per token x 16.7 ≈ 35 GB/s); E-cores slow it down 2.6x.
  Prompt processing is compute bound and gains from all cores. Use `-t <best> -tb 14` (to be confirmed);
  thread choice per CPU is a CP5 probe input.
- Interactive chat with default threads: 10.27 tok/s generation (prompt eval figure in chat mode not usable).
- RAG estimate: a 2000-token prompt ≈ 22 s before the first token at 91 tok/s. Chunk count, tier and Vulkan
  matter in CP4/CP5.
