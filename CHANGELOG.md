# Changelog

## 0.6.1 - 2026-12-14

- Fixed services of devices added with the editor not starting at login when the
  device was already plugged in.

## 0.6.0 - 2026-12-14

- Added `hot-macropad-config-gui`, the same editor with `zenity` dialogs.

## 0.5.0 - 2026-12-13

- Added key script editing to `hot-macropad-config`: pick a key by pressing it,
  edit or delete its script, and switch its options.
- Added support for separate "Consumer Control" devices, such as volume knobs.
- Services of devices added with the editor now start when the device is plugged
  in and stop when it is unplugged. Devices added with 0.4.0 have to be removed
  and added again for this.

## 0.4.0 - 2026-12-13

- Added `hot-macropad-config`, an interactive editor that adds devices with a
  udev rule and their own config directory, manages them, and edits pages.
- Added `whiptail` as a package dependency.
- Fixed the documented `config_dir` argument, which was rejected.
- Fixed the udev examples in the README so they also match Bluetooth devices.

## 0.2.1 - 2026-07-19

- Added persistent, custom-named input device aliases.
- Added support for multiple macropads through path-based systemd instances.
- Preserved compatibility with existing `/dev/input/by-id/` service instances.
- Propagated `evtest` failures so systemd can restart disconnected devices.
- Moved Debian package assembly into CI and made `VERSION` the version source.

## 0.1.0 - 2026-01-12

- Initial release.
