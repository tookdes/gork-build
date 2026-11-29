# Vendor crate patches (Linux musl / armv7 / ancient kernels)

These patches are **not** part of the upstream product tree series under
`maint/patches/`. They modify third-party crates in
`$CARGO_HOME/registry/src` after Cargo has fetched them.

## When to apply

Run after dependency download and **before** `cargo build` for Linux musl targets.

- `x86_64-unknown-linux-musl`: sqlite-vec musl typedef compatibility
- `aarch64-unknown-linux-musl`: sqlite-vec musl typedef compatibility
- `armv7-unknown-linux-musleabihf`: sqlite-vec plus ARM/ancient-kernel patches,
  including the AWS-LC entropy workaround for old kernels

```bash
# from the gork-build recipe repo root (after checkout + cargo fetch)
./maint/scripts/apply_vendor_patches.sh --target x86_64-unknown-linux-musl
```

The script is idempotent: it greps for a marker string and skips crates that
are already patched. The AWS-LC patch is version-selected because security
floors can legitimately advance `aws-lc-sys` beyond the upstream lock.

## Patches

| Patch | Crate | Purpose |
|-------|-------|---------|
| `aws-lc-sys-0.47.0-skip-rndgetentcnt.patch` | aws-lc-sys 0.47.0 | Current security-floor port: skip `RNDGETENTCNT` entropy wait in `ensure_dev_urandom_is_initialized` |
| `aws-lc-sys-0.45.0-skip-rndgetentcnt.patch` | aws-lc-sys 0.45.0 | Retained fallback for the previous security floor |
| `aws-lc-sys-0.39.1-skip-rndgetentcnt.patch` | aws-lc-sys 0.39.1 | Retained fallback for older upstream locks |
| `nono-0.53.0-arm-sys-openat.patch` | nono 0.53.0 | Define `SYS_OPENAT` / `SYS_OPENAT2` for `target_arch = "arm"` |
| `sqlite-vec-0.1.7-alpha.2-musl-uint-typedefs.patch` | sqlite-vec 0.1.7-alpha.2 | Disable BSD `u_int*_t` typedefs that break musl |

## Regenerating

Unpack the matching `.crate` from `~/.cargo/registry/cache/`, copy the
patched file from a working registry checkout (or re-apply the edit), then:

```bash
diff -u pristine/... patched/... | sed '1s|.*|--- a/...|;2s|.*|+++ b/...|' \
  > maint/vendor-patches/<name>.patch
```

Patches must apply with `patch -p1` from the crate root.
