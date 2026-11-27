#
# Copyright (C) 2022 The LineageOS Project
#
# SPDX-License-Identifier: Apache-2.0
#

PRODUCT_MAKEFILES := \
    $(LOCAL_DIR)/twrp_X6871.mk

COMMON_LUNCH_CHOICES := \
    twrp_X6871-userdebug \
    twrp_X6871-eng

ifneq ($(wildcard vendor/pb/config/common.mk),)
PRODUCT_MAKEFILES += \
    $(LOCAL_DIR)/pb_X6871.mk

COMMON_LUNCH_CHOICES += \
    pb_X6871-userdebug \
    pb_X6871-eng
endif

ifneq ($(wildcard vendor/omni/config/common.mk)$(wildcard vendor/shrp/shrp_final.sh),)
PRODUCT_MAKEFILES += \
    $(LOCAL_DIR)/omni_X6871.mk

COMMON_LUNCH_CHOICES += \
    omni_X6871-userdebug \
    omni_X6871-eng
endif
