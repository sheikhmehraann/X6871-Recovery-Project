#
# Copyright (C) 2022 The LineageOS Project
#
# SPDX-License-Identifier: Apache-2.0
#

$(call inherit-product, $(SRC_TARGET_DIR)/product/core_64_bit_only.mk)
$(call inherit-product, $(SRC_TARGET_DIR)/product/base.mk)

ifneq ($(wildcard $(SRC_TARGET_DIR)/product/gsi_keys.mk),)
$(call inherit-product, $(SRC_TARGET_DIR)/product/gsi_keys.mk)
endif

$(call inherit-product, $(SRC_TARGET_DIR)/product/emulated_storage.mk)

# Virtual A/B
$(call inherit-product, $(SRC_TARGET_DIR)/product/virtual_ab_ota/launch_with_vendor_ramdisk.mk)
$(call inherit-product, $(SRC_TARGET_DIR)/product/virtual_ab_ota/compression.mk)

ENABLE_VIRTUAL_AB := true
AB_OTA_UPDATER := true

AB_OTA_PARTITIONS += \
    boot \
    dtbo \
    init_boot \
    lk \
    odm \
    odm_dlkm \
    product \
    system \
    system_dlkm \
    system_ext \
    vbmeta \
    vbmeta_system \
    vbmeta_vendor \
    vendor \
    vendor_boot \
    vendor_dlkm

AB_OTA_POSTINSTALL_CONFIG += \
    RUN_POSTINSTALL_system=true \
    POSTINSTALL_PATH_system=system/bin/mtk_plpath_utils \
    FILESYSTEM_TYPE_system=ext4 \
    POSTINSTALL_OPTIONAL_system=true

AB_OTA_POSTINSTALL_CONFIG += \
    RUN_POSTINSTALL_vendor=true \
    POSTINSTALL_PATH_vendor=bin/checkpoint_gc \
    FILESYSTEM_TYPE_vendor=ext4 \
    POSTINSTALL_OPTIONAL_vendor=true

PRODUCT_PACKAGES += \
    otapreopt_script \
    cppreopts.sh

PRODUCT_PROPERTY_OVERRIDES += ro.twrp.vendor_boot=true

# Dynamic partitions (use existing device super metadata)
PRODUCT_USE_DYNAMIC_PARTITIONS := true
PRODUCT_BUILD_SUPER_PARTITION := false
PRODUCT_BUILD_SUPER_EMPTY_IMAGE := false

# API levels and characteristics (verified from stock and live ROM)
# Clamp shipping API level to 32 under Android 12.1 manifests (BOARD_SYSTEMSDK_VERSIONS=32);
# init_Infinix-X6871 restores ro.product.first_api_level=34 at runtime.
ifneq ($(wildcard vendor/shrp/shrp_final.sh),)
PRODUCT_SHIPPING_API_LEVEL := 32
else
PRODUCT_SHIPPING_API_LEVEL := 34
endif
PRODUCT_TARGET_VNDK_VERSION := 31
PRODUCT_CHARACTERISTICS := phone

PRODUCT_PACKAGES_DEBUG += \
    bootctl \
    update_engine_client

# Fastbootd
PRODUCT_PACKAGES += \
    android.hardware.fastboot@1.0-impl-mock \
    fastbootd

# Health HAL (AIDL recovery variant)
PRODUCT_PACKAGES += \
    android.hardware.health-service.example_recovery

# Keystore / KeyMint / Keymaster
PRODUCT_PACKAGES += \
    android.hardware.keymaster@4.1 \
    android.system.keystore2 \
    android.hardware.security.keymint \
    android.hardware.security.secureclock \
    android.hardware.security.sharedsecret

# MTK preloader path utils
PRODUCT_PACKAGES += \
    mtk_plpath_utils \
    mtk_plpath_utils.recovery

# Update engine
PRODUCT_PACKAGES += \
    update_engine \
    update_engine_sideload \
    update_verifier

TW_RECOVERY_ADDITIONAL_RELINK_LIBRARY_FILES += \
    $(TARGET_OUT_SHARED_LIBRARIES)/android.hardware.keymaster@4.1

TARGET_RECOVERY_DEVICE_MODULES += \
    android.hardware.keymaster@4.1

# Android 12.1 (SHRP) and Android 14 (PBRP) compatibility shim for stock Android 16 Trustonic HALs
ifneq ($(wildcard vendor/pb/config/common.mk)$(wildcard vendor/shrp/shrp_final.sh),)
PRODUCT_PACKAGES += \
    libx6871_trustonic_shim

TARGET_RECOVERY_DEVICE_MODULES += \
    libx6871_trustonic_shim

PRODUCT_COPY_FILES += \
    device/infinix/Infinix-X6871/shim/init.trustonic_shim.rc:$(TARGET_COPY_OUT_RECOVERY)/root/system/etc/init/init.trustonic_shim.rc
endif

# AERA Recovery MT6895 (CONNAC2 soc7_0) Wi-Fi stack
ifneq ($(wildcard bootable/recovery/aera_config.mk),)
X6871_WIFI_DIR := device/infinix/Infinix-X6871/prebuilt/wifi
PRODUCT_COPY_FILES += \
    $(X6871_WIFI_DIR)/bin/conninfra_loader:$(TARGET_COPY_OUT_RECOVERY)/root/vendor/bin/conninfra_loader \
    $(X6871_WIFI_DIR)/bin/aera_wlan_mtk.sh:$(TARGET_COPY_OUT_RECOVERY)/root/system/bin/aera_wlan_mtk.sh \
    $(X6871_WIFI_DIR)/etc/wpa_supplicant.conf:$(TARGET_COPY_OUT_RECOVERY)/root/vendor/etc/wifi/wpa_supplicant.conf \
    $(X6871_WIFI_DIR)/init/init.recovery.wifi.rc:$(TARGET_COPY_OUT_RECOVERY)/root/system/etc/init/init.recovery.wifi.rc \
    $(X6871_WIFI_DIR)/firmware/connfem.cfg:$(TARGET_COPY_OUT_RECOVERY)/root/vendor/firmware/connfem.cfg \
    $(X6871_WIFI_DIR)/firmware/conninfra.cfg:$(TARGET_COPY_OUT_RECOVERY)/root/vendor/firmware/conninfra.cfg \
    $(X6871_WIFI_DIR)/firmware/wifi.cfg:$(TARGET_COPY_OUT_RECOVERY)/root/vendor/firmware/wifi.cfg \
    $(X6871_WIFI_DIR)/firmware/WIFI_RAM_CODE_soc7_0_1b_1.bin:$(TARGET_COPY_OUT_RECOVERY)/root/vendor/firmware/WIFI_RAM_CODE_soc7_0_1b_1.bin \
    $(X6871_WIFI_DIR)/firmware/WIFI_RAM_CODE_soc7_0_1c_1.bin:$(TARGET_COPY_OUT_RECOVERY)/root/vendor/firmware/WIFI_RAM_CODE_soc7_0_1c_1.bin \
    $(X6871_WIFI_DIR)/firmware/soc7_0_ram_mcu_1_1_hdr.bin:$(TARGET_COPY_OUT_RECOVERY)/root/vendor/firmware/soc7_0_ram_mcu_1_1_hdr.bin \
    $(X6871_WIFI_DIR)/firmware/soc7_0_ram_mcu_1a_1_hdr.bin:$(TARGET_COPY_OUT_RECOVERY)/root/vendor/firmware/soc7_0_ram_mcu_1a_1_hdr.bin \
    $(X6871_WIFI_DIR)/firmware/soc7_0_ram_mcu_1b_1_hdr.bin:$(TARGET_COPY_OUT_RECOVERY)/root/vendor/firmware/soc7_0_ram_mcu_1b_1_hdr.bin \
    $(X6871_WIFI_DIR)/firmware/soc7_0_ram_wmmcu_1b_1_hdr.bin:$(TARGET_COPY_OUT_RECOVERY)/root/vendor/firmware/soc7_0_ram_wmmcu_1b_1_hdr.bin \
    $(X6871_WIFI_DIR)/firmware/soc7_0_ram_wmmcu_1c_1_hdr.bin:$(TARGET_COPY_OUT_RECOVERY)/root/vendor/firmware/soc7_0_ram_wmmcu_1c_1_hdr.bin \
    $(X6871_WIFI_DIR)/modules/mtk_low_battery_throttling.ko:$(TARGET_COPY_OUT_RECOVERY)/root/vendor/lib/modules/wifi/mtk_low_battery_throttling.ko \
    $(X6871_WIFI_DIR)/modules/connadp.ko:$(TARGET_COPY_OUT_RECOVERY)/root/vendor/lib/modules/wifi/connadp.ko \
    $(X6871_WIFI_DIR)/modules/ccci_util_lib.ko:$(TARGET_COPY_OUT_RECOVERY)/root/vendor/lib/modules/wifi/ccci_util_lib.ko \
    $(X6871_WIFI_DIR)/modules/rps_perf.ko:$(TARGET_COPY_OUT_RECOVERY)/root/vendor/lib/modules/wifi/rps_perf.ko \
    $(X6871_WIFI_DIR)/modules/ccmni.ko:$(TARGET_COPY_OUT_RECOVERY)/root/vendor/lib/modules/wifi/ccmni.ko \
    $(X6871_WIFI_DIR)/modules/ccci_auxadc.ko:$(TARGET_COPY_OUT_RECOVERY)/root/vendor/lib/modules/wifi/ccci_auxadc.ko \
    $(X6871_WIFI_DIR)/modules/mtk_dynamic_loading_throttling.ko:$(TARGET_COPY_OUT_RECOVERY)/root/vendor/lib/modules/wifi/mtk_dynamic_loading_throttling.ko \
    $(X6871_WIFI_DIR)/modules/mtk_mdpm.ko:$(TARGET_COPY_OUT_RECOVERY)/root/vendor/lib/modules/wifi/mtk_mdpm.ko \
    $(X6871_WIFI_DIR)/modules/mtk_pbm.ko:$(TARGET_COPY_OUT_RECOVERY)/root/vendor/lib/modules/wifi/mtk_pbm.ko \
    $(X6871_WIFI_DIR)/modules/ccci_md_all.ko:$(TARGET_COPY_OUT_RECOVERY)/root/vendor/lib/modules/wifi/ccci_md_all.ko \
    $(X6871_WIFI_DIR)/modules/conninfra.ko:$(TARGET_COPY_OUT_RECOVERY)/root/vendor/lib/modules/wifi/conninfra.ko \
    $(X6871_WIFI_DIR)/modules/wmt_chrdev_wifi_connac2.ko:$(TARGET_COPY_OUT_RECOVERY)/root/vendor/lib/modules/wifi/wmt_chrdev_wifi_connac2.ko \
    $(X6871_WIFI_DIR)/modules/rfkill.ko:$(TARGET_COPY_OUT_RECOVERY)/root/vendor/lib/modules/wifi/rfkill.ko \
    $(X6871_WIFI_DIR)/modules/cfg80211.ko:$(TARGET_COPY_OUT_RECOVERY)/root/vendor/lib/modules/wifi/cfg80211.ko \
    $(X6871_WIFI_DIR)/modules/mddp.ko:$(TARGET_COPY_OUT_RECOVERY)/root/vendor/lib/modules/wifi/mddp.ko \
    $(X6871_WIFI_DIR)/modules/connfem.ko:$(TARGET_COPY_OUT_RECOVERY)/root/vendor/lib/modules/wifi/connfem.ko \
    $(X6871_WIFI_DIR)/modules/wlan_drv_gen4m_6895.ko:$(TARGET_COPY_OUT_RECOVERY)/root/vendor/lib/modules/wifi/wlan_drv_gen4m_6895.ko
endif
