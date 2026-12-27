# rclone for the Omarchy bar

Mount, transfer and set up your cloud drives from the bar. Works with Google Drive,
OneDrive, Dropbox, Box, Zoho, S3, SFTP and more.

<img src="preview.png" alt="The rclone panel mid-transfer: a cloud and speed graph on top, then the bandwidth cap, a copy job, two files with speed and time left, and two drives with storage rings" width="440">

## Install

Needs Omarchy 4.x.

```bash
git clone https://github.com/davszp/omarchy-rclone ~/.config/omarchy/plugins/io.github.davidszp.omarchy-rclone
omarchy restart shell
```

Add the widget to your bar and click it. The panel sets up rclone and connects your
first drive.

## What it does

- **Mount a drive** with a switch, and have it come back after a reboot.
- **Copy, mirror or two-way sync** a folder, with a dry run first.
- **Watch transfers** with speed and progress, stop them, or cap the bandwidth.
- **See how full each drive is** from the ring around its icon.
- **Add a provider** without a terminal.

**Mounting is not syncing.** A mounted drive is a view of the cloud: files are fetched
when you open them and uploaded a few seconds after you save. For a real second copy,
use a transfer. It runs once, when you click it.

## Keys and settings

Arrows move, Enter runs. `r` refreshes, `c` checks each drive is reachable, `a` adds
Google Drive, `s` opens the settings (layout and animations).

How often it polls, in seconds, is set from a terminal:

```bash
omarchy bar set io.github.davidszp.omarchy-rclone refreshIntervalSec 30   # idle
omarchy bar set io.github.davidszp.omarchy-rclone activeIntervalSec 2     # transferring
```

## Uninstall

Click **Unmount all** in the panel first: it warns you about unfinished uploads. Then:

```bash
systemctl --user disable --now rclone-rcd.service
rm ~/.config/systemd/user/rclone-rcd.service
systemctl --user daemon-reload
rm -f ~/.config/rclone/rcd.env ~/.config/rclone/omarchy-*
omarchy plugin remove io.github.davidszp.omarchy-rclone
```

Your remotes stay in `~/.config/rclone/rclone.conf`, and your cloud files are not touched.

## Development

`./check --no-panel` runs the tests; `./check` also drives the live panel on your
desktop. Read [NOTES.md](NOTES.md) before changing anything.

## Credits

[nixfred](https://github.com/nixfred): the panel's design, and recovering a drive whose
daemon died. [fliptbit](https://github.com/fliptbit): the log warnings fix.

MIT, see [LICENSE](LICENSE).
