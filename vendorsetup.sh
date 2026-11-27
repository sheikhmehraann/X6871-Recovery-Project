#!/bin/bash
#
# SPDX-License-Identifier: GPL-3.0-or-later
#

apply_X6871_patch() {
	local tree="$1"
	local patch="$2"
	if git -C "$tree" apply --reverse --check "$patch" >/dev/null 2>&1; then
		echo "Already applied: $(basename "$patch")"
	elif git -C "$tree" apply --check "$patch"; then
		git -C "$tree" apply "$patch" || return 1
		echo "Applied: $(basename "$patch")"
	else
		echo "ERROR: Cannot apply $patch to $tree; resolve the conflict first." >&2
		return 1
	fi
}

setup_X6871() {
	local root
	local dev
	root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../../.." && pwd) || return 1
	dev="$root/device/infinix/Infinix-X6871"

	if [ ! -d "$root/external/gflags" ]; then
		git clone https://android.googlesource.com/platform/external/gflags/ -b android-12.1.0_r4 "$root/external/gflags" || return 1
	fi

	# Build system: zstd ramdisk support
	apply_X6871_patch "$root/build/make" "$dev/patches/0001-Add-zstd-ramdisk-compression.patch" || return 1

	# Haptics activation path (TWRP 16.0 vs OrangeFox 16.0 minuitwrp)
	if [ -f "$root/bootable/recovery/twrpminui/haptics.cpp" ]; then
		apply_X6871_patch "$root/bootable/recovery" "$dev/patches/0004-Change-haptics-activation-file-path.patch" || return 1
	elif [ -f "$root/bootable/recovery/minuitwrp/events.cpp" ]; then
		apply_X6871_patch "$root/bootable/recovery" "$dev/patches/0005-Change-haptics-activation-file-path-minuitwrp.patch" || return 1
	else
		echo "ERROR: Neither twrpminui/haptics.cpp nor minuitwrp/events.cpp found in $root/bootable/recovery." >&2
		return 1
	fi

	# TWRP 16.0 DRM plane fallback and disabled repacking guards
	if [ -f "$root/bootable/recovery/twrpminui/graphics_drm.cpp" ]; then
		apply_X6871_patch "$root/bootable/recovery" "$dev/patches/0003-Fallback-to-unfiltered-DRM-plane-selection.patch" || return 1
	fi

	if grep -q 'twrpGlobalVars' "$root/bootable/recovery/Android.bp" 2>/dev/null; then
		apply_X6871_patch "$root/bootable/recovery" "$dev/patches/0002-Respect-disabled-repacking.patch" || return 1
	fi

	# OrangeFox 16.0 specific patches and build flags
	if [ -f "$root/bootable/recovery/orangefox.mk" ]; then
		apply_X6871_patch "$root/bootable/recovery" "$dev/patches/0006-Set-twrp-storage-ready-for-OrangeFox.patch" || return 1
		apply_X6871_patch "$root/bootable/recovery" "$dev/patches/0007-Skip-data-size-scan-before-decrypt.patch" || return 1
		apply_X6871_patch "$root/bootable/recovery" "$dev/patches/0008-Use-Dark-style-as-default-theme.patch" || return 1
		apply_X6871_patch "$root/bootable/recovery" "$dev/patches/0009-Improve-USB-OTG-naming-and-automount.patch" || return 1
		apply_X6871_patch "$root/bootable/recovery" "$dev/patches/0010-Sync-usb_otg-symlink-for-mounted-USB-OTG.patch" || return 1
		apply_X6871_patch "$root/bootable/recovery" "$dev/patches/0011-Resolve-OF_CURRENT_BRANCH-on-detached-HEAD.patch" || return 1

		export FOX_VIRTUAL_AB_DEVICE=1
		export FOX_VENDOR_BOOT_RECOVERY=1
		export FOX_DISABLE_UPDATEZIP=1
		export FOX_INSTALLER_VENDOR_BOOT_RAMDISK_INSTALL=0
		export FOX_VARIANT="k6.12"
		export FOX_NO_BLANK_DT2W=1
		export OF_MAINTAINER="${OF_MAINTAINER:-sheikhmehraann}"
		export OF_USE_GREEN_LED=0
		export FOX_ENABLE_APP_MANAGER=1
		export FOX_ENABLE_KERNELSU_SUPPORT=1
		export FOX_DELETE_AROMAFM=1
		export FOX_USE_BASH_SHELL=1
		export FOX_ASH_IS_BASH=1
		export FOX_USE_NANO_EDITOR=1
		export FOX_USE_TAR_BINARY=1
		export FOX_USE_LZ4_BINARY=1
		export FOX_USE_ZSTD_BINARY=1
		export FOX_USE_SED_BINARY=1
		export FOX_USE_XZ_UTILS=1
	fi

	echo "OK: X6871 recovery setup complete"
}

setup_X6871
