# Hot Macropad

Turn any spare keyboard or macropad into a set of shortcut keys on Linux. Each
key runs a script of yours.

* **Any script**: a key can run anything you can start from a shell.
* **Pages**: give the same keys different jobs and switch between them.
* **Several devices**: every macropad has its own keys and pages.
* **Plug and play**: a macropad starts working when you plug it in.

Hot Macropad runs as your normal user, in a systemd user service.

## Contents

* [Installation](#installation)
* [Getting Started](#getting-started)
* [Key Scripts](#key-scripts)
* [Pages](#pages)
* [Managing Devices](#managing-devices)
* [Troubleshooting](#troubleshooting)
* [Manual Setup](#manual-setup)
* [Development](#development)

## Installation

### Debian and Ubuntu

Download the `.deb` file from the
[releases page](https://github.com/nejdetckenobi/hot_macropad/releases) and
install it:

```bash
sudo apt install ./hot-macropad_x.x.x_all.deb
```

### From Source

You need systemd, `evtest` and `whiptail`. `zenity` is needed only for the
graphical editor.

```bash
git clone https://github.com/nejdetckenobi/hot_macropad.git
cd hot_macropad
sudo install -m 755 hot-macropad hot-macropad-config hot-macropad-config-gui /usr/bin/
mkdir -p ~/.config/systemd/user
cp hot-macropad@.service ~/.config/systemd/user/
systemctl --user daemon-reload
```

## Getting Started

### 1. Get Access to Input Devices

Your user has to be in the `input` group:

```bash
sudo usermod -aG input "$USER"
```

Log out and log in again. `id -nG` should now list `input`.

> Programs run by members of this group can read all input devices, including
> your main keyboard.

### 2. Add Your Macropad

Plug in the macropad and start the editor, without `sudo`:

```bash
hot-macropad-config
```

Move with the arrow keys and Tab, choose with Enter and go back with Esc.

If you prefer windows over the terminal, run `hot-macropad-config-gui` instead. It
has the same menus and needs `zenity`.

1. Choose `add`, then your macropad.
2. Confirm that it is the macropad. **All its keys stop working as a normal
   keyboard, so never choose your main keyboard.**
3. Type a short name, for example `editing`.
4. Check the udev rule and confirm it. It gives the macropad a fixed name, and
   writing it needs your `sudo` password.

When you see `"editing" is running.`, the macropad is ready.

**Which entry is my macropad?** Unplug it and open the list again. The entry that
is missing is the one you need.

**My macropad has a volume knob.** Knobs are often listed as a separate "Consumer
Control" device. Add it the same way, with another name.

### 3. Assign a Key

1. In the editor, choose `pages`, then `device:editing`, then `default`.
2. Choose `press` and press a key on the macropad.
3. Choose `edit` and write a script:

   ```bash
   #!/usr/bin/env bash
   notify-send "Hot Macropad" "It works"
   ```

4. Save it, close your text editor and press the key again.

The terminal editor uses `$VISUAL` or `$EDITOR` to open scripts.
`hot-macropad-config-gui` opens them in its own simple text window: OK saves,
Cancel discards.

## Key Scripts

You can also manage scripts without the editor. They are plain files:

```
~/.config/hot_macropad/
└─ editing/              the device
   ├─ default/           the page that is active at start
   │  ├─ KEY_A.sh
   │  ├─ KEY_A.config    options for KEY_A (optional)
   │  └─ KEY_F13.sh
   └─ video/             another page
      └─ KEY_A.sh
```

* A script is named after its key and must be executable.
* It runs when the key is **released**.
* Changes work right away. You do not have to restart anything.

### Options

By default, a script runs in the background and does not run while the screen is
locked. Change this with `sync` and `lock` in the editor, or write one option per
line in the `.config` file of the key:

| Option             | Effect                                                              |
|--------------------|---------------------------------------------------------------------|
| `sync`             | Wait until the script ends. The script can [switch pages](#pages).  |
| `lock-insensitive` | Also run the script while the screen is locked.                     |

While a `sync` script runs, other keys wait.

## Pages

A page is a set of key scripts. Only one page is active at a time, and a macropad
always starts on `default`.

To switch pages, give a key the `sync` option and let its script print `PAGE=`
and the name of the page:

```bash
#!/usr/bin/env bash
echo "PAGE=video"
```

This must be the only output of the script, including error messages. Remember to
add a key on the new page that leads back to `default`.

Create and delete pages in the editor, under `pages`. Deleting a page restarts all
running Hot Macropad services, so every macropad goes back to its start page.

## Managing Devices

In the editor, choose `manage` and a device:

* `stop` keeps the device but stops its service until you choose `start`.
* `remove` deletes the service and the udev rule. Your scripts are kept, and you
  can add the device again with the same name.

The service follows the device: it starts when you plug it in, or when you log
in with it already plugged in, and stops when you unplug it.

> Devices added with version 0.4.0 do not do this yet. Remove them and add them
> again with the same name.

The editor lists only the devices it added. For a device named `editing`, it uses:

| What            | Where                                               |
|-----------------|-----------------------------------------------------|
| Scripts         | `~/.config/hot_macropad/editing/`                   |
| Service         | `hot-macropad@dev-input-macropad_editing.service`   |
| Device name     | `/dev/input/macropad_editing`                       |
| udev rule       | `/etc/udev/rules.d/99-hot-macropad-editing.rules`   |

## Troubleshooting

Watch the log while you press a key:

```bash
journalctl --user -u hot-macropad@dev-input-macropad_editing.service -f
```

| Log                                  | Meaning                                                     |
|--------------------------------------|-------------------------------------------------------------|
| `[RUN] default/KEY_A`                | The script was started.                                     |
| `[WARN] ... script not found`        | The active page has no script for this key.                 |
| `[WARN] ... is not executable`       | Run `chmod +x` on the script.                               |
| `[SKIP] ... (screen locked)`         | Add the `lock-insensitive` option to run it anyway.         |
| `[ERROR] ... exited with status 1`   | A `sync` script failed. Its output is in the log.           |
| `[PAGE] requested page not found`    | The script asked for a page that does not exist.            |
| Nothing                              | The key may belong to another device, such as a knob.       |

If the editor says that the device is not readable, check the
[`input` group](#1-get-access-to-input-devices).

## Manual Setup

You do not need this section if you use the editor.

### Run the Daemon Directly

```
hot-macropad DEVICE [default_page] [config_dir]
```

* `DEVICE` is an absolute path or a name from `/dev/input/by-id/`.
* `default_page` is the page that is active at start. It defaults to `default`.
* `config_dir` holds the pages. It defaults to `~/.config/hot_macropad`, or
  `$XDG_CONFIG_HOME/hot_macropad` if that variable is set.

### Run It as a Service

If your device has an entry in `/dev/input/by-id/`, use its name. This service
uses the pages directly in `~/.config/hot_macropad/`:

```bash
mkdir -p ~/.config/hot_macropad/default
systemctl --user enable --now hot-macropad@usb-MYDEVICE-event-kbd.service
```

To use another config directory, run
`systemctl --user edit hot-macropad@usb-MYDEVICE-event-kbd.service` and add the
lines below. The empty `ExecStart=` is required.

```ini
[Service]
ExecStart=
ExecStart=/usr/bin/hot-macropad %i default %h/.config/streaming_macropad
```

Then restart the service.

### Devices Without a by-id Entry

Bluetooth devices often have no entry there, and `eventX` numbers can change
after a reboot. Give the device a fixed name with a udev rule.

1. Find its vendor ID, product ID and name:

   ```bash
   udevadm info --attribute-walk --name=/dev/input/event12
   ```

2. Create `/etc/udev/rules.d/99-my-macropad.rules`:

   ```udev
   SUBSYSTEM=="input", KERNEL=="event*", ENV{ID_INPUT_KEYBOARD}=="1", ATTRS{id/vendor}=="1234", ATTRS{id/product}=="5678", ATTRS{name}=="My Macropad", SYMLINK+="input/my_macropad"
   ```

   If you have two identical devices, also match their serial number with
   `ATTRS{uniq}`.

3. Load the rule and start the service:

   ```bash
   sudo udevadm control --reload
   sudo udevadm trigger
   systemctl --user enable --now hot-macropad@dev-input-my_macropad.service
   ```

The service name is the device path as printed by
`systemd-escape --path /dev/input/my_macropad`.

## Development

Run the checks before you send a change. The tests need no device and no root
access:

```bash
shellcheck hot-macropad hot-macropad-config hot-macropad-config-gui tests/*.sh
bash tests/test_config_dir.sh
bash tests/test_config_editor.sh
bash tests/test_config_gui.sh
```

The version is set in the `VERSION` file. Every release has a Git tag with exactly
the same version. See [CHANGELOG.md](CHANGELOG.md) for the changes and
[LICENSE](LICENSE) for the license.
