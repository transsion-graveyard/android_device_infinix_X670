#!/usr/bin/env -S PYTHONPATH=../../../tools/extract-utils python3
#
# SPDX-FileCopyrightText: 2024 The LineageOS Project
# SPDX-License-Identifier: Apache-2.0
#

from extract_utils.fixups_blob import (
    blob_fixup,
    blob_fixups_user_type,
)
from extract_utils.fixups_lib import (
    lib_fixups,
    lib_fixups_user_type,
)
from extract_utils.main import (
    ExtractUtils,
    ExtractUtilsModule,
)

namespace_imports = [
    "hardware/mediatek",
    "hardware/mediatek/libaedv",
    "hardware/mediatek/libmtkperf_client",
    "device/infinix/X670",
    "vendor/TranssionParts",
]

patchelf_version = "0_17_2"

lib_fixups: lib_fixups_user_type = {
    **lib_fixups,
}

blob_fixups: blob_fixups_user_type = {
    (
        "vendor/bin/hw/android.hardware.neuralnetworks@1.3-service-mtk-neuron",
        "vendor/lib64/libnvram.so",
        "vendor/lib64/libsysenv.so",
    ): blob_fixup()
        .add_needed("libbase_shim.so"),
    "vendor/lib64/hw/hwcomposer.mt6781.so": blob_fixup()
        .add_needed("libprocessgroup_shim.so"),
    "vendor/lib64/hw/audio.primary.mt6781.so": blob_fixup()
        .replace_needed("libalsautils.so", "libalsautils-v31.so")
        .replace_needed("libtinyxml2.so", "libtinyxml2-v34.so")
        .add_needed("libtinyalsa_mtk_shim.so"),
    "vendor/lib64/hw/fpsensor_fingerprint.default.so": blob_fixup()
        .add_needed("libfp_log_shim.so"),
    (
        "vendor/bin/hw/android.hardware.gnss-service.mediatek",
        "vendor/lib64/hw/android.hardware.gnss-impl-mediatek.so",
    ): blob_fixup()
        .replace_needed("android.hardware.gnss-V1-ndk_platform.so", "android.hardware.gnss-V1-ndk.so"),
    "vendor/bin/mnld": blob_fixup()
        .replace_needed("libsensorndkbridge.so", "android.hardware.sensors@1.0-convert-shared.so"),
    "vendor/lib64/libmnl.so": blob_fixup()
        .add_needed("libcutils.so"),
    "vendor/bin/hw/mtkfusionrild": blob_fixup()
        .add_needed("libutils-v32.so"),
    "vendor/lib64/libcam.utils.sensorprovider.so": blob_fixup()
        .replace_needed("libsensorndkbridge.so", "android.hardware.sensors@1.0-convert-shared.so"),
    (
        "vendor/bin/hw/camerahalserver",
        "vendor/lib64/hw/android.hardware.camera.provider@2.6-impl-mediatek.so",
        "vendor/lib64/libmtkcam_stdutils.so",
        "vendor/lib64/libmtkcam_device3_utils.so",
        "vendor/lib64/libmtkcam_device3_app.so",
        "vendor/bin/hw/vendor.mediatek.hardware.pq@2.2-service",
    ): blob_fixup()
        .replace_needed("libutils.so", "libutils-v32.so"),
    "vendor/lib64/hw/vendor.mediatek.hardware.pq@2.15-impl.so": blob_fixup()
        .replace_needed("libtinyxml2.so", "libtinyxml2-v34.so")
        .replace_needed("libutils.so", "libutils-v32.so"),
    "vendor/lib64/libaalservice.so": blob_fixup()
        .replace_needed("libutils.so", "libutils-v32.so")
        .replace_needed("libsensorndkbridge.so", "android.hardware.sensors@1.0-convert-shared.so"),
    (
        "vendor/lib64/lib3a.ae.stat.so",
        "vendor/lib64/lib3a.flash.so",
        "vendor/lib64/lib3a.sensors.color.so",
        "vendor/lib64/lib3a.sensors.flicker.so",
        "vendor/lib64/libaaa_ltm.so",
    ): blob_fixup()
        .add_needed("liblog.so"),
    "vendor/lib64/libsegmention.so": blob_fixup()
        .add_needed("libtflite_native_gainference.so"),
    "vendor/lib64/libtranssion_bodybeauty.so": blob_fixup()
        .clear_symbol_version("AHardwareBuffer_allocate")
        .clear_symbol_version("AHardwareBuffer_describe")
        .clear_symbol_version("AHardwareBuffer_lockPlanes")
        .clear_symbol_version("AHardwareBuffer_release")
        .clear_symbol_version("AHardwareBuffer_unlock"),
    (
        "vendor/lib64/libcodec2_mtk_c2store.so",
        "vendor/lib64/libcodec2_mtk_vdec.so",
        "vendor/lib64/libcodec2_mtk_venc.so",
        "vendor/lib64/libcodec2_vpp_qt_plugin.so",
        "vendor/lib64/libcodec2_vpp_rs_plugin.so",
    ): blob_fixup()
        .replace_needed("libstagefright_foundation.so", "libstagefright_foundation-v33.so"),
}  # fmt: skip

module = ExtractUtilsModule(
    "X670",
    "infinix",
    blob_fixups=blob_fixups,
    lib_fixups=lib_fixups,
    namespace_imports=namespace_imports,
    add_firmware_proprietary_file=True,
)

if __name__ == "__main__":
    utils = ExtractUtils.device(module)
    utils.run()
