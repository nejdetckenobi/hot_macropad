# TODO

Planned for `hot-macropad-config`:

- [ ] Key scripts: pick a key by pressing it, open its script in an editor, and
      toggle `sync` and `lock-insensitive`.
- [ ] Separate "Consumer Control" devices, such as volume knobs. They do not have
      `ID_INPUT_KEYBOARD`, so both the device list and the udev rule must change.
- [ ] Start the service through udev when the device is plugged in and stop it
      when it is unplugged. Today it retries every 3 seconds while the device is
      missing.
