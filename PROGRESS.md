# meta-rag — Progress

Offline Voice + RAG Assistant: Yocto image for x86-64, booting from USB.

## Current checkpoint

**CP0 — Inspect workspace and host: done (waiting for approval to start CP1)**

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

- [x] CP0: workspace, layers and host inspected; meta-rag repo initialised.

## Tested on hardware

Nothing yet.

## Open issues

1. Confirm the pinned oe-core / meta-yocto / bitbake commits are on the `wrynose` branches (fetch and `git branch --contains`).
2. Disk space is below 100 GB. Decide whether to reuse or clean the backup at `~/Projects/backup/yocto_build_backup` (its `tmp/` is 43 GB).
3. Choose the shared `DL_DIR` / `SSTATE_DIR` location (in CP1). Reusing the backed-up `downloads/` saves fetching.
4. The parent repo `yocto_project` has uncommitted `build/conf` changes (RPi5 layers removed). These are the user's and must be resolved before CP1 edits `build/conf`.
5. The parent repo sees `meta-rag/` as an untracked nested repo. Decide between `.gitignore` and a submodule.
6. NVIDIA GPU strategy: decide in CP4.

## Benchmarks

None yet (CP4, CP7).
