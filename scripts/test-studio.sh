#!/usr/bin/env bash
# Run from the west workspace after scripts/build.py. Use fresh simulated flash.
set -euo pipefail
root=$(cd "$(dirname "$0")/.." && pwd)
work=$(west topdir)
export ZEPHYR_BASE
ZEPHYR_BASE=$(west list -f '{abspath}' zephyr)
export ZMK_SRC_DIR
ZMK_SRC_DIR=$(west list -f '{abspath}' zmk)/app
run="$ZMK_SRC_DIR/run-test.sh"
out=$(mktemp -d "$work/studio-tests.XXXXXX")
echo "Test logs: $out"
cd "$out"
export ZMK_BUILD_DIR="$out/zmk"
"$run" "$ZMK_SRC_DIR/tests/studio"

for name in zmk-feature-custom-settings zmk-feature-fast-keymap zmk-feature-runtime-macro \
            zmk-feature-runtime-combo zmk-module-runtime-input-processor \
            zmk-behavior-runtime-sensor-rotate zmk-module-ble-management \
            zmk-feature-os-detection zmk-feature-default-layer zmk-feature-device-info \
            zmk-feature-watchdog zmk-feature-kscan-diagnostics \
            zmk-driver-pmw3610-with-custom-studio-rpc zmk-module-settings-rpc; do
    tests=$(west list -f '{abspath}' "$name")/tests
    mkdir "$out/$name"
    cd "$out/$name"
    export ZMK_BUILD_DIR="$PWD/build"
    if [[ $name == zmk-behavior-runtime-sensor-rotate || $name == zmk-module-settings-rpc ]]; then
        # These snapshots predate the native_sim board rename.
        mkdir tests
        cp -r "$tests"/{test.dtsi,studio} tests/
        tests=$PWD/tests
        for ext in conf keymap; do
            mv "$tests/studio/native_posix_64.$ext" "$tests/studio/native_sim.$ext"
        done
    fi
    test -f "$tests/studio/native_sim.keymap"
    for file in "$tests"/*/native_sim.keymap; do
        # The generic Custom Settings relay is not enabled on roBa.
        [[ $name == zmk-feature-custom-settings && $file == */split_peripheral/* ]] && continue
        echo "$file"
        "$run" "$(dirname "$file")"
    done
done

# The upstream RPC test uses a fake identifier store. Exercise keymap save
# and discard against simulated NVS in a private copy of the same module.
mkdir "$out/nvs"
cd "$out/nvs"
git -C "$(west list -f '{abspath}' zmk-feature-fast-keymap)" archive HEAD | tar -x
git apply --check "$root/tests/fast-keymap-nvs.patch"
git apply "$root/tests/fast-keymap-nvs.patch"
ZMK_EXTRA_MODULES=$PWD ZMK_BUILD_DIR=$PWD/build "$run" tests/studio

# Exercise the same activity handler as the firmware against simulated NVS.
mkdir "$out/settings-nvs"
cd "$out/settings-nvs"
git -C "$(west list -f '{abspath}' zmk-module-settings-rpc)" archive HEAD | tar -x
git apply "$root/patches/settings-rpc.patch"
git apply "$root/tests/settings-nvs.patch"
for ext in conf keymap; do
    mv "tests/studio/native_posix_64.$ext" "tests/studio/native_sim.$ext"
done
ZMK_EXTRA_MODULES=$PWD ZMK_BUILD_DIR=$PWD/build "$run" tests/studio
