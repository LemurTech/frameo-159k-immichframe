# Firmware notes

What was observed on a Frameo 159K running `v1.33.3` (versionCode `82110`), and why it matters if you are on something else.

Before anything here, read the upstream guide: [docs/frameo-159k.md](https://github.com/wesbos/photo-frame-dashboard/blob/main/docs/frameo-159k.md). It is maintained and covers the reviewed path. Prior work for firmware 80321 is at [Simopich/frameo-159k-adb-tools](https://github.com/Simopich/frameo-159k-adb-tools); the mechanism itself originates in [dusty-du/frameo-159k-jailbreak-builder](https://github.com/dusty-du/frameo-159k-jailbreak-builder).

## Identify your firmware first

Frameo shows the app version and version code in its settings. Note both. The version code is what the updater compares, so you need it if you build your own card (`--installed-version-code`).

If your version code is **higher than the payload APK's**, the updater skips your command and the card does nothing. Build your own card with a higher `--version-code` in that case.

## What does not work on the 159K

Worth knowing so you do not spend a weekend on it.

| Method | Result |
|---|---|
| USB ADB (any cable, any host) | The device never enumerates. It has a USB-A port and a USB-C power port; ADB over USB does not come up. |
| `adb tcpip 5555` | Needs an existing ADB connection, so it cannot bootstrap itself. |
| Frameo's own SD "install APK" | Rejects the payload with `1103 - Failed to install APK`. |
| `Win+N` on a USB keyboard | No effect on this build. |
| Boot ramdisk patch / Rockchip loader mode | Likely requires opening the case. Not attempted, not recommended. |

The manufacturer-utility route (the shell-injection payload) is the one that works without opening the device.

## Vendor-only `adb_keys` is the real obstacle

On 1.33.3 the payload does get root — `uid=0`, domain `u:r:toolbox:s0` — but `/data/misc/adb/adb_keys` contains **only** vendor entries beginning with `,QAAAA`. Two things follow:

1. `adbd` cannot use those lines, so the file must be extended with a real key.
2. The upstream tool treats `,QAAAA`-prefixed lines as malformed vendor junk and strips them. That leaves an empty user baseline, and the tool's two guards then fail *because* the device had no pre-existing key of its own.

That is the entire reason for the patches in `patches/`. Without them you get:

- `ERROR: invalid current key snapshot`
- `ERROR: empty key baseline changed before replacement`

Both are guards written for a device that already had a user key. Neither indicates a broken exploit.

If your firmware has a **normal** (non-vendor) `adb_keys`, the unpatched upstream tool works and you do not need either patch.

## The payload is fast

The script completes within about 5–10 seconds of card insertion. The screen reports `APK successfully installed` when the injected shell command exits 0. A `1103` message means it exited non-zero, so read `result.txt` — do not assume it is cosmetic.

Card-trip hygiene matters more than speed: the payload locates itself via `find /storage -maxdepth 2 -name adb_setup`, which returns the **first** match. A stale `adb_setup` at the card root will run instead of a newer one in a subfolder. Wipe the card, and check the byte size of `adb_setup` before ejecting.

## SystemUI crash after changing the launcher

Once ImmichFrame becomes the HOME activity, the stock ROM produces a repeating "System UI has stopped" dialog. The ROM ships a stripped SystemUI whose `StatusBar` is null, and keyguard occlusion throws a `NullPointerException` in `StatusBar.setOccluded`.

Disabling the package is the stable fix, and a photo frame has no use for a status bar:

```
adb shell locksettings set-disabled true
adb shell pm disable-user --user 0 com.android.systemui
adb shell settings put global hide_error_dialogs 1
```

After this, boot shows no dialog at all.

## MAC randomisation, so use a static IP

On Android 8.1 this frame randomises its Wi-Fi MAC at every boot, and there is no per-network setting to disable it. A DHCP reservation therefore cannot hold.

Configure a static address on the device instead, and verify it is free in the DHCP lease table and the ARP table. An address collision is deceptive: the frame reports "connected", ARP resolves to the other device, and both look healthy while nothing works.

## The web client is slow to start

Measured from app launch to the first image request: about **50 seconds**. This is CPU-bound JavaScript parsing on the RK3326, not the network — the server answers in 10–25 ms, images are 70–500 KB, and a healthy frame reports RSSI around −32 dBm at 58 Mbps.

That cost is paid once per boot. If you are changing server settings and restarting the app repeatedly, expect a minute of black screen each time.

## Appearance is server-side

The frame renders the ImmichFrame web client, so the clock's colour, size and position are set on the **server**, in `Settings.yml`:

- `PrimaryColor` drives every overlay text element at once — clock, the date beneath it, the photo date, descriptions. It defaults close to black, which looks harsh on a wall; a warm off-white reads much better.
- Quote your date formats. An unquoted `MM/dd/yyyy` parses as a YAML date, not a string: use `'MMMM d, yyyy'`.
- `Style: blur` produces no visible plate on server 1.0.40, so do not rely on it for contrast.

Position lives in `custom.css`, served at `/static/custom.css`. The container ships that file empty; bind-mount your own over it rather than editing inside the container, where the next image update erases it:

```yaml
volumes:
  - ./Config/custom.css:/app/wwwroot/static/custom.css:ro
```

Useful hooks: `#clock` (the block), `#clockdate`, `#clocktime`, `#photodate`. On a 15" 16:9 panel, 1/8 inch is about 18 px. CSS changes need no container restart; `Settings.yml` changes do.
