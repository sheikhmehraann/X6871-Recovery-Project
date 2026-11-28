#!/system/bin/sh
# Bring up MediaTek MT6895 (CONNAC2 soc7_0) Wi-Fi in AERA recovery.
PATH=/system/bin:/sbin:/vendor/bin
export PATH

LOG=/tmp/aera_wlan_mtk.log
LOCKDIR=/tmp/aera_wlan_mtk.lock

log() {
    echo "[aera-wlan-mtk] $*" >> "$LOG"
    echo "[aera-wlan-mtk] $*" > /dev/kmsg 2>/dev/null || true
}

prop() {
    getprop "$1" 2>/dev/null
}

is_loaded() {
    mod_name=$(printf '%s' "$1" | tr '-' '_')
    grep -q "^${mod_name} " /proc/modules 2>/dev/null
}

load_ko() {
    mod_dir="$1"
    mod_file="$2"
    mod_base="${mod_file%.ko}"
    if is_loaded "$mod_base"; then
        return 0
    fi
    if [ ! -f "$mod_dir/$mod_file" ]; then
        log "missing module: $mod_dir/$mod_file"
        return 1
    fi
    if ! insmod "$mod_dir/$mod_file" 2>> "$LOG"; then
        if ! is_loaded "$mod_base"; then
            log "insmod failed: $mod_dir/$mod_file"
            return 1
        fi
    fi
    return 0
}

bring_iface_up() {
    if [ -x /system/bin/ifconfig ]; then
        /system/bin/ifconfig wlan0 up 2>> "$LOG" || true
    elif [ -x /system/bin/ip ]; then
        /system/bin/ip link set wlan0 up 2>> "$LOG" || true
    fi
}

# Serialize concurrent post-decrypt and UI bring-up triggers.
if ! mkdir "$LOCKDIR" 2>/dev/null; then
    i=0
    while [ "$i" -lt 150 ]; do
        [ -e /sys/class/net/wlan0 ] && break
        [ ! -d "$LOCKDIR" ] && break
        sleep 0.1
        i=$((i + 1))
    done
    if [ -e /sys/class/net/wlan0 ]; then
        bring_iface_up
        setprop wlan.driver.status ok
        setprop wifi.interface wlan0
        [ "$(prop wifi.driver.ready)" = "true" ] || setprop wifi.driver.ready true
        setprop sys.aera.wlan.up 0
        exit 0
    fi
    exit 1
fi
trap 'rmdir "$LOCKDIR" 2>/dev/null || true; setprop sys.aera.wlan.up 0' EXIT

if [ "$(prop ro.aera.fastbootd)" = "1" ] || \
   [ "$(prop ro.aera.fastbootd)" = "true" ] || \
   [ "$(prop sys.usb.config.aera_fastbootd)" = "1" ]; then
    log "fastbootd mode: skipping WLAN bring-up"
    exit 0
fi

mkdir -p /tmp/recovery/sockets 2>/dev/null || true
chmod 0777 /tmp/recovery /tmp/recovery/sockets 2>/dev/null || true

if [ -e /sys/class/net/wlan0 ]; then
    bring_iface_up
    setprop wlan.driver.status ok
    setprop wifi.interface wlan0
    setprop wifi.driver.ready true
    exit 0
fi

log "starting MT6895 CONNAC2 Wi-Fi bring-up"

# Ensure all /lib/modules prerequisites required by MT6895 CONNSYS/WLAN are loaded
# regardless of whether first_stage_init used modules.load or modules.load.recovery.
for mod in \
    mrdump.ko \
    log_store.ko \
    aee_aed.ko \
    irq-dbg.ko \
    ufs-mediatek-dbg.ko \
    emi-mpu.ko \
    emi.ko \
    device-apc-common.ko \
    pinctrl-mtk-v2.ko \
    pinctrl-mtk-common-v2_debug.ko \
    spmi-mtk-pmif.ko \
    pmic_lbat_service.ko \
    pmic_lvsys_notify.ko \
    mtk-dvfsrc.ko \
    mtk_disp_notify.ko \
    mediatek_drm_v1.ko \
    mtk_slbc.ko \
    tnek.ko \
    transsion_tranlog.ko; do
    load_ko /lib/modules "$mod" || log "warning: prerequisite $mod failed"
done

# Stage 1: Load CONNSYS core and dependency modules (connfem before conninfra).
for mod in \
    mtk_low_battery_throttling.ko \
    connadp.ko \
    ccci_util_lib.ko \
    rps_perf.ko \
    ccmni.ko \
    ccci_auxadc.ko \
    mtk_dynamic_loading_throttling.ko \
    mtk_mdpm.ko \
    mtk_pbm.ko \
    ccci_md_all.ko \
    connfem.ko \
    conninfra.ko; do
    load_ko /vendor/lib/modules/wifi "$mod" || exit 1
done

# Stage 2: Initialize CONNSYS via conninfra_loader before loading Wi-Fi sub-drivers.
i=0
while [ "$i" -lt 50 ] && [ ! -e /dev/conninfra_dev ]; do
    sleep 0.1
    i=$((i + 1))
done
if [ ! -e /dev/conninfra_dev ]; then
    log "error: /dev/conninfra_dev not created"
    exit 1
fi
chmod 0666 /dev/conninfra_dev 2>/dev/null || true

if [ "$(prop vendor.connsys.driver.ready)" != "yes" ]; then
    /vendor/bin/conninfra_loader >> "$LOG" 2>&1 || log "conninfra_loader exited $?"
    i=0
    while [ "$i" -lt 100 ] && [ "$(prop vendor.connsys.driver.ready)" != "yes" ]; do
        sleep 0.1
        i=$((i + 1))
    done
fi
log "vendor.connsys.driver.ready=$(prop vendor.connsys.driver.ready)"

# Stage 3: Load wireless stack, Wi-Fi chrdev, and gen4m driver.
for mod in \
    rfkill.ko \
    cfg80211.ko \
    mddp.ko \
    wmt_chrdev_wifi_connac2.ko \
    wlan_drv_gen4m_6895.ko; do
    load_ko /vendor/lib/modules/wifi "$mod" || exit 1
done

# Stage 4: Power on Wi-Fi subsystem via /dev/wmtWifi to load soc7_0 firmware and register wlan0.
i=0
while [ "$i" -lt 50 ] && [ ! -e /dev/wmtWifi ]; do
    sleep 0.1
    i=$((i + 1))
done
if [ ! -e /dev/wmtWifi ]; then
    log "error: /dev/wmtWifi not created"
    exit 1
fi
chmod 0666 /dev/wmtWifi 2>/dev/null || true

wmt_ok=0
try=0
while [ "$try" -lt 10 ]; do
    if printf '1' > /dev/wmtWifi 2>> "$LOG"; then
        wmt_ok=1
        break
    fi
    log "retry $try: write 1 > /dev/wmtWifi failed, waiting"
    sleep 0.5
    try=$((try + 1))
done
if [ "$wmt_ok" -ne 1 ]; then
    log "error: write 1 > /dev/wmtWifi failed after retries"
    exit 1
fi

i=0
while [ "$i" -lt 150 ] && [ ! -e /sys/class/net/wlan0 ]; do
    sleep 0.1
    i=$((i + 1))
done
if [ ! -e /sys/class/net/wlan0 ]; then
    log "error: wlan0 did not appear after enabling wmtWifi"
    exit 1
fi

bring_iface_up
setprop wlan.driver.status ok
setprop wifi.interface wlan0
setprop wifi.driver.ready true
log "wlan0 ready"
exit 0
