# Xiaomi MiTV-MOOQ0 (codename croods)

Two sets done on 2026-11-19, both with CleanYourTV's `examples/xiaomi-mitv-mooq0/debloat.txt`:

| Firmware | Android TV | Notes |
|---|---|---|
| `RTM4.220307.164.8835` | 11 | 1.7 GB RAM, `armeabi-v7a` |
| `QTG3.200305.006.5135` | 10 | Also has `com.duokan.factorytest` (claims Home at priority 0), `leanbacklauncher` (+ recommendations), `bugreportsender` and `floatingframe`, all in the list. Ships with the system in English |

## The remote

| Button | Kernel key | Android keycode | Who answers it | What the theme does |
|---|---|---|---|---|
| Mi (the remote has no separate Home) | `KEY_WWW` | 192 (`KEYCODE_BUTTON_5`) | Global key → `com.xiaomi.android.tvsetup.partnercustomizer` `GlobalKeyReceiver` | `"app_keys": ["192:home"]` |
| Input | `KEY_RECORD` | 130 (`KEYCODE_MEDIA_RECORD`) | The stock launcher only | `"input_key_keycodes": [130]`, `"handle_view_inputs": true` |
| Mic, YouTube, Netflix, Prime | | | Their own receivers | Nothing needed: they keep working |

What `GlobalKeyReceiver` does with 192, read from its dex: Mi TV+ if enabled and in a Mi TV+ region;
else PatchWall if `Settings.Global patchwall_enable` is `"true"` and PatchWall is enabled; else Live
TV (`com.mediatek.wwtv.tvcenter`), by explicit component. So with PatchWall disabled and no key
helper, Mi opens Live TV, and on a set with no tuned channels Back and the arrows do nothing there:
the TV is stuck. The key helper is not optional on this model.

## The key helper and volume

| Firmware | Volume held, helper on | D-pad seek in SmartTube, helper on |
|---|---|---|
| Android 11 (`8835`) | One step per press: the repeat is dropped. Comes back with the helper off | Works (`key_filter` only) |
| Android 10 (`5135`) | Repeats normally | Works (`key_filter` only) |

- **Don't use `consume_volume_keys` on this model.** Tried on the Android 10 set: Left/Right stopped
  seeking in SmartTube's player; dropping the key brought them back.
- Android 11 lives with one volume step per press for now. Untried there: `volume_pauses_filter`
  (made for the MOEU0, a Xiaomi). Test it alone, then check SmartTube seeking before keeping it.
- The trade is worth it: without the helper, Mi traps the TV in Live TV (above).

## Memory

Both sets are `ro.config.low_ram=true` with ~1.7-1.8 GB. Storage is not a problem (2.7 of 11 GB).

- Android 10 (`5135`), 2026-12-08: freezes with no sound, mostly on Live TV and on SmartTube after a
  long pause; only unplugging helped. In the first three minutes after power-on, lmkd killed 104
  processes, some again and again (SmartTube 4, Spotify 3, Netflix 3, NordVPN 2), a few at adj 250.
  Spotify off and NordVPN kept from starting by itself (`choices.md`).
- Android 11 (`8835`): 2 kills in the same window.

### The dialserver leak (Android 10), found and fixed 2026-12-15

The cause of the freezes. `dialserver` (`/mnt/vendor/3rd/dialserver`, the DIAL server for casting,
started by the root `app_man`) runs under a uid fixed in the firmware: **10098** on `5135` (19998 on
`8835`). Installing the launcher in November gave `com.gathin.tvhome` that same uid, the lowest free
one then. The launcher has no `INTERNET` permission, so `dialserver` had no network either: it kept
retrying and grew ~9 MB a minute from boot (~480 MB after 53 minutes, swap full), until the TV froze.

- Check: `ps -A -o USER,RSS,NAME | grep dialserver` and `cmd package list packages -U | grep uid:10098`.
  If any app owns 10098, `dialserver` leaks; with 10098 unowned it stays at ~2-4 MB.
- Fix: pull the launcher's APK (`pm path com.gathin.tvhome`), uninstall it, install it again (it got
  10099), then redo what the uninstall wiped: `pm grant ... ACCESS_FINE_LOCATION`,
  `cmd package set-home-activity com.gathin.tvhome/.MainActivity`, the `InputKeyService`
  accessibility setting, `screensaver_components` (ClockDream) and `tools/theme.sh`. Re-enable
  `com.google.android.tvlauncher` first as a fallback Home, and disable it again after.
- Upgrades (`install -r`) keep the uid. A factory reset, or the launcher installed before other apps,
  can land it on 10098 again: check after any fresh install, on a new MOOQ0 too.
- The shell can't kill `dialserver` ("Operation not permitted"), and `am force-stop` of the launcher
  doesn't stop it (but does turn off `InputKeyService`: set it again).
- Ruled out on the way: the launcher's code (still leaked with the Google launcher as Home), Netflix.

### Firmware

The living-room set is an L55M6-6AEU (Mi TV P1 55, EU), on `5135` with the 2022-08-05 patch. Xiaomi
support said (2026-12) there is no newer firmware and no fix. The Android 11 files online are for the
L55M6-6ARG, another region: don't flash them, there is no 6AEU image to go back to.

Also off on that set to save memory: `com.google.android.katniss` (voice search),
`com.xiaomi.android.tvsetup.partnercustomizer`, `com.xiaomi.mitv.updateservice`.
- The load average sits near 60 while the CPU is idle: MStar driver threads in D state, not a sign of anything.
- The logcat buffer is 1 MiB, too small to keep a freeze: `logcat -G 16M` (lost at reboot), and next
  time don't unplug, connect first.
- No recents screen (`KEYCODE_APP_SWITCH` does nothing): leave apps with Back, which closes most of them.

## Other

- `com.google.android.tungsten.setupwraith` owns the saved Wi-Fi network on both sets: never disable
  it (the TV drops off Wi-Fi and ADB).
- Keep "Automatic date & time" on (`settings get global auto_time` = 1). It was found off on the
  Android 10 set (2026-12-15), with the clock back at the build date (2022-09-06) after a power-off:
  HTTPS checks failed on the "not yet valid" certificates, Android marked the Wi-Fi
  `NO_INTERNET_PERMANENT` and stopped joining it at boot, and Netflix wouldn't open. After
  `settings put global auto_time 1` the clock synced at once; connecting to the network once by hand
  in Settings clears the mark (the shell can't).
- Package changes made just before `adb reboot` were lost twice on the Android 10 set: wait a minute
  (or `sync`) before rebooting.
- The ADB relay (`make tv-living` / `make tv-dormitorio`) dies when the TV reboots: start it again.
- After a reboot the TV asked again for the USB debugging authorisation on the first set: tick
  "Always allow from this computer", or every reboot means another prompt.
