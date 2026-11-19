# meta-rag — Progress

Offline Voice + RAG Assistant: Yocto image for x86-64, booting from USB.

## Current checkpoint

**CP1 — Minimal bootable x86-64 image: in progress**
- qemux86-64: built and tested in QEMU ✅ (2026-11-20)
- genericx86-64 USB image: not built yet
- `cp-1` tag: only after the USB boot is confirmed on the laptop

## Workspace

- The workspace root is `~/Projects/yocto_project` (shared with the earlier RPi5 learning project).
  meta-rag lives at `yocto_project/meta-rag/` and has its own git repo (branch `wrynose`).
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
  `linux-firmware` is replaced by i915, amdgpu, iwlwifi, ibt and rtl-nic.
- Checked: `udev-extraconf` (automounter) is not in the image dependency list.

### CP1 QEMU test (2026-11-20, `runqemu qemux86-64 kvm nographic slirp snapshot`)

- `.zst` rootfs images need the `snapshot` option for runqemu.
- Kernel 6.18.24-yocto-standard. Reached `multi-user.target`, `systemctl is-system-running` = running, no failed units.
- Serial console login as root ✅
- SSH: `ssh -p 2222 root@localhost` ✅, `sshd.socket` active.
- Rootfs 126 MB (98 MB used). The guest has about 217 MB RAM by default.

## Tested on hardware

Nothing yet (QEMU only).

## Open issues

1. Confirm the pinned oe-core / meta-yocto / bitbake commits are on the `wrynose` branches (fetch and `git branch --contains`).
2. ~~Disk space~~: the user deleted the backup `tmp/` (43 GB). /home had 97 GB free; 63 GB free after the QEMU build (build/tmp 21 GB, downloads 8 GB, sstate 5 GB).
3. ~~DL_DIR/SSTATE_DIR~~: new dirs in `yocto_project/` (user's choice).
4. ~~Parent repo `build/conf` changes~~: the user decided to drop the RPi5 config and the build/conf is now the x86 one (the template in meta-rag is the source of truth).
5. The parent repo sees `meta-rag/` as an untracked nested repo. Decide between `.gitignore` and a submodule.
6. NVIDIA GPU strategy: decide in CP4.

## Benchmarks

None yet (CP4, CP7).
