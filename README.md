# Frameo 159K → ImmichFrame

Turn a retail Frameo 159K photo frame into a display for your own Immich server.

The Frameo app is replaced as the launcher by [ImmichFrame](https://immichframe.dev), which renders a rotating album from Immich. The frame never talks to Frameo's cloud, and content is controlled entirely by which photos you put in the album.

This repository is a companion to [wesbos/photo-frame-dashboard](https://github.com/wesbos/photo-frame-dashboard), which carries the SD-card build tool this depends on. That tool was contributed by [@dusty-du](https://github.com/dusty-du) in [PR #312](https://github.com/wesbos/photo-frame-dashboard/pull/312), and the mechanism itself comes from [dusty-du/frameo-159k-jailbreak-builder](https://github.com/dusty-du/frameo-159k-jailbreak-builder). Read the upstream guide, [docs/frameo-159k.md](https://github.com/wesbos/photo-frame-dashboard/blob/main/docs/frameo-159k.md), first — it is the maintained path and this repo does not replace it.

What this repo adds is narrow: the two changes needed to make that tool work on **Frameo 1.33.3 (82110)**, plus a prebuilt card.

## Relationship to existing work

- **The mechanism is not ours.** The Frameo SD auto-run task and the APK-filename command injection come from `dusty-du/frameo-159k-jailbreak-builder`, via PR #312. This repo only carries the merged, MIT-licensed form of that tool plus two patches.
- **The shape of this deliverable is not ours either.** [@Simopich](https://github.com/Simopich) published [Simopich/frameo-159k-adb-tools](https://github.com/Simopich/frameo-159k-adb-tools) in November 2026: same route, guarded scripts, Windows builder, device report. That work is for firmware **80321**. If you are on 80321, use theirs.
- **What is different here.** Upstream's own guide says of its verified run: *"That unit already carried an authorized lab ADB baseline, so a clean, never-authorized device is not yet recorded."* A 159K on 82110 has no usable user baseline at all — `/data/misc/adb/adb_keys` holds only vendor `,QAAAA` entries — so upstream's two baseline guards reject it. The patches in `patches/` fix exactly that case, and `payload/adb_setup` is the tool with them applied.
- **Also see:** [issue #126](https://github.com/wesbos/photo-frame-dashboard/issues/126) — where these reports live, and where the maintainer asks people to prefer the reviewed path.

## Status: as-is, unsupported

This is a record of one successful conversion, published so that others can repeat it.

It is offered **as-is**. It is not maintained, there is no support, and issues and pull requests may go unanswered. The content was correct for the versions listed below; anything else is your own experiment. No upstream pull requests are planned. If you want to take it further, fork it.

## Tested

| Component | Version |
|---|---|
| Frame | Frameo 159K, RK3326, Android 8.1 |
| Frameo app | `v1.33.3`, versionCode `82110` |
| ImmichFrame Android | `v52` |
| ImmichFrame server | `1.0.40` |

Other Frameo models and firmware behave differently. See [docs/firmware-notes.md](docs/firmware-notes.md).

## Read this first

- **Your own device only.** This works because Frameo's updater passes an APK filename into a shell without quoting it. Run it on hardware you own. It is already described publicly in the upstream project.
- **Assume Frameo will fix this.** A future firmware release may close the hole. Verify your firmware before you start, and do not let the frame update afterwards (step 6 below).
- **No warranty.** The payload snapshots and self-verifies, and every change it makes is reversible, but you are responsible for the result.

## How it works, briefly

Frameo periodically processes `Frameo_utilities/frameo_utilities.config` from an inserted card. On `auto_run=action_update_version` it finds one APK in `Frameo_utilities/`, checks its version code, and runs:

```
chmod 777 '<path to the apk>'
```

The path is single-quoted and never escaped. So the APK's **filename** can close the quote and append a command:

```
x';sh${IFS}$(find${IFS}${ANDROID_DATA%data}storage${IFS}-maxdepth${IFS}2${IFS}-name${IFS}adb_setup);#.apk
```

That runs `adb_setup` from the card as root, which authorises your ADB key and turns on ADB over TCP port 5555, persistently. Nothing is flashed. Afterwards ADB answers over Wi-Fi.

## Quick start

### 1. Download the release card

Grab `card.zip` from [Releases](../../releases) and extract it into the root of a FAT32 microSD card (8–32 GB). You get `adb_setup`, `frameo_utilities.config` and the payload APK, already named correctly. Verify it against the published `card.zip.sha256`.

If no release is available, build the card yourself — see [Building the card yourself](#building-the-card-yourself).

### 2. Add your own key

The release deliberately ships **no** `adbkey`, because a key you did not generate is useless to you and a security hole if it were real. Create yours:

```
adb keygen adbkey
```

Copy `adbkey.pub` to the **root of the card** and rename it to `adbkey` (no extension, one line).

### 3. Run it

1. Power the frame up and let it settle.
2. Insert the card.
3. Wait 5–10 seconds. Do not pull the card early.
4. The screen shows **`APK successfully installed`** when the payload ran.

That message is Frameo echoing the exit status of the injected shell command, not the result of an APK installation. If you get **`1103 - Failed to install APK`** instead, the payload failed — see Troubleshooting.

5. Eject the card and read `result.txt` at its root. Success ends with `done`.

### 4. Connect

```
adb connect <frame-ip>:5555
adb devices -l
```

A line ending in `device` means you are in. It survives reboots: `persist.adb.tcp.port=5555`.

### 5. Install ImmichFrame

```
adb install -r ImmichFrame_v52.apk
adb shell cmd package set-home-activity com.immichframe.immichframe/.MainActivity
```

Open its settings — **swipe down from the top edge**, not up — and set the server URL to your ImmichFrame server:

```
http://<immich-frame-server>:8080
```

Not `:2283` (that is Immich) and no API key. The Android app is a thin client. Or skip the glass:

```
adb shell am start -n com.immichframe.immichframe/.SettingsActivity
adb shell input keyevent 4          # back to the photos
```

### 6. Stop the crash dialog and pin the firmware

On this ROM the stripped SystemUI has a null `StatusBar`, so keyguard occlusion throws and you get "System UI has stopped" repeatedly. A photo frame does not need a status bar:

```
adb shell locksettings set-disabled true
adb shell pm disable-user --user 0 com.android.systemui
adb shell settings put global hide_error_dialogs 1

adb shell pm disable-user --user 0 com.muxintu.app.mxota
adb shell settings put global ota_disable_automatic_update 1
adb reboot
```

## Building the card yourself

Only needed if you are on a firmware version that needs a different version code, or you would rather build than trust a release.

Requires Python 3 and the Android SDK (platform `android-34`, build-tools, a JDK for `keytool`).

```bash
git clone https://github.com/wesbos/photo-frame-dashboard
cd photo-frame-dashboard/scripts/frameo-adb-setup

# apply the two patches from this repo (they fix vendor-only adb_keys)
git apply /path/to/this/repo/patches/0001-empty-baseline-classify-from-clean-keys.patch
git apply /path/to/this/repo/patches/0002-empty-gate-compare-against-raw-snapshot.patch

python3 build.py \
  --adb-pubkey ~/.android/adbkey.pub \
  --android-sdk "$ANDROID_HOME" \
  --installed-version-code 82110 \
  --version-code 82111 \
  --out out
```

Or use the helper, which lays out a mounted card for you:

```bash
./tools/build-card.sh /media/$USER/FRAMECARD ~/.android/adbkey.pub out/sd/Frameo_utilities/*.apk
```

```powershell
.\tools\build-card.ps1 -Card E:\ -PubKey $HOME\.android\adbkey.pub -Apk .\out\sd\Frameo_utilities\<payload>.apk
```

Either way, wipe the card first. `adb_setup` must be at the **root**, not in a subfolder — the payload finds itself with `find /storage -maxdepth 2 -name adb_setup`, which takes the first match it finds.

## The two patches

`patches/` contains the changes we needed for 1.33.3. They are **not** proposed upstream; this repo does not track the upstream project. Apply them locally, or skip them entirely by using `payload/adb_setup`, which already has them applied.

**0001 — classify the baseline from the cleaned key file.** `/data/misc/adb/adb_keys` on this firmware contains only vendor entries beginning `,QAAAA`. The tool strips those as malformed, leaving an empty user set, but then judged the baseline from the *raw* file and declared the (empty) snapshot invalid. Switching the test to the cleaned file fixes it, and the error message now prints both line counts.

**0002 — compare against the snapshot, not for zero length.** The `empty)` branch required the live key file to be zero-length before replacing it, which a vendor-key file never is. It now compares against the byte-exact snapshot it took at the start, falling back to the old test when the snapshot really is empty. Comparing to a snapshot is a stronger concurrency guard anyway.

One consequence to know: with an empty baseline, a rollback writes a zero-length `adb_keys` rather than restoring the vendor lines. `adbd` cannot use those lines and the Frameo app is unaffected, so this is safe — just do not be surprised by it.

## Troubleshooting

| Symptom | Cause | Fix |
|---|---|---|
| Nothing happens on insert | Card not FAT32, or files not at the root | Reformat, copy to root, confirm `adb_setup` is at the top level |
| `1103 - Failed to install APK` | The payload exited non-zero | Read `result.txt`; the `ERROR:` line names the guard that stopped it |
| `ERROR: invalid current key snapshot` | Vendor-only `adb_keys` | Patch 0001 |
| `ERROR: empty key baseline changed before replacement` | Same, second guard | Patch 0002 |
| Payload ran but `adb` says `unauthorized` | The `adbkey` on the card is not the public half of your private key | Rebuild the card with your own `adbkey.pub` |
| `adb connect` times out | Wrong address, or the frame is offline | Check the address on the frame's Wi-Fi screen |
| Boots into the Frameo app | Launcher default lost | `adb shell cmd package set-home-activity com.immichframe.immichframe/.MainActivity` |
| A "Use ImmichFrame / Frameo" chooser appears | A slow upward swipe is read as the HOME gesture and two apps claim to be the launcher | Pick ImmichFrame → Always |
| Display black for about a minute after a restart | The web client takes ~50 s to start on this CPU | Wait. Not a fault |

Two traps that produce false conclusions:

- **`ip route show` is not the whole routing table.** Android keeps the default route in a per-network table, so the main table shows only the on-link prefix. Do not conclude there is no route.
- **`ping` proves nothing** when ICMP is blocked between VLANs. Use the firewall's state table, or just see whether photos load.

## Network notes

ADB over TCP is root access over the network, so treat the frame as untrusted. Put it on an isolated VLAN that cannot route to your main LAN, and open only what it needs:

| Action | From | To | Port |
|---|---|---|---|
| pass | IoT subnet | your ImmichFrame server | 8080 |
| block | IoT subnet | RFC1918 | any |
| pass | one management host | the frame | 5555 |

The pass rule must sit **above** the block. On OPNsense, pass rules added through the API append to the end of the list, where they never match — move it up and verify the live order.

Set the address as a static IP **on the device**, not a DHCP reservation: this frame randomises its Wi-Fi MAC at every boot on Android 8.1 and there is no per-network setting to stop it. Check the address is free in the DHCP lease table before assigning it, not with `ping`.

## Reverting

```sh
adb shell setprop persist.adb.tcp.port ''
adb shell cmd package set-home-activity net.frameo.frame/.core.MainApplication
adb shell settings put global hide_error_dialogs 0
adb shell locksettings set-disabled false
adb shell pm enable com.android.systemui
adb shell pm enable com.muxintu.app.mxota
adb shell settings put global ota_disable_automatic_update 0
```

The payload leaves `adb_keys.before` and `adb_keys.before.state` on the card so you can restore the original key file.

## Credits and licence

- **SD build tool, payload framework, verifier:** [wesbos/photo-frame-dashboard](https://github.com/wesbos/photo-frame-dashboard), MIT. Written and contributed by [@dusty-du](https://github.com/dusty-du) in [PR #312](https://github.com/wesbos/photo-frame-dashboard/pull/312). `payload/adb_setup` is that project's script with the two patches applied, kept byte-identical to the artifact that was tested.
- **The original mechanism:** [dusty-du/frameo-159k-jailbreak-builder](https://github.com/dusty-du/frameo-159k-jailbreak-builder), which documents the Frameo SD auto-run and APK-filename command injection. That repository carries no licence, so no code was copied from it here — the code we ship comes from the merged MIT version above.
- **Prior art for this exact deliverable:** [Simopich/frameo-159k-adb-tools](https://github.com/Simopich/frameo-159k-adb-tools) (firmware 80321), and the report in [issue #126](https://github.com/wesbos/photo-frame-dashboard/issues/126#issuecomment-6556703178). That repository also carries no licence; nothing was copied from it.
- **ImmichFrame:** [immichframe.dev](https://immichframe.dev), AGPL-3.0. **Immich:** [immich.app](https://immich.app).

This repository is MIT licensed. See [LICENSE](LICENSE). Not affiliated with Frameo, Immich, ImmichFrame, or the projects above.
