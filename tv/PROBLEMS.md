# Problems

TV-side problems found and fixed, newest last: what it looked like, the cause, and the check that
catches it next time. Mac-side problems are in `LEARNINGS.md`; the full detail lives in the model's
`devices/` file. Add to it when something new comes up.

## The TV freezes after an hour, with no sound (MOOQ0, Android 10)

Looked like low memory: slow, then frozen, and only unplugging helped. Cause: the firmware's
`dialserver` runs under a fixed uid (10098), and the launcher took that uid when it was installed.
The launcher has no `INTERNET` permission, so neither had `dialserver`: it retried forever and
leaked ~9 MB a minute. Fixed by reinstalling the launcher onto another uid (`devices/xiaomi-mitv-mooq0.md`,
"The dialserver leak").

**Check on every TV after installing apps:** list the native processes running under app uids
(`ps -A -o USER,RSS,NAME | grep u0_a`, then look for names with no package, like `dialserver`) and
make sure no installed app owns that uid (`cmd package list packages -U`). A native daemon that
shares an app's uid gets that app's permissions. On a MOOQ0, `dialserver` should stay at a few MB.

## No Wi-Fi after power-on, Netflix won't open (MOOQ0, Android 10)

"Automatic date & time" was off, and after a power-off the clock went back to the build date (2022).
HTTPS checks failed on certificates "not yet valid", so Android marked the Wi-Fi
`NO_INTERNET_PERMANENT` and stopped joining it. Fix: `settings put global auto_time 1`, then connect
to the network once by hand in Settings.

**Check:** `settings get global auto_time` is 1 and `date` is today, on every TV.

## Changes gone after a reboot (MOOQ0, Android 10)

`pm enable`/`disable-user` run just before `adb reboot` were lost twice. Wait a minute (or `sync`)
before rebooting, and check the change after.

## The remote's buttons stop working after a force-stop

`am force-stop com.gathin.tvhome` also unbinds the launcher's `InputKeyService` and clears
`enabled_accessibility_services`. Set it again
(`settings put secure enabled_accessibility_services com.gathin.tvhome/.InputKeyService`) and press
Home so it binds. Same after reinstalling the launcher.
