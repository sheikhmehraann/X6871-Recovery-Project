# Recovery Device Tree for Infinix GT 20 Pro (Infinix-X6871)

Self-contained recovery device tree for the Infinix GT 20 Pro (`Infinix-X6871`, MediaTek MT6895 / Dimensity 8200 Ultimate) targeting Android 16 with Linux 6.12 GKI kernel modules, Trustonic AIDL KeyMint/Gatekeeper decryption, display, touch, and haptics.

Supports multiple recovery projects from a single repository with automatic target detection in `AndroidProducts.mk`, `BoardConfig.mk`, and `vendorsetup.sh`:

- **TWRP** (Team Win Recovery Project, Android 16 — full ABI parity)
- **YARP** (Yet Another Recovery Project / TWRP 16 GUI2 — full ABI parity)
- **OFRP** (OrangeFox Recovery Project, `fox_16.0` — full ABI parity)
- **AERA** (AERA Recovery Project, `aera-16.0` — full ABI parity)
- **PBRP** (PitchBlack Recovery Project, `android-14.0` — builds cleanly; Android 14 `libc++.so`/`libbinder_ndk.so` lacks API 36 symbols required by stock Android 16 Trustonic/Boot HALs)
- **SHRP** (SkyHawk Recovery Project, `shrp-12.1` — builds cleanly; Android 12.1 lacks API 36 symbols, `android.hardware.boot-V1-ndk.so`, and AIDL health service)
- **Omni-based TWRP forks**

## Device Specifications

| Field | Value |
|---|---|
| Market Name | Infinix GT 20 Pro |
| Brand / Manufacturer | `Infinix` / `INFINIX` |
| Model | `Infinix X6871` |
| Codename / Board | `Infinix-X6871` |
| Hardware Product SKU | `X6871-OP` (OTA assert: `Infinix-X6871,X6871,X6871-OP,X6871-IN`) |
| SoC / Platform | MediaTek `mt6895` (Dimensity 8200 Ultimate) |
| Target OS / API Levels | Android 16 (Linux 6.12 GKI, 4K page size; shipping API `34`, board/vendor API `31`) |
| Display | 1080x2436 @ 480 dpi CSOT RM69220 144Hz + Pixelworks Iris 5 (`max-brightness=5119`) |
| Touch | Goodix GT9916 (`adaptive-ts.ko` + `gt9916_common.ko`) |
| Haptics | AWINIC RichTap (`tran_richtap_haptic_hv.ko`, `haptic_hv@5A`) |
| Thermal | MediaTek LVTS (`soc_temp_lvts.ko`, `/sys/class/thermal/thermal_zone0/temp`) |
| Partition Layout | Virtual A/B with dynamic EROFS partitions (`super` 12.4 GB) |
| Recovery Image | `vendor_boot.img` (header v4, 64 MiB, zstd PLATFORM + empty RECOVERY fragment) |

## Requirements

- Android 16 with Linux 6.12 GKI kernel ABI. Android 15 and older kernels are not supported.
- Clone this repository to `device/infinix/Infinix-X6871` inside your chosen recovery source tree.

```bash
git clone https://github.com/sheikhmehraann/X6871-Recovery-Project.git device/infinix/Infinix-X6871
```

## Building

`vendorsetup.sh` automatically detects the active recovery source tree (`TWRP`, `YARP`, `OFRP`, `AERA`, `PBRP`, `SHRP`), applies only the matching patches, and exports the required build variables.

### TWRP / YARP (Android 16)

```bash
repo init --depth=1 -u https://github.com/TWRP-Test/platform_manifest_twrp_aosp.git -b twrp-16.0
repo sync
git clone https://github.com/sheikhmehraann/X6871-Recovery-Project.git device/infinix/Infinix-X6871
source device/infinix/Infinix-X6871/vendorsetup.sh
source build/envsetup.sh
lunch twrp_X6871-bp2a-eng
m vendorbootimage
```

### OrangeFox (OFRP)

Inside an OrangeFox `fox_16.0` workspace:

```bash
source device/infinix/Infinix-X6871/vendorsetup.sh
source build/envsetup.sh
lunch twrp_X6871-bp2a-eng
m vendorbootimage
```

### AERA Recovery Project

Inside an AERA `aera-16.0` workspace:

```bash
source device/infinix/Infinix-X6871/vendorsetup.sh
source build/envsetup.sh
lunch twrp_X6871-bp2a-eng
m vendorbootimage
```

### PitchBlack (PBRP)

Inside a PBRP workspace (`vendor/pb/config/common.mk` present):

```bash
source device/infinix/Infinix-X6871/vendorsetup.sh
source build/envsetup.sh
lunch pb_X6871-eng
m vendorbootimage
```

### SkyHawk (SHRP) / Omni-based TWRP

Inside an SHRP or Omni-based recovery workspace:

```bash
source device/infinix/Infinix-X6871/vendorsetup.sh
source build/envsetup.sh
lunch omni_X6871-eng
m vendorbootimage
```

Output image: `out/target/product/Infinix-X6871/vendor_boot.img`

Note: Prebuilt kernel modules, Trustonic AIDL HALs, and VINTF manifests in this tree target Android 16 / Linux 6.12. Building under older Android 11/12/14 recovery manifests (such as upstream PBRP/SHRP branches) requires matching Android 16 platform sources or updated HAL/SEPolicy compatibility in the host manifest.

### GitHub Actions

Run the **Build Recoveries** workflow (`.github/workflows/build-recoveries.yml`) via `workflow_dispatch` to build `twrp`, `yarp`, `orangefox`, `aera`, `pbrp`, `shrp`, `android16`, or `all`. Each built `vendor_boot.img` is verified with `tools/verify_vendor_boot.py` before artifact upload.

## Flashing

```bash
fastboot flash vendor_boot vendor_boot.img
```

Do not use `fastboot reboot recovery`. Power off or reboot and hold **Power + Volume Up** to enter recovery.

## Updating Prebuilt Kernel Modules

When replacing `adaptive-ts.ko` or `tran_richtap_haptic_hv.ko` from a newer stock `odm_dlkm` image, re-apply both boot-mode patches:

```bash
python3 tools/patch_adaptive_ts_ko.py recovery/root/lib/modules/adaptive-ts.ko
python3 tools/patch_haptic_ko.py recovery/root/lib/modules/tran_richtap_haptic_hv.ko
```

Both scripts verify unique ARM64 instruction signatures before writing and support `--check`.

## Credits

- [rama982 / ramabondanp](https://github.com/ramabondanp) — original MT6895/X6871 recovery architecture, patches, and module patch tools
- Team Win Recovery Project / YARP
- OrangeFox Recovery Project
- AERA Recovery Project
- PitchBlack Recovery Project
- SkyHawk Recovery Project
- LineageOS
- MediaTek and Transsion
