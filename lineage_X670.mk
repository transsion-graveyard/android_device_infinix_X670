#
# Copyright (C) 2025 The LineageOS Project
#
# SPDX-License-Identifier: Apache-2.0
#

PRODUCT_DEVICE := X670
PRODUCT_NAME := lineage_$(PRODUCT_DEVICE)
PRODUCT_MANUFACTURER := Infinix
PRODUCT_BRAND := Infinix
PRODUCT_MODEL := $(PRODUCT_BRAND) $(PRODUCT_DEVICE)

PRODUCT_SYSTEM_NAME := $(PRODUCT_DEVICE)

BOARD_VENDOR := Infinix
DEVICE_VENDOR := infinix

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
TARGET_PREBUILT_BCR := false

# Include GMS
WITH_GMS := true

# 64-bit-only app & zygote baseline
$(call inherit-product, $(SRC_TARGET_DIR)/product/core_64_bit_only.mk)

# Base telephony product configuration
$(call inherit-product, $(SRC_TARGET_DIR)/product/full_base_telephony.mk)

# Device-specific configuration
$(call inherit-product, device/$(DEVICE_VENDOR)/$(PRODUCT_DEVICE)/device.mk)

# Common LineageOS configuration
$(call inherit-product, vendor/lineage/config/common_full_phone.mk)
