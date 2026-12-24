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
    "hardware/mediatek/libmtkperf_client",
    "device/infinix/X670",
]

patchelf_version = "0_17_2"

lib_fixups: lib_fixups_user_type = {
    **lib_fixups,
}

blob_fixups: blob_fixups_user_type = {
    (
        "vendor/bin/hw/android.hardware.usb@1.2-service-mediatekv2",
        "vendor/lib/libnvram.so",
        "vendor/lib64/libnvram.so",
        "vendor/lib64/libsysenv.so",
    ): blob_fixup()
        .add_needed("libbase_shim.so"),
    "vendor/lib64/hw/audio.primary.mt6781.so": blob_fixup()
        .replace_needed("libutils.so", "libutils-v32.so")
        .replace_needed("libalsautils.so", "libalsautils-v32.so"),
    "vendor/lib64/hw/hwcomposer.mt6781.so": blob_fixup()
        .add_needed("libprocessgroup_shim.so"),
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
