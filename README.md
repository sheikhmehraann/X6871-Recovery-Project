# Recovery Device Tree for Infinix GT 20 Pro (X6871)

Self-contained recovery device tree for the Infinix GT 20 Pro (`Infinix-X6871`, MediaTek MT6895 / Dimensity 8200 Ultimate), built from stock `X6871-16.3.0.155SP22(OP009PF001AZ)` firmware (Android 16, Linux GKI 6.12.38).

Supports both TWRP 16.0 and OrangeFox 16.0 in a single repository with no external common-tree dependency.

## Device Specifications

| Field | Value |
|---|---|
| Device | Infinix GT 20 Pro |
| Codename | `Infinix-X6871` (`x6871_h962` / `X6871-OP` / `X6871-IN`) |
| SoC | MediaTek MT6895 (Dimensity 8200 Ultimate) |
| Firmware Base | `X6871-16.3.0.155SP22` (`16/BP2A.250605.031.A3/301550050`, verified identical to live `X6871-IN` `301550059`) |
| Kernel | Linux 6.12.38 GKI (`android16-6.12`, 4K page size) |
| Display | 1080x2436 CSOT RM69220 144Hz + Pixelworks Iris 5 (`max-brightness=5119`) |
| Touch | Goodix GT9916 (`adaptive-ts.ko` + `gt9916_common.ko`) |
| Haptics | AWINIC RichTap (`tran_richtap_haptic_hv.ko`, `haptic_hv@5A`) |
| Partition Layout | Virtual A/B with dynamic EROFS partitions (`super` 12.4 GB) |
| Recovery Image | `vendor_boot.img` (header v4, 64 MiB, zstd PLATFORM + empty RECOVERY fragment) |

## Requirements

- Android 16 (`X6871-16.3.0.155` or ABI-compatible Linux 6.12.38 firmware). Android 15 and older firmware are not supported.
- All packaged kernel modules, DTB, Trustonic TEE binaries, libraries, `mcRegistry` drivers/trustlets, VINTF fragments, and firmware blobs are extracted directly from stock `X6871-16.3.0.155SP22(OP009PF001AZ)`.

## Building

### TWRP 16.0

Use the `TWRP-Test` AOSP manifest (`twrp-16.0` branch):

```bash
repo init --depth=1 -u https://github.com/TWRP-Test/platform_manifest_twrp_aosp.git -b twrp-16.0
repo sync
git clone https://github.com/sheikhmehraann/X6871-Recovery-Project.git device/infinix/Infinix-X6871
source build/envsetup.sh
lunch twrp_X6871-eng
m vendorbootimage
```

### OrangeFox 16.0

Clone this repository to `device/infinix/Infinix-X6871` inside an OrangeFox `fox_16.0` workspace:

```bash
source build/envsetup.sh
lunch twrp_X6871-eng
m vendorbootimage
```

`vendorsetup.sh` automatically detects whether `bootable/recovery` is TWRP 16.0 or OrangeFox 16.0 and applies only the matching patches.

Output image: `out/target/product/Infinix-X6871/vendor_boot.img`

## Flashing

```bash
fastboot flash vendor_boot vendor_boot.img
```

Do not use `fastboot reboot recovery`. Power off or reboot and hold **Power + Volume Up** to enter recovery.

## Updating Prebuilt Kernel Modules

When replacing `adaptive-ts.ko` or `tran_richtap_haptic_hv.ko` from a newer stock `odm_dlkm` dump, re-apply both boot-mode patches:

```bash
python3 tools/patch_adaptive_ts_ko.py recovery/root/lib/modules/adaptive-ts.ko
python3 tools/patch_haptic_ko.py recovery/root/lib/modules/tran_richtap_haptic_hv.ko
```

Both scripts verify unique ARM64 instruction signatures before writing and support `--check`.

## Credits

- [rama982 / ramabondanp](https://github.com/ramabondanp) — original MT6895/X6871 TWRP 16.0 and OrangeFox 16.0 architecture, patches, and module patch tools
- Team Win Recovery Project
- OrangeFox Recovery Project
- LineageOS
- MediaTek and Transsion for stock firmware binaries
