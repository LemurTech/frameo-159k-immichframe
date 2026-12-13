# Patches

Two changes to `templates/adb_setup` in
[wesbos/photo-frame-dashboard](https://github.com/wesbos/photo-frame-dashboard),
needed on Frameo `v1.33.3` (82110) because its `/data/misc/adb/adb_keys`
contains only vendor `,QAAAA` entries.

These are **not** proposed upstream. They exist so the change is visible and
reviewable, and so you can apply them yourself if you would rather build from
the upstream tool than trust `payload/adb_setup`.

```bash
cd photo-frame-dashboard/scripts/frameo-adb-setup
git apply /path/to/repo/patches/0001-empty-baseline-classify-from-clean-keys.patch
git apply /path/to/repo/patches/0002-empty-gate-compare-against-raw-snapshot.patch
```

Apply them in order, on top of upstream `main`. The result should differ from
`payload/adb_setup` only in the build-label line the payload prints first.

If your firmware has a normal (non-vendor) `adb_keys`, you need neither patch.
