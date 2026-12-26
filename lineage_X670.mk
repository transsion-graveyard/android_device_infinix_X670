#
# Copyright (C) 2025 The LineageOS Project
#
# SPDX-License-Identifier: Apache-2.0
#

$(call inherit-product, $(SRC_TARGET_DIR)/product/core_64_bit_only.mk)
$(call inherit-product, $(SRC_TARGET_DIR)/product/full_base_telephony.mk)
$(call inherit-product, device/infinix/X670/device.mk)

# Debug (WITH_ADB_INSECURE must be set before common_full_phone.mk)
WITH_ADB_INSECURE := true
PRODUCT_SYSTEM_PROPERTIES += \
    persist.sys.ax_debug_enabled=1

$(call inherit-product, vendor/lineage/config/common_full_phone.mk)

PRODUCT_NAME := lineage_X670
PRODUCT_DEVICE := X670
PRODUCT_MANUFACTURER := Infinix
PRODUCT_BRAND := Infinix
PRODUCT_MODEL := Infinix X670
PRODUCT_SYSTEM_NAME := X670

PRODUCT_GMS_CLIENTID_BASE := android-transsion

PRODUCT_BUILD_PROP_OVERRIDES += \
    BuildDesc="sys_tssi_64_infinix-user 13 TP1A.220624.014 548390 release-key" \
    BuildFingerprint=Infinix/X670-GL/Infinix-X670:13/TP1A.220624.014/240224V556:user/release-keys \
    DeviceProduct=$(PRODUCT_SYSTEM_NAME)

# AxionOS
AXION_CAMERA_REAR_INFO := 50,2
AXION_CAMERA_FRONT_INFO := 16
AXION_MAINTAINER := R
AXION_PROCESSOR := MediaTek_Helio_G96

# crDroid / Lineage exclusions
TARGET_EXCLUDES_AUDIOFX := true
TARGET_DISABLE_MATLOG := true
