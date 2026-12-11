# Does Cranelift's exported integer stay defined?

This downstream test asks Cranelift to emit one retained, read-only, externally visible `u32` named `answer` for ARM64 Darwin. LLVM's `llvm-readobj` independently reads the relocatable Mach-O file. It checks that `_answer` is an external section definition at the start of `__TEXT,__const` and that its four bytes are `78 56 34 12`. The only generated object contains ordinary scalar data. The check ends after inspection.

The [producer PR](https://github.com/commitkin/demo-rust-object/pull/1) replays [object commit 7f426a5](https://github.com/gimli-rs/object/commit/7f426a5a1d1bd360be09696fc0d4ef0da67fbbb0) from [PR 891](https://github.com/gimli-rs/object/pull/891) against [its parent](https://github.com/gimli-rs/object/commit/28f9faa384ab212912085d755724903049d04405). These commits precede the [October 2 report](https://github.com/gimli-rs/object/issues/1002). Both producer manifests still identify the crate as `object 0.39.1`. The demo removes the parent workspace declaration on both branches so Commitkin can package the standalone crate. The complete PR diff and both Rust source trees match upstream.

## Frozen consumer

The three files in `historical/cranelift-object/src` come from [77bb6ff](https://github.com/bytecodealliance/wasmtime/commit/77bb6ff8a2019bf26849951f8ec557739c7183bf), the parent of [Wasmtime's object 0.40 update](https://github.com/bytecodealliance/wasmtime/commit/1589593445677cac435342c28c789f145e806fe8). They also match the published cranelift-object 0.135.0 sources before the two compatibility edits. Its standalone published manifest supplies the dependency declarations. In `backend.rs` two patterns gain `..` so one source accepts the additional flag fields on both sides of the producer change. The assignments and their order are preserved.

The consumer locks Cranelift 0.135.0 and a single crates.io `object 0.39.1`. Commitkin substitutes its packaged object crate, verifies the resolved package and compiled dependency chain, and compares dependency fingerprints between attempts. The production workflow runs `cargo test --test scalar` in a digest-pinned Rust 1.100.1 container with that toolchain's LLVM reader. Cranelift's target is ARM64 Darwin on both Linux and macOS hosts.

## Reproduce

```sh
rustup toolchain install 1.100.1 --profile minimal --component llvm-tools
git clone https://github.com/gimli-rs/object /tmp/scalar-object
git clone --filter=blob:none https://github.com/bytecodealliance/wasmtime /tmp/scalar-wasmtime
bash replay/controls.sh "$(mktemp -d)" /tmp/scalar-object /tmp/scalar-wasmtime
```

The control script verifies each crate's resolved path. It tests the immediate parent, candidate, retry, and the candidate with the downstream operation reordered. To check later producer revisions it substitutes the historical object backend from the 0.40 update. For the release comparison it also selects `object = "=0.40.0"` in the standalone backend manifest. It applies the exact merged [Wasmtime #14519](https://github.com/bytecodealliance/wasmtime/pull/14519) patch to that same backend and reruns the same scalar test on the same producer.

Cranelift's license is in `historical/cranelift-object/LICENSE`. The harness is MIT licensed.

