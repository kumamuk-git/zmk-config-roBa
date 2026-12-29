#!/usr/bin/env bash
# Run inside the initialized west workspace, before configuring any target.
set -euo pipefail
root=$(cd "$(dirname "$0")/.." && pwd)
zmk=$(west list -f '{abspath}' zmk)
messages=$(west list -f '{abspath}' zmk-studio-messages)
expected=$(west list -f '{revision}' zmk)
actual=$(git -C "$zmk" rev-parse HEAD)
patch=preflight
trap 'echo "ZMK $actual (expected $expected), $patch failed" >&2' ERR

# Also reject a stale workspace that agrees with its own outdated manifest.
cmp "$root/config/west.yml" "$(west topdir)/config/west.yml"
[[ $expected =~ ^[0-9a-f]{40}$ && $actual == "$expected" ]]
changes=$(git -C "$zmk" status --porcelain)
[[ -z $changes ]] || {
    echo "ZMK $actual is modified. Use a fresh workspace." >&2
    exit 1
}
test -s "$messages/proto/zmk/custom.proto"
test "$(git -C "$messages" rev-parse HEAD)" = "$(west list -f '{revision}' zmk-studio-messages)"
test -s "$root/patches/series"
while IFS= read -r patch || [[ -n $patch ]]; do
    echo "ZMK $actual applying $patch"
    git -C "$zmk" apply --check "$root/patches/$patch"
    git -C "$zmk" apply "$root/patches/$patch"
done < "$root/patches/series"

# Module patches are separate from the ZMK series.
for module in zmk-module-ble-management zmk-module-settings-rpc; do
    patch=${module#zmk-module-}.patch
    if [[ $module == zmk-module-ble-management ]]; then
        patch=ble-management-split.patch
    fi
    path=$(west list -f '{abspath}' "$module")
    expected=$(west list -f '{revision}' "$module")
    actual=$(git -C "$path" rev-parse HEAD)
    trap 'echo "$module $actual (expected $expected), $patch failed" >&2' ERR
    [[ $actual == "$expected" ]]
    changes=$(git -C "$path" status --porcelain)
    [[ -z $changes ]]
    echo "$module $actual applying $patch"
    git -C "$path" apply --check "$root/patches/$patch"
    git -C "$path" apply "$root/patches/$patch"
done
