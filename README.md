# Hot Macropad

Hot Macropad is a user-level macropad daemon for Linux.
It listens to input events from a macropad device and executes user-defined scripts per key, with optional page switching.

---

## Installation

### Install via Deb Package

Install the downloaded `.deb` package:

```
sudo dpkg -i hot-macropad_x.x.x_all.deb
```

If dependency errors occur:

```
sudo apt -f install
```

This will:

* Install the `hot-macropad` script to `/usr/bin/hot-macropad`
* Install the `hot-macropad-config` editor to `/usr/bin/hot-macropad-config`
* Install the systemd **user** unit template

---

### Manual Installation (from Source)

Clone the repository:

```
git clone https://github.com/nejdetckenobi/hot_macropad.git
cd hot_macropad
```

Install the dependencies and the scripts. The service expects `hot-macropad` in
`/usr/bin`:

```
sudo apt install evtest whiptail
sudo install -m 755 hot-macropad hot-macropad-config /usr/bin/
```

Install the systemd user unit file:

```
mkdir -p ~/.config/systemd/user
cp hot-macropad@.service ~/.config/systemd/user/
systemctl --user daemon-reload
```

---

## Adding a Macropad

The `hot-macropad-config` editor sets up everything a macropad needs. Use the
arrow keys and Tab to move, Enter to choose and Esc to go back. Questions start
on **No**, so move to **Yes** to continue.

### 1. Get Access to Input Devices

Your user has to be in the `input` group. Check it with:

```
id -nG
```

If `input` is not listed, add yourself, then log out and log in again:

```
sudo usermod -aG input "$USER"
```

> Note: Programs run by members of this group can read all input devices,
> including your main keyboard.

### 2. Add the Device

Plug in the macropad and start the editor as your normal user, without `sudo`:

```
hot-macropad-config
```

1. Choose `add`.
2. Choose your macropad from the list.
3. Confirm that this is the macropad. **All keys of the chosen device stop
   working as a normal keyboard**, so never choose your main keyboard.
4. Type a short name, for example `editing`. Use only `a-z`, `0-9` and `_`.
5. Check the udev rule and confirm it. Enter your password if `sudo` asks for it.

The editor shows `"editing" is running.` when the macropad is ready. From now on
its service starts when you plug it in and stops when you unplug it.

Not sure which entry is your macropad? Close the editor, unplug the macropad and
open the list again. The entry that is missing is the one you need.

Some macropads show up as several devices. Volume knobs, for example, are often
a separate "Consumer Control" device. Repeat the steps for it with another name;
it gets its own service and config directory.

### 3. Assign a Key

1. Choose `pages`, then `device:editing`, then the `default` page.
2. Choose `press` and press a key on the macropad within 15 seconds.
3. Choose `edit`. The script opens in `$VISUAL` or `$EDITOR`. For example:

   ```
   #!/usr/bin/env bash
   notify-send "Hot Macropad" "It works"
   ```

4. Save the script, close the editor and press the key again.

The script runs when the key is released. `sync` and `lock` in the same menu
switch the options described in
[Writing a Key Script](#writing-a-key-script-example).

### If Something Does Not Work

* See what the service does while you press keys:

  ```
  journalctl --user -u hot-macropad@dev-input-macropad_editing.service -f
  ```

* To undo the setup, choose `manage`, the device and `remove`. Your scripts are
  kept, and you can add the device again with the same name.

---

## Config Directory Structure

Default config directory:

```
~/.config/hot_macropad/
```

Example layout:

```
~/.config/hot_macropad/
 ├─ default/
 │   ├─ KEY_A.sh
 │   ├─ KEY_A.config
 │   ├─ KEY_B.sh
 │   └─ KEY_F13.sh
 ├─ page1/
 └─ page2/
```

Create the default page:

```
mkdir -p ~/.config/hot_macropad/default
```

Rules:

* One script per key
* Script name must match the key code (e.g. `KEY_A.sh`)
* Scripts must be executable
* Optional per-key settings go in a file with the same key name and a `.config`
  suffix (e.g. `KEY_A.config`), with one option per line

---

## Command-line Usage

```
hot-macropad DEVICE [default_page] [config_dir]
```

* `DEVICE` is an absolute input device path, a path-based systemd instance, or
  a device name under `/dev/input/by-id/`.
* `default_page` is optional and defaults to `default`.
* `config_dir` is optional and defaults to
  `$XDG_CONFIG_HOME/hot_macropad`, or `~/.config/hot_macropad` when
  `XDG_CONFIG_HOME` is not set.

To start another macropad with a different configuration directory:

```
hot-macropad usb-ANOTHER-DEVICE-event-kbd default ~/.config/streaming_macropad
```

---

## systemd Usage After Installation

### What the Editor Sets Up

[Adding a Macropad](#adding-a-macropad) shows how to use `hot-macropad-config`.
For a device named `editing` it uses:

* `/etc/udev/rules.d/99-hot-macropad-editing.rules`
* `/dev/input/macropad_editing`
* `hot-macropad@dev-input-macropad_editing.service`
* `~/.config/hot_macropad/editing/`

`sudo` is used only for the udev steps. Services that were set up by hand are not
listed in the editor and not changed, except that running services restart after
a page is deleted.

Devices added with version 0.4.0 do not follow plugging and unplugging yet.
Remove them in the editor and add them again with the same name; their scripts
are kept.

The sections below describe how to set up a service without the editor.

### Recommended Method (by-id)

List available input devices:

```
ls /dev/input/by-id/
```

Example device name:

```
usb-MYINPUTDEVICE-event-kbd
```

Enable and start the service (the plain instance name is retained for
compatibility with `/dev/input/by-id/` entries):

```
systemctl --user enable hot-macropad@usb-MYINPUTDEVICE-event-kbd.service
systemctl --user start  hot-macropad@usb-MYINPUTDEVICE-event-kbd.service
```

View logs:

```
journalctl --user -u hot-macropad@usb-MYINPUTDEVICE-event-kbd.service -f
```

### Use a Different Config Directory with systemd

Create an instance-specific override:

```
systemctl --user edit hot-macropad@usb-MYINPUTDEVICE-event-kbd.service
```

Add:

```ini
[Service]
ExecStart=
ExecStart=/usr/bin/hot-macropad %i default %h/.config/streaming_macropad
```

Then restart that instance:

```
systemctl --user daemon-reload
systemctl --user restart hot-macropad@usb-MYINPUTDEVICE-event-kbd.service
```

Each device instance can use its own config directory this way. The empty
`ExecStart=` line is required to clear the command inherited from the unit
template.

---

## Writing a Key Script (Example)

Example: show a desktop notification when `KEY_A` is released.

File:

```
~/.config/hot_macropad/default/KEY_A.sh
```

Contents:

```
#!/usr/bin/env bash
notify-send "Hot Macropad" "KEY_A pressed"
```

Make it executable:

```
chmod +x ~/.config/hot_macropad/default/KEY_A.sh
```

To run this script synchronously and allow it to run while the screen is locked,
create `~/.config/hot_macropad/default/KEY_A.config` with:

```
sync
lock-insensitive
```

Supported options:

* `sync`: wait for the script to finish and process its output. Only synchronous
  scripts can switch pages with `PAGE=...`.
* `lock-insensitive`: allow the script to run while the screen is locked.

If the config file does not exist, the script runs asynchronously and is
skipped while the screen is locked.

---

## Devices Without a by-id Entry

Some devices may not appear under `/dev/input/by-id/`
(common with certain Bluetooth or virtual devices).

Because `eventX` numbers may change between reboots, create a persistent,
uniquely named device alias with a udev rule instead of relying on a specific
`eventX` path. Use a different alias for every macropad.

### Create a Persistent udev Alias

First, identify the current event device and inspect its attributes:

```
udevadm info --attribute-walk --name=/dev/input/event12
```

Find attributes that uniquely identify the device, such as `id/vendor` and
`id/product`. Then create `/etc/udev/rules.d/99-hot-macropad.rules`. In this
example, `editing-pad` is the custom name chosen for the device:

```udev
SUBSYSTEM=="input", KERNEL=="event*", ATTRS{id/vendor}=="1234", ATTRS{id/product}=="5678", ENV{ID_INPUT_KEYBOARD}=="1", SYMLINK+="input/editing-pad"
```

Replace `1234` and `5678` with the values reported for your device. If more
than one connected device has the same vendor and product IDs, add its serial
number to the same rule to distinguish it. The serial number is the `uniq`
attribute, because udev requires all `ATTRS` in one rule to come from the same
parent device:

```udev
SUBSYSTEM=="input", KERNEL=="event*", ATTRS{id/vendor}=="1234", ATTRS{id/product}=="5678", ATTRS{uniq}=="DEVICE_SERIAL_NUMBER", ENV{ID_INPUT_KEYBOARD}=="1", SYMLINK+="input/editing-pad"
```

Additional devices can have their own rules and names, for example
`input/streaming-pad`.

Reload the rules and reconnect the device:

```
sudo udevadm control --reload-rules
sudo udevadm trigger
```

Verify that the alias exists:

```
ls -l /dev/input/editing-pad
```

### Use the Alias in the Service

Convert the full alias path to a systemd instance name:

```
systemd-escape --path /dev/input/editing-pad
```

This prints `dev-input-editing\x2dpad`. Use that value to enable and start the
service:

```bash
systemctl --user enable --now 'hot-macropad@dev-input-editing\x2dpad.service'
```

Repeat these steps with a unique alias and service instance for each device.

### Direct eventX Fallback

For temporary use or troubleshooting, an `eventX` path can also be converted
to a service instance:

```
systemd-escape --path /dev/input/event12
systemctl --user start hot-macropad@dev-input-event12.service
```

> Note: `eventX` numbers may change between reboots.
> Prefer `/dev/input/by-id/` or a persistent udev alias for normal use.


## Versioning
Git tags and Debian package versions are identical.
Every released .deb corresponds to a Git tag with the exact same version string.
