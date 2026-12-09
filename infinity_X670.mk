#
# Copyright (C) 2025 The LineageOS Project
#
# SPDX-License-Identifier: Apache-2.0
#

# Inherit from those products. Most specific fist.
$(call inherit-product, $(SRC_TARGET_DIR)/product/core_64_bit_only.mk)
$(call inherit-product, $(SRC_TARGET_DIR)/product/full_base_telephony.mk)

# Inherit from device makefile
$(call inherit-product, device/infinix/X670/device.mk)

# Inherit some common infinityOS Stuff
$(call inherit-product, vendor/infinity/config/common_full_phone.mk)

PRODUCT_NAME := infinity_X670
PRODUCT_DEVICE := X670
PRODUCT_MANUFACTURER := Infinix
PRODUCT_BRAND := Infinix
PRODUCT_MODEL := Infinix X670

PRODUCT_GMS_CLIENTID_BASE := android-transsion

PRODUCT_BUILD_PROP_OVERRIDES += \
    BuildDesc="sys_tssi_64_infinix-user 13 TP1A.220624.014 548390 release-key" \
    BuildFingerprint=Infinix/X670-GL/Infinix-X670:13/TP1A.220624.014/240224V556:user/release-keys \
    SystemName=$(PRODUCT_SYSTEM_NAME) \
    DeviceProduct=$(PRODUCT_SYSTEM_NAME)

WITH_GMS := true
WITH_GAPPS := true

# Time
LINEAGE_VERSION_APPEND_TIME_OF_DAY := true

PERF_ANIM_OVERRIDE := true

# Maintainer Name
INFINITY_MAINTAINER := "R"

SURFACE_FLINGER_BOOST := true
TARGET_BOOT_ANIMATION_RES := 1080

TARGET_ENABLE_BLUR := false
