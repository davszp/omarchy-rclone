import QtQuick
import Quickshell
import Quickshell.Io
import "Model.js" as Model

// The plugin's scripting surface: `omarchy-shell io.github.davidszp.omarchy-rclone <function>`.
//
// Split out of Panel.qml because it is a stable API rather than part of the
// view — it changes for different reasons and at a different rate than the
// layout above it, and burying 70 lines of it in the middle of the panel made
// both harder to read.
//
// Two jobs, deliberately combined: it is how a keybind or script drives the
// panel, and it is how test/panel-test.sh drives it. Anything that can only be
// reached with a mouse cannot be tested at all here, so actions the UI performs
// on click are mirrored as functions — see openFolder and clearRecents.
//
// EVERY function returns a string saying what happened rather than a bare "ok".
// A caller that cannot distinguish "did it" from "refused" will assume success:
// clearRecents() once returned "ok" unconditionally and hid a no-op for a
// whole debugging session.
Scope {
  id: root

  // The panel this drives, and the service behind it. Passed in rather than
  // reached for, so this file has no opinion about where it is instantiated.
  //
  // These sit on the Scope and NOT on the IpcHandler below. IpcHandler tries to
  // marshal every property it owns across IPC, and a QObject* cannot cross that
  // boundary — declared there they produced a startup warning apiece and showed
  // up as a broken half of the scripting surface. Here they are plain wiring.
  property QtObject panel: null
  property QtObject service: null

  // Forwarded to the handler below. Not called `target` because the scripting
  // surface already has a target() reporting what the cursor would act on.
  property string ipcTarget: ""

  IpcHandler {
    id: ipc
    target: root.ipcTarget

    // ---- Panel visibility ------------------------------------------------------
    function open(): void { root.panel.open() }
    function close(): void { root.panel.close() }
    function toggle(): void { root.panel.toggle() }

    // ---- Reading state ---------------------------------------------------------
    function status(): string { return root.service.statusText }

    // The panel's status line, which is NOT statusText: transient notes are held
    // back ~700ms so a fast action cannot flash a row in and out. Exposed to make
    // that timing observable — it is otherwise only visible as a flicker.
    function statusLine(): string { return root.service.statusLine }

    // Every input to the panel's action buttons, in ONE call. A control that blinks
    // is a binding flipping, and with each IPC round trip costing ~250ms you cannot
    // sample four properties separately fast enough to see which one it was.
    function buttonState(): string {
      return "busy=" + (root.service.busy ? 1 : 0)
        + " rc=" + (root.service.rcRunning ? 1 : 0)
        + " mounts=" + root.service.mounts.length
        + " remotes=" + root.service.remotes.length
        + " probing=" + (root.service.probing ? 1 : 0)
        + " jobs=" + root.service.runningJobs
    }
    function refresh(): string { root.service.refresh(); return "ok" }
    function probe(): string { root.service.probe(); return "ok" }

    // The config generation the widget has seen. Exposed because the daemon cache
    // clear it drives is invisible by design — without this the only way to tell
    // "never fired" from "fired and rebuilt" is to guess.
    function configGen(): string { return String(root.service._configMtime) }

    // ---- Actions that also exist as buttons ------------------------------------
    // The same action a double click on a row performs. Exposed so it can be
    // tested without synthesising mouse events, and so a Hyprland keybind can
    // jump straight to a mount without opening the panel at all.
    function openFolder(name: string): string {
      var mount = root.service.mountForRemote(String(name))
      if (!mount || !mount.mountPoint) return "not mounted: " + name
      root.service.openMount(mount)
      root.panel.close()
      return String(mount.mountPoint)
    }

    // What the RECENT header's broom does.
    function clearRecents(): string { return String(root.service.clearRecents()) }

    // ---- Provider setup --------------------------------------------------------
    // Opens the panel straight into the guided Google Drive setup.
    function setup(): string { root.panel.open(); root.panel.setupOpen = true; return "ok" }
    function setupOpened(): bool { return root.panel.setupOpen }

    // Whether the Drive wizard is holding a client id or secret. Exposed because
    // it decides whether reopening the panel keeps your work — the panel closes on
    // every focus loss, and that setup sends you to Google's console twice — and
    // because there is otherwise no way to test that from outside.
    function setupDirty(): bool { return root.panel.setupWizardDirty }

    // Which backend's extra question is showing, or "" for none. Some providers
    // need a value before rclone will start (zoho's region), and that step is
    // otherwise invisible to a script: no flow exists yet, so flowAsks() still
    // answers "(no flow)" and a broken seed picker looks exactly like a working one.
    function seedAsks(): string { return root.panel.seedFor === "" ? "(none)" : root.panel.seedFor }

    // Start a provider setup flow by backend type, e.g. `connect box`.
    function connect(type: string): string {
      if (!root.service.rcRunning) return "rcd not running"
      // Report the refusal rather than always answering "ok" — a caller that
      // cannot tell the difference will assume its flow started.
      if (root.service.flowActive) return "busy: " + root.service.flowName + " is mid-setup"
      root.panel.open()
      root.service.startProviderFlow(
        Model.suggestRemoteName(type, root.service.remotes), type)
      return "ok"
    }

    function cancel(): string { root.service.abortFlow(); return "ok" }

    // Answer the current flow step. Pairs with flowAsks() so a whole setup can be
    // driven from a script — which is how the multi-step path is tested without a
    // live account to authenticate against.
    function answer(value: string): string {
      if (!root.service.flowActive) return "(no flow)"
      root.service.answerFlow(value)
      return "ok"
    }

    // What the flow is currently asking.
    function flowAsks(): string {
      return root.service.flowActive
        ? String(root.service.flowStep.name || "(starting)") : "(no flow)"
    }

    // ---- Keyboard navigation ---------------------------------------------------
    function cursor(): string { return root.panel.cursorText() }

    // Move the cursor without a keypress. Pairs with cursor() so navigation can be
    // driven and asserted from a script — and useful for binding panel navigation
    // to something other than the panel's own key handler.
    function nav(dx: int, dy: int): string {
      root.panel.cursorActive = true
      root.panel.moveCursor(dx, dy)
      return root.panel.cursorText()
    }

    function activate(): string {
      root.panel.activateCursor()
      return root.panel.cursorText()
    }

    // What the cursor would act on, and whether the service can act at all. Added
    // because an activate() that silently did nothing gave no way to tell a wrong
    // target from a blocked runner.
    function target(): string {
      return root.panel.focusedActionName() + (root.service.busy ? " (busy)" : "")
        + " rc=" + (root.service.rcRunning ? "up" : "down")
        + " suppressed=" + JSON.stringify(root.service.suppressedPaths())
    }
  }
}
