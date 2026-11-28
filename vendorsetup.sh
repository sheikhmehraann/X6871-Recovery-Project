#!/bin/bash
#
# SPDX-License-Identifier: GPL-3.0-or-later
#

apply_X6871_patch() {
	local tree="$1"
	local patch="$2"
	local optional="${3:-0}"
	if git -C "$tree" apply --reverse --check "$patch" >/dev/null 2>&1; then
		echo "Already applied: $(basename "$patch")"
	elif git -C "$tree" apply --check "$patch" >/dev/null 2>&1; then
		git -C "$tree" apply "$patch" || return 1
		echo "Applied: $(basename "$patch")"
	elif [ "$optional" = "1" ]; then
		echo "Skipped (not applicable): $(basename "$patch")"
	else
		echo "ERROR: Cannot apply $patch to $tree; resolve the conflict first." >&2
		return 1
	fi
}

apply_X6871_first_matching_patch() {
	local tree="$1"
	shift
	local patch
	for patch in "$@"; do
		if git -C "$tree" apply --reverse --check "$patch" >/dev/null 2>&1; then
			echo "Already applied: $(basename "$patch")"
			return 0
		fi
		if git -C "$tree" apply --check "$patch" >/dev/null 2>&1; then
			git -C "$tree" apply "$patch" || return 1
			echo "Applied: $(basename "$patch")"
			return 0
		fi
	done
	return 1
}

detect_X6871_recovery() {
	local root="$1"
	if [ -f "$root/bootable/recovery/aera_config.mk" ]; then
		echo "AERA"
	elif [ -f "$root/bootable/recovery/orangefox.mk" ]; then
		echo "OFRP"
	elif [ -f "$root/vendor/pb/config/common.mk" ]; then
		echo "PBRP"
	elif [ -f "$root/vendor/shrp/shrp_final.sh" ]; then
		echo "SHRP"
	elif [ -d "$root/bootable/recovery/gui2" ] || [ -f "$root/bootable/recovery/twrpminui/haptics.cpp" ]; then
		echo "YARP"
	else
		echo "TWRP"
	fi
}

setup_X6871() {
	local root
	local dev
	local rec
	root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../../.." && pwd) || return 1
	dev="$root/device/infinix/Infinix-X6871"
	rec=$(detect_X6871_recovery "$root")

	echo "Detected recovery tree: $rec"

	if [ -d "$root/external" ] && [ ! -d "$root/external/gflags" ]; then
		git clone https://android.googlesource.com/platform/external/gflags/ -b android-12.1.0_r4 "$root/external/gflags" || return 1
	fi

	# Build system: zstd ramdisk compression
	if [ -f "$root/build/make/core/Makefile" ] && ! grep -q 'BOARD_RAMDISK_USE_ZSTD' "$root/build/make/core/Makefile"; then
		apply_X6871_first_matching_patch "$root/build/make" \
			"$dev/patches/0001-Add-zstd-ramdisk-compression.patch" \
			"$dev/patches/0015-Add-zstd-ramdisk-compression-legacy.patch" \
			"$dev/patches/0016-Add-zstd-ramdisk-compression-a12.patch" || {
			echo "ERROR: Could not patch zstd ramdisk compression in $root/build/make." >&2
			return 1
		}
	fi

	# SHRP android-12.1 pairs TeamWin system/core (libfscrypttwrp) with SHRP vendor/twrp (missing libfscrypt)
	if [ -f "$root/system/core/fs_mgr/Android.bp" ] && \
	   grep -q '"libfscrypttwrp"' "$root/system/core/fs_mgr/Android.bp" && \
	   [ ! -d "$root/vendor/twrp/libfscrypt" ] && \
	   [ ! -d "$root/vendor/pb/libfscrypt" ]; then
		apply_X6871_patch "$root/system/core" "$dev/patches/0019-Use-libfscrypt-when-libfscrypttwrp-absent.patch" || return 1
	fi

	# Haptics activation path across twrpminui (TWRP 16/YARP) and minuitwrp (OFRP/AERA/PBRP/SHRP/classic TWRP)
	if [ -f "$root/bootable/recovery/twrpminui/haptics.cpp" ]; then
		apply_X6871_patch "$root/bootable/recovery" "$dev/patches/0004-Change-haptics-activation-file-path.patch" || return 1
	elif [ -f "$root/bootable/recovery/twrpminui/events.cpp" ]; then
		apply_X6871_patch "$root/bootable/recovery" "$dev/patches/0017-Change-haptics-activation-file-path-twrpminui-events.patch" || return 1
	elif [ -f "$root/bootable/recovery/minuitwrp/events.cpp" ]; then
		apply_X6871_first_matching_patch "$root/bootable/recovery" \
			"$dev/patches/0005-Change-haptics-activation-file-path-minuitwrp.patch" \
			"$dev/patches/0014-Change-haptics-activation-file-path-minuitwrp-generic.patch" || {
			echo "ERROR: No haptics patch matched $root/bootable/recovery/minuitwrp/events.cpp." >&2
			return 1
		}
	else
		echo "ERROR: No supported haptics source file found in $root/bootable/recovery." >&2
		return 1
	fi

	# Ensure twrp.storage.ready is set after temporary /vendor unmount cleanup and wait for Trustonic/keystore2 before decryption
	if [ -f "$root/bootable/recovery/partitionmanager.cpp" ] && ! grep -q 'init.svc.vendor.keymint-trustonic' "$root/bootable/recovery/partitionmanager.cpp"; then
		apply_X6871_first_matching_patch "$root/bootable/recovery" \
			"$dev/patches/0006-Set-twrp-storage-ready-for-OrangeFox.patch" \
			"$dev/patches/0012-Set-twrp-storage-ready-for-pbrp.patch" \
			"$dev/patches/0013-Set-twrp-storage-ready-for-shrp.patch" \
			"$dev/patches/0018-Set-twrp-storage-ready-for-twrp16.patch" \
			"$dev/patches/0021-Wait-for-crypto-ready-after-storage-ready-yarp.patch" || {
			echo "ERROR: Could not patch twrp.storage.ready / crypto wait in $root/bootable/recovery/partitionmanager.cpp." >&2
			return 1
		}
	fi

	# TWRP 16 / YARP DRM plane fallback and disabled repacking guards
	if [ -f "$root/bootable/recovery/twrpminui/graphics_drm.cpp" ]; then
		apply_X6871_patch "$root/bootable/recovery" "$dev/patches/0003-Fallback-to-unfiltered-DRM-plane-selection.patch" 1 || return 1
	fi

	if grep -q 'twrpGlobalVars' "$root/bootable/recovery/Android.bp" 2>/dev/null; then
		apply_X6871_patch "$root/bootable/recovery" "$dev/patches/0002-Respect-disabled-repacking.patch" 1 || return 1
	fi

	case "$rec" in
		OFRP)
			apply_X6871_patch "$root/bootable/recovery" "$dev/patches/0007-Skip-data-size-scan-before-decrypt.patch" 1 || return 1
			apply_X6871_patch "$root/bootable/recovery" "$dev/patches/0008-Use-Dark-style-as-default-theme.patch" 1 || return 1
			apply_X6871_patch "$root/bootable/recovery" "$dev/patches/0009-Improve-USB-OTG-naming-and-automount.patch" 1 || return 1
			apply_X6871_patch "$root/bootable/recovery" "$dev/patches/0010-Sync-usb_otg-symlink-for-mounted-USB-OTG.patch" 1 || return 1
			apply_X6871_patch "$root/bootable/recovery" "$dev/patches/0011-Resolve-OF_CURRENT_BRANCH-on-detached-HEAD.patch" 1 || return 1

			export FOX_VIRTUAL_AB_DEVICE=1
			export FOX_VENDOR_BOOT_RECOVERY=1
			export FOX_DISABLE_UPDATEZIP=1
			export FOX_INSTALLER_VENDOR_BOOT_RAMDISK_INSTALL=0
			export FOX_VARIANT="k6.12"
			export OF_MAINTAINER="${OF_MAINTAINER:-sheikhmehraann}"
			export OF_USE_GREEN_LED=0
			export FOX_ENABLE_APP_MANAGER=1
			export FOX_ENABLE_KERNELSU_SUPPORT=1
			export FOX_DELETE_AROMAFM=1
			export FOX_USE_BASH_SHELL=1
			export FOX_ASH_IS_BASH=1
			export FOX_USE_TAR_BINARY=1
			export FOX_USE_LZ4_BINARY=1
			export FOX_USE_ZSTD_BINARY=1
			export FOX_USE_SED_BINARY=1
			export FOX_USE_XZ_UTILS=1
			export FOX_USE_GREP_BINARY=1
			export FOX_USE_BUSYBOX_BINARY=1
			export FOX_USE_FSCK_EROFS_BINARY=1
			;;
		AERA)
			apply_X6871_patch "$root/bootable/recovery" "$dev/patches/0009-Improve-USB-OTG-naming-and-automount.patch" 1 || return 1
			apply_X6871_patch "$root/bootable/recovery" "$dev/patches/0020-Resolve-OF_CURRENT_BRANCH-on-detached-HEAD-aera.patch" 1 || return 1

			export LC_ALL="C"
			export AERA_BUILD_TYPE=Beta
			export AERA_BUILD_STATUS=Unofficial
			export AERA_VARIANT="k6.12"
			export AERA_AB_DEVICE=1
			export AERA_VIRTUAL_AB_DEVICE=1
			export AERA_VENDOR_BOOT_RECOVERY=1
			export AERA_DISABLE_UPDATEZIP=1
			export AERA_INSTALLER_VENDOR_BOOT_RAMDISK_INSTALL=0
			export AERA_ENABLE_ROOT_MANAGER=1
			export AERA_ENABLE_WLAN=1
			export AERA_ROOT_MODULE_KERNELS="6.12"
			export AERA_MAINTAINER="${AERA_MAINTAINER:-sheikhmehraann}"
			export AERA_USE_BASH_SHELL=1
			export AERA_ASH_IS_BASH=1
			export AERA_USE_NANO_EDITOR=1
			export AERA_USE_TAR_BINARY=1
			export AERA_USE_LZ4_BINARY=1
			export AERA_USE_ZSTD_BINARY=1
			export AERA_USE_SED_BINARY=1
			export AERA_USE_XZ_UTILS=1
			export AERA_USE_GREP_BINARY=1
			export AERA_USE_BUSYBOX_BINARY=1
			export AERA_USE_FSCK_EROFS_BINARY=1
			;;
		PBRP)
			export ALLOW_MISSING_DEPENDENCIES=true
			;;
		SHRP)
			export ALLOW_MISSING_DEPENDENCIES=true
			;;
	esac

	echo "OK: X6871 recovery setup complete ($rec)"
}

setup_X6871
