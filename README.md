# rclone for the Omarchy bar

Your cloud drives in the bar: what's transferring, what's mounted, how much
space is left — and adding a new provider without opening a terminal.

Built for my own machine and verified against live Google Drive, Box, OneDrive,
Dropbox and Zoho accounts on Omarchy 4.0 / rclone 1.75; the automated tests pass on
1.76. If you use OneDrive for Business or SharePoint, rclone says you need 1.76 or
newer before April 1, 2027.

<img src="preview.png" alt="The rclone panel mid-transfer: a cloud and speed graph on top, then the bandwidth cap, a copy job, two files with speed and time left, and two drives with storage rings" width="440">

## Install

```bash
git clone https://github.com/davszp/omarchy-rclone ~/.config/omarchy/plugins/io.github.davidszp.omarchy-rclone
omarchy restart shell
```

Add the widget to your bar, click it, and follow the panel. It sets up the
rclone daemon on first run and walks you through connecting a drive. If rclone
isn't installed it offers to do that too.

Needs Omarchy 4.x. (Python 3 is already there — `uwsm`, which starts your
session, depends on it.)

## Uninstall

First use the panel's **Unmount all** button, which warns you if anything has not
finished uploading. Then:

```bash
systemctl --user disable --now rclone-rcd.service
rm ~/.config/systemd/user/rclone-rcd.service
systemctl --user daemon-reload
rm -f ~/.config/rclone/rcd.env ~/.config/rclone/omarchy-*
omarchy plugin remove io.github.davidszp.omarchy-rclone
```

Your remotes stay in `~/.config/rclone/rclone.conf` and keep working with rclone
itself. Your files in the cloud are not touched.

## What it does

- **Mount a drive** with a switch, and have it come back after a reboot.
- **See what's transferring**, with a speed graph and progress, and stop a job. The
  cloud at the top shows which way the bytes are going.
- **See how full each drive is**, as a ring around its icon that gets heavier from
  80% and again from 95%.
- **Add a provider in the panel** — Drive, OneDrive, Dropbox, Box, pCloud,
  Jottacloud, Yandex, Zoho, plus S3, B2, SFTP, WebDAV and FTP. Anything else
  falls back to `rclone config` in a terminal.
- **Copy, mirror or two-way sync** a folder, with a dry run first.
- **Cap the bandwidth** so a big upload doesn't eat your connection.
- **Open a drive** in your file manager — double click the row, or use its menu.
- **Remove a remote**, or stop every transfer and unmount everything at once.

## Mounting and transferring are different things

Worth knowing, because rclone is not Dropbox and this trips people up.

**Mounting** gives you a folder that *is* the cloud. Nothing is downloaded up
front; files are fetched when you open them and uploaded a few seconds after you
save. Unmount and they're gone from your disk again. There's no local copy.

**Transferring** makes a real second copy — for offline access, or a backup that
survives losing the account. It runs once when you click it. Nothing watches for
changes afterwards.

So: mount to *use* your files, transfer to *duplicate* them.

If a row says "3 not uploaded yet", those writes are still in the local cache.
Unmounting then will ask before throwing them away.

## Keyboard

Up/down between remotes, left/right across a row's actions, Enter to run one.
Actions are matched by name rather than position, so a row that gains a button
doesn't shift what Enter does.

`r` refreshes, `c` checks each remote is reachable, `a` opens the Drive wizard,
`s` the panel's settings.

## Settings

The gear in the panel (or `s`) switches the layout and the animations. All four can
also be set with `omarchy bar set io.github.davidszp.omarchy-rclone <key> <value>`:

| key | default | what it does |
|---|---|---|
| `refreshIntervalSec` | 30 | how often to poll when idle |
| `activeIntervalSec` | 2 | how often to poll while something is transferring |
| `panelColumns` | 1 | `2` puts the remotes beside the live activity |
| `sizzle` | true | the animations; they only ever run while the panel is open |

Installed before 0.2.1? Run `./setup-daemon.sh` in the plugin's folder once to get
the quieter daemon log. It takes effect the next time the daemon starts.

## Development

```bash
./check --no-panel   # everything that needs no running shell — run this first
./check              # plus the live panel, which opens on your desktop
```

That covers the pure logic, the Python helpers, shell syntax, the manifest, that
every icon exists in the font, and that nothing in the plugin has lost its last
caller. It also runs the add → mount → remove lifecycle against a throwaway
rclone daemon, and `./check` also drives the *live* panel over IPC — the only way to test QML
that imports Omarchy's own components. The last two skip themselves when there is
no rclone or no running shell, and a skip is not a pass.

One rule worth repeating: **after changing a `.qml` file, restart the shell
before believing anything.** Saving hot-reloads the plugin and that covers edits
to existing code, but a newly *added* function does not take effect until
`omarchy restart shell` — with no error to tell you which case you are in
(NOTES.md, gotcha 11).

Give it a second or two between saving and restarting, though: restarting inside
the plugin's own reload window crashes Quickshell
([quickshell#956](https://github.com/quickshell-mirror/quickshell/issues/956), open,
not this plugin's bug). The shell restarts itself, but you lose your place.

`status.py` is the only thing that reads rclone's state, and `rcclient.py` the
only thing that talks to its API — over a unix socket, so no credential is ever an
argument. `Model.js` is pure logic with no QML imports, which is why it can be unit
tested. Everything else is a panel component. See [NOTES.md](NOTES.md) for how it fits together and the
traps found on the way.

## Not done yet

- **Most of rclone's 70-odd backends** — thirteen are in the grid; the rest go
  through the terminal.
- **Encrypted remotes (`crypt`)** — wraps an existing remote, so it needs a
  different form than "pick a provider and sign in".
- **Notifications** — a mount that fails at login is only visible if you look.

## Credits

The cloud header, speed graph, bandwidth meter, storage rings and two-column layout
are by [nixfred](https://github.com/nixfred), as is the recovery of a drive whose
daemon died. [fliptbit](https://github.com/fliptbit) found and fixed the panel's log
warnings.

## License

MIT — see [LICENSE](LICENSE).
