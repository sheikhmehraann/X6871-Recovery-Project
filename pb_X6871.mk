#
# Copyright (C) 2022 The LineageOS Project
#
# SPDX-License-Identifier: Apache-2.0
#

$(call inherit-product, device/infinix/Infinix-X6871/device.mk)

ifneq ($(wildcard vendor/pb/config/common.mk),)
$(call inherit-product, vendor/pb/config/common.mk)
endif

BOARD_VENDOR := infinix
TARGET_VENDOR := infinix
PB_CODE := Infinix-X6871

PRODUCT_NAME := pb_X6871
PRODUCT_DEVICE := Infinix-X6871
PRODUCT_BRAND := Infinix
PRODUCT_MODEL := Infinix X6871
PRODUCT_MANUFACTURER := INFINIX
PRODUCT_GMS_CLIENTID_BASE := android-transsion
