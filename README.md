# rclone for the Omarchy bar

Your cloud drives in the bar: what's transferring, what's mounted, how much
space is left — and adding a new provider without opening a terminal.

This is a fork of [davidszp/omarchy-rclone](https://github.com/davidszp/omarchy-rclone)
that gives the panel a pulse. Everything the original does — the daemon setup,
the mount switches, the transfer forms, the provider wizard, the keyboard model,
the tests — is kept as it was. What changed is what you see.

<img src="preview.png" alt="The rclone panel, two columns: the sky hero and bandwidth on the left, the remotes with their storage rings on the right" width="720">

## What it does differently

Motion is data here, never decoration. Every moving thing answers a question the
status line answers in words, so the eye gets it before the text is read.

- **A sky hero.** The cloud pings outward while bytes move and slows to an idle
  breath while the daemon merely sits there. Packets cross it in the direction
  the bytes are going — up for an upload, down for a download, both for a
  remote-to-remote copy — and travel faster the harder the link is pushed. One
  pip orbits per mounted remote. When the daemon is down the field goes still
  and the cloud is the struck-out one.
- **A throughput trace.** The last few dozen polls stay on screen under the
  title, so a burst that finished a minute ago is still visible and a stalled
  transfer reads as a line gone flat rather than a number that happens to be
  zero when you look. Against the cap when one is set, so touching the top means
  "saturating your own limit".
- **Storage rings.** Every remote's mark sits in a ring that sweeps with how full
  it is — the same figure the subtitle gives, put where the eye already is.
  Accent until 80%, amber to 95%, red after, so a drive about to refuse writes is
  obvious peripherally. A mounted row breathes; one with writes still queued or a
  dead sign-in throbs. No ring at all when the probe has not said: an empty ring
  on a remote whose usage is simply unknown would read as "empty", which is a
  claim.
- **Two columns.** Stacked, a handful of remotes plus a transfer or two runs off
  the bottom of a 1080p screen, and the half you came for is the half below the
  fold. The live activity now sits on the left and the remotes on the right.
  `"panelColumns": 1` restores the original stacked panel exactly.
- **A hairline in the bar.** Under the icon, only while bytes move, as long as
  the live rate against the cap or the session peak — so the bar answers "how
  hard" without a click.

All of it switches off in one line — `"sizzle": false` in the widget's
`shell.json` entry — and none of it runs while the panel is closed.

## Install

```bash
git clone https://github.com/nixfred/omarchy-rclone ~/.config/omarchy/plugins/io.github.davidszp.omarchy-rclone
omarchy restart shell
```

The plugin id is unchanged from upstream, so this is a drop-in over an existing
install: `git -C ~/.config/omarchy/plugins/io.github.davidszp.omarchy-rclone pull`
from this fork and restart the shell.

Add the widget to your bar, click it, and follow the panel. It sets up the
rclone daemon on first run and walks you through connecting a drive. If rclone
isn't installed it offers to do that too.

Needs Omarchy 4.x. (Python 3 is already there — `uwsm`, which starts your
session, depends on it.)

## What it does

- **Mount a drive** with a switch, and have it come back after a reboot.
- **See what's transferring**, with speed and progress, and stop a job.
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
doesn't shift what Enter does. The order is the same at one column and at two —
activity first, remotes second — so a habit learned at one width survives
switching.

`r` refreshes, `c` checks each remote is reachable, `a` opens the Drive wizard.

## Settings

Four, in the bar's plugin settings:

| key | default | what it does |
|---|---|---|
| `refreshIntervalSec` | 30 | how often to poll when idle |
| `activeIntervalSec` | 2 | how often to poll while something is transferring |
| `panelColumns` | 2 | `1` is the original stacked panel, exactly |
| `sizzle` | true | every animation; off leaves every read-out in place at zero cost |

## Performance notes

Two rules the new visuals follow, learned the hard way on other panels:

1. **`Canvas.requestPaint()` is for data changes, never for animation.** Driving a
   repaint from a per-frame value — especially inside a list row — re-rasterises
   every row ~60×/sec on a threaded render target. That flickers, and it costs a
   third of a core. All motion here is scene-graph animation (`opacity`, `scale`,
   `x`/`y`, `rotation`), which the compositor interpolates without rasterising
   anything. The hero's glow, the storage rings and the trace are Canvases that
   repaint only when their data does.
2. **Nothing moves while the panel is closed.** Every animation is gated on the
   panel being open as well as on the sizzle switch, so a bar with this widget in
   it spends nothing between clicks.

## Development

```bash
./check          # everything verifiable without a running shell — run this first
```

That covers the pure logic, the Python helpers, shell syntax, the manifest, that
every icon exists in the font, and that nothing in the plugin has lost its last
caller. It also runs the add → mount → remove lifecycle against a throwaway
rclone daemon, and drives the *live* panel over IPC — the only way to test QML
that imports Omarchy's own components. The last two skip themselves when there is
no rclone or no running shell, and a skip is not a pass.

One rule worth repeating: **after changing a `.qml` file, restart the shell
before believing anything.** Saving hot-reloads the plugin and that covers edits
to existing code, but a newly *added* function or file does not take effect until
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

### Files added by this fork

| File | Role |
|---|---|
| `SkyField.qml` | Hero: scene-graph ping rings, direction packets, orbiting mount pips, a static glow Canvas |
| `RateTrace.qml` | Throughput trace under the title; repaints once per poll, pulses its head while live |
| `QuotaHalo.qml` | Per-remote storage ring + breathing glow around the existing `ProviderIcon` |

Plus, in `Model.js`, the pure helpers behind them — `flowDirection`,
`quotaFraction`, `quotaLevel`, `rateHistoryPush`, `rateTraceScale` — each with
its cases in `test/model-test.js`.

## Not done yet

- **Most of rclone's 69 backends** — thirteen are in the grid; the rest go
  through the terminal.
- **Encrypted remotes (`crypt`)** — wraps an existing remote, so it needs a
  different form than "pick a provider and sign in".
- **Notifications** — a mount that fails at login is only visible if you look.

## Credits

Built on [davidszp/omarchy-rclone](https://github.com/davidszp/omarchy-rclone),
which is where the daemon, the mount and transfer machinery, the provider flows
and the test harness all come from. MIT licensed, see [LICENSE](LICENSE).
