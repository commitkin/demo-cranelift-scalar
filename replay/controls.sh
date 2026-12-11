#!/usr/bin/env bash
# Arguments: fresh work directory, upstream object clone, upstream Wasmtime clone.
set -euo pipefail
root=$(cd "$(dirname "$0")/.." && pwd)
work=$(mkdir -p "$1" && cd "$1" && pwd)
producer=$(cd "$2" && pwd)
wasmtime=$(cd "$3" && pwd)
export RUSTUP_TOOLCHAIN=1.100.1
export CARGO_TARGET_DIR="${CARGO_TARGET_DIR:-$work/target}"
mkdir -p "$work/consumer/replay"
cp -R "$root/historical" "$root/Cargo.toml" "$root/Cargo.lock" "$root/tests" "$work/consumer/"
cp "$root/replay/inspect.py" "$work/consumer/replay/"
cd "$work/consumer"
rustc -vV
inspector="$(rustc --print sysroot)/lib/rustlib/$(rustc -vV | sed -n 's/^host: //p')/bin/llvm-readobj"
"$inspector" --version | head -4

check() {
    local label=$1 rev=$2 expected=$3
    local checkout="$work/object-$rev"
    if test ! -d "$checkout"; then
        mkdir -p "$checkout"
        git -C "$producer" archive "$rev" | tar -x -C "$checkout"
    fi
    printf '\n%s object %s\n' "$label" "$(git -C "$producer" rev-parse "$rev^{commit}")"
    local patch=(--config "patch.crates-io.object.path=\"$checkout\"")
    cargo metadata --format-version=1 "${patch[@]}" > "$work/graph.json"
    python3 - "$work/graph.json" "$checkout" <<'PY'
import json, sys
from pathlib import Path
p, = [p for p in json.loads(Path(sys.argv[1]).read_text())["packages"] if p["name"] == "object"]
assert Path(p["manifest_path"]).resolve().parent == Path(sys.argv[2]).resolve()
print(f'Cargo selected {p["name"]} {p["version"]} at {p["manifest_path"]}')
PY
    if cargo test --locked "${patch[@]}" --test scalar -- --nocapture > "$work/$label.log" 2>&1; then
        grep -E '^_answer|^test result:' "$work/$label.log"
        test "$expected" = defined
    else
        tail -19 "$work/$label.log"
        test "$expected" = undefined
        grep -F 'LLVM reported _answer type=Undef (0x0)' "$work/$label.log"
    fi
}
parent=28f9faa384ab212912085d755724903049d04405
candidate=7f426a5a1d1bd360be09696fc0d4ef0da67fbbb0
release=400e64fbcb03fddb4b1ae8aef1868976ab999acc
update=1589593445677cac435342c28c789f145e806fe8
fix=ee99a4200e07dd16a6c8363e4268f929acb2313c
check parent "$parent" defined
check candidate "$candidate" undefined
check retry "$candidate" undefined
python3 "$root/replay/apply_fix.py" historical/cranelift-object
check fixed-order "$candidate" defined

# Later revisions use newtyped constants. Use the exact August backend sources.
git -C "$wasmtime" archive "$update:cranelift/object/src" | tar -x -C historical/cranelift-object/src
check before-964 7caf64f4f6b958d3b8b491b04a07aa987f4fd07f undefined
check after-964 441d84e0e88249815b09756e3b9c3d9a5b0157e4 undefined
sed -i.bak 's/^version = "0.39.0"$/version = "=0.40.0"/' historical/cranelift-object/Cargo.toml
check release "$release" undefined
git -C "$wasmtime" diff "$fix^" "$fix" -- cranelift/object/src/backend.rs > "$work/merged.patch"
(cd historical/cranelift-object && git apply --no-index -p3 "$work/merged.patch")
check release-fixed "$release" defined

