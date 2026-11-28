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

if [ -e /sys/class/net/wlan0 ]; then
    ip link set wlan0 up 2>> "$LOG" || true
    setprop wifi.driver.ready true
    exit 0
fi

log "starting MT6895 CONNAC2 Wi-Fi bring-up"

# Ensure staged prerequisite modules not in modules.load.recovery are loaded.
for mod in mtk_slbc.ko; do
    load_ko /lib/modules "$mod" || log "warning: prerequisite $mod failed"
done

# Load MT6895 Wi-Fi dependency closure in topological order.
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
    conninfra.ko \
    wmt_chrdev_wifi_connac2.ko \
    rfkill.ko \
    cfg80211.ko \
    mddp.ko \
    connfem.ko \
    wlan_drv_gen4m_6895.ko; do
    load_ko /vendor/lib/modules/wifi "$mod" || exit 1
done

# Initialize CONNSYS via conninfra_loader.
i=0
while [ "$i" -lt 50 ] && [ ! -e /dev/conninfra_dev ]; do
    sleep 0.1
    i=$((i + 1))
done
if [ ! -e /dev/conninfra_dev ]; then
    log "error: /dev/conninfra_dev not created"
    exit 1
fi

if [ "$(prop vendor.connsys.driver.ready)" != "yes" ]; then
    /vendor/bin/conninfra_loader >> "$LOG" 2>&1 || log "conninfra_loader exited $?"
    i=0
    while [ "$i" -lt 100 ] && [ "$(prop vendor.connsys.driver.ready)" != "yes" ]; do
        sleep 0.1
        i=$((i + 1))
    done
fi
log "vendor.connsys.driver.ready=$(prop vendor.connsys.driver.ready)"

# Power on Wi-Fi subsystem via /dev/wmtWifi to load soc7_0 firmware and register wlan0.
i=0
while [ "$i" -lt 50 ] && [ ! -e /dev/wmtWifi ]; do
    sleep 0.1
    i=$((i + 1))
done
if [ ! -e /dev/wmtWifi ]; then
    log "error: /dev/wmtWifi not created"
    exit 1
fi

echo 1 > /dev/wmtWifi 2>> "$LOG" || {
    log "error: write 1 > /dev/wmtWifi failed"
    exit 1
}

i=0
while [ "$i" -lt 150 ] && [ ! -e /sys/class/net/wlan0 ]; do
    sleep 0.1
    i=$((i + 1))
done
if [ ! -e /sys/class/net/wlan0 ]; then
    log "error: wlan0 did not appear after enabling wmtWifi"
    exit 1
fi

ip link set wlan0 up 2>> "$LOG" || true
setprop wifi.driver.ready true
log "wlan0 ready"
exit 0
