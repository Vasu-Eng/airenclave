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

# --- LLM runtime and models (CP3) -----------------------------------------------
# AIRENCLAVE_MODELS (distro policy): "<model recipe>:<min RAM MiB> ...", in preference order.
AIRENCLAVE_MODEL_PNS = "${@' '.join(e.split(':')[0] for e in d.getVar('AIRENCLAVE_MODELS').split())}"

# llama.cpp, plus each model's small metadata package (model.info, signature, model card):
# this also puts the model licences into the image licence manifest.
IMAGE_INSTALL:append = " llama-cpp ${AIRENCLAVE_MODEL_PNS}"

# One raw GPT partition per model, named after the recipe (used in airenclave-usb.wks.in).
# The data comes from the model recipe's do_deploy (a hard link to the verified download).
def airenclave_model_parts(d):
    deploy = d.getVar('DEPLOY_DIR_IMAGE')
    lines = []
    for pn in d.getVar('AIRENCLAVE_MODEL_PNS').split():
        lines.append('part --source rawcopy --sourceparams="file=%s/airenclave-models/%s/model.gguf" '
                     '--ondisk sda --part-name %s --part-type 0FC63DAF-8483-4772-8E79-3D69D8477DE4 '
                     '--align 1024 --use-uuid' % (deploy, pn, pn))
    return '\n'.join(lines)
AIRENCLAVE_MODEL_PARTS = "${@airenclave_model_parts(d)}"
do_image_wic[depends] += "${@' '.join('%s:do_deploy' % pn for pn in d.getVar('AIRENCLAVE_MODEL_PNS').split())}"

# Model list for the initramfs: <recipe> <min RAM MiB> per line, in preference order.
# It is inside the OS image, so it is covered by the OS sha256 check like model.info.
airenclave_write_model_tiers () {
	f=${IMAGE_ROOTFS}${datadir}/airenclave/models/tiers
	install -d $(dirname $f)
	: > $f
	for e in ${AIRENCLAVE_MODELS}; do
		echo "$(echo $e | cut -d: -f1) $(echo $e | cut -d: -f2)" >> $f
	done
}
ROOTFS_POSTPROCESS_COMMAND += "airenclave_write_model_tiers"
