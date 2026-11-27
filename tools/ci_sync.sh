#!/usr/bin/env bash
# Sync a recovery source tree on a constrained CI runner using sparse clang/rust checkouts.
# Usage: ci_sync.sh <recovery> <manifest-url> <branch>
set -euo pipefail

recovery="$1"
manifest_url="$2"
manifest_branch="$3"

repo init -u "$manifest_url" -b "$manifest_branch" --depth=1
rm -f .repo/local_manifests/ci-remove.xml
repo manifest -o .repo/ci-full.xml

has_project() {
    python3 - "$1" <<'PY'
import sys, xml.etree.ElementTree as ET
m = ET.parse(".repo/ci-full.xml").getroot()
for p in m.iter("project"):
    if p.get("path", p.get("name")) == sys.argv[1]:
        sys.exit(0)
sys.exit(1)
PY
}

big=()
for p in prebuilts/clang/host/linux-x86 prebuilts/rust; do
    if has_project "$p"; then
        big+=("$p")
    fi
done

if [ "$recovery" = "orangefox" ]; then
    for p in external/libvpx external/libwebm; do
        if has_project "$p"; then
            big+=("$p")
        fi
    done
fi

mkdir -p .repo/local_manifests
{
    echo '<manifest>'
    for p in "${big[@]}"; do
        echo "  <remove-project path=\"$p\" />"
    done
    if [ "$recovery" = "twrp" ]; then
        # Pin classic TWRP 16 UI (last commit before GUI2/YARP).
        echo '  <extend-project name="android_bootable_recovery" revision="0315dbb53c47a0532546b7056f6af71b4dc0ddab" />'
    fi
    if [ "$recovery" = "orangefox" ]; then
        echo '  <extend-project name="external/foxcli" revision="288f5579550ebd0d5e6325c1844a65bd3fb42d8c" />'
    fi
    echo '</manifest>'
} > .repo/local_manifests/ci-remove.xml

repo sync -c -j4 --force-sync --no-clone-bundle --no-tags ||
    repo sync -c -j2 --force-sync --no-clone-bundle --no-tags

project() {
    python3 - "$1" <<'PY'
import sys, xml.etree.ElementTree as ET
m = ET.parse(".repo/ci-full.xml").getroot()
remotes = {r.get("name"): r.get("fetch") for r in m.iter("remote")}
default = m.find("default")
for p in m.iter("project"):
    if p.get("path", p.get("name")) == sys.argv[1]:
        remote = p.get("remote") or default.get("remote")
        fetch = remotes[remote].rstrip("/")
        if fetch.startswith(".."):
            fetch = "https://android.googlesource.com"
        print(f"{fetch}/{p.get('name')} {p.get('revision') or default.get('revision')}")
        sys.exit(0)
sys.exit(1)
PY
}

sparse() {
    local path="$1"
    shift
    local url rev
    read -r url rev < <(project "$path")
    rm -rf "$path"
    git clone --filter=blob:none --no-checkout --depth=1 --no-tags "$url" "$path"
    git -C "$path" fetch --depth=1 --filter=blob:none origin "$rev"
    git -C "$path" sparse-checkout set "$@"
    git -C "$path" checkout -q FETCH_HEAD
}

if has_project prebuilts/clang/host/linux-x86; then
    clang=$(sed -n 's/.*ClangDefaultVersion *= *"\(clang-r[0-9a-z]*\)".*/\1/p' build/soong/cc/config/global.go | head -n1)
    bindgen=""
    if [ -f build/soong/rust/bindgen.go ]; then
        bindgen=$(sed -n 's/.*bindgenClangVersion *= *"\(clang-r[0-9a-z]*\)".*/\1/p' build/soong/rust/bindgen.go | head -n1)
    fi
    echo "Sparse clang: $clang $bindgen"
    [ -n "$clang" ] || { echo "ERROR: ClangDefaultVersion not found" >&2; exit 1; }
    clang_paths=("$clang" clang-stable soong)
    [ -n "$bindgen" ] && [ "$bindgen" != "$clang" ] && clang_paths+=("$bindgen")
    sparse prebuilts/clang/host/linux-x86 "${clang_paths[@]}"
fi

if has_project prebuilts/rust; then
    rust=$(sed -n 's/.*RustDefaultVersion *= *"\([0-9.]*\)".*/\1/p' build/soong/rust/config/global.go | head -n1)
    echo "Sparse rust: $rust"
    [ -n "$rust" ] || { echo "ERROR: RustDefaultVersion not found" >&2; exit 1; }
    sparse prebuilts/rust "linux-x86/$rust" linux-x86/stable bootstrap soong
    if [ -L prebuilts/rust/linux-x86/stable/rustfmt ]; then
        stable_ver=$(readlink prebuilts/rust/linux-x86/stable/rustfmt | sed -n 's|^\.\./\([^/]*\)/.*|\1|p')
        if [ -n "$stable_ver" ] && [ "$stable_ver" != "$rust" ]; then
            echo "Sparse rust stable target: linux-x86/$stable_ver/bin"
            git -C prebuilts/rust sparse-checkout add "linux-x86/$stable_ver/bin"
        fi
    fi
fi
