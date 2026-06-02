import QtQuick
import Quickshell
import Quickshell.Io

Item {
  id: root

  property var pluginApi: null
  property bool running: false
  property string status: "stopped"
  property string lastOutput: ""
  property string lastError: ""

  property bool enabled: false
  property bool autoSync: true
  property string iconPack: "papirus"
  property string baseTheme: "auto"
  property string colorKey: "mPrimary"
  property bool applyGtkTheme: true
  property int syncIntervalSeconds: 5
  readonly property string scriptPath: (pluginApi?.pluginDir ?? "") + "/scripts/folder_color_sync.py"

  Component.onCompleted: {
    reloadSettings();
  }

  Component.onDestruction: {
    stopDaemon();
  }

  function reloadSettings() {
    const cfg = pluginApi?.pluginSettings ?? {};
    const defaults = pluginApi?.manifest?.metadata?.defaultSettings ?? {};

    enabled = cfg.enabled ?? defaults.enabled ?? false;
    autoSync = cfg.autoSync ?? defaults.autoSync ?? true;
    iconPack = cfg.iconPack ?? defaults.iconPack ?? "papirus";
    baseTheme = cfg.baseTheme ?? defaults.baseTheme ?? "auto";
    colorKey = cfg.colorKey ?? defaults.colorKey ?? "mPrimary";
    applyGtkTheme = cfg.applyGtkTheme ?? defaults.applyGtkTheme ?? true;
    syncIntervalSeconds = cfg.syncIntervalSeconds ?? defaults.syncIntervalSeconds ?? 5;

    if (enabled && autoSync) {
      restartDaemon();
    } else {
      stopDaemon();
    }
  }

  function commonArgs(command) {
    const args = [
      "python3", "-B", scriptPath, command,
      "--pack", iconPack,
      "--base-theme", baseTheme,
      "--color-key", colorKey
    ];
    args.push(applyGtkTheme ? "--apply-gtk" : "--no-apply-gtk");
    return args;
  }

  function startDaemon() {
    if (running || !enabled || !autoSync) return;
    daemonProcess.command = commonArgs("daemon").concat(["--interval", String(syncIntervalSeconds)]);
    daemonProcess.running = true;
  }

  function stopDaemon() {
    if (!running) return;
    daemonProcess.signal(15);
  }

  function restartDaemon() {
    if (running) {
      status = "restarting";
      stopDaemon();
      restartTimer.start();
      return;
    }
    startDaemon();
  }

  function applyNow() {
    applyProcess.command = commonArgs("apply");
    applyProcess.running = true;
  }

  function refreshStatus() {
    statusProcess.command = commonArgs("status");
    statusProcess.running = true;
  }

  Process {
    id: daemonProcess
    running: false

    onStarted: {
      root.running = true;
      root.status = "running";
      root.lastError = "";
    }

    onExited: (exitCode, exitStatus) => {
      root.running = false;
      if (restartTimer.running) {
        root.status = "restarting";
      } else {
        root.status = exitCode === 0 ? "stopped" : "error";
      }
    }

    stdout: StdioCollector {
      onStreamFinished: {
        root.lastOutput = text.trim();
      }
    }

    stderr: StdioCollector {
      onStreamFinished: {
        root.lastError = text.trim();
        if (root.lastError) root.status = "error";
      }
    }
  }

  Process {
    id: applyProcess
    running: false

    stdout: StdioCollector {
      onStreamFinished: {
        root.lastOutput = text.trim();
      }
    }

    stderr: StdioCollector {
      onStreamFinished: {
        root.lastError = text.trim();
        if (root.lastError) root.status = "error";
      }
    }
  }

  Process {
    id: statusProcess
    running: false

    stdout: StdioCollector {
      onStreamFinished: {
        root.lastOutput = text.trim();
      }
    }

    stderr: StdioCollector {
      onStreamFinished: {
        root.lastError = text.trim();
      }
    }
  }

  Timer {
    id: restartTimer
    interval: 400
    repeat: false
    onTriggered: root.startDaemon()
  }

  IpcHandler {
    target: "plugin:folder-color-sync"

    function apply() {
      root.applyNow();
    }

    function status() {
      root.refreshStatus();
    }

    function toggle() {
      if (!pluginApi?.pluginSettings) return;
      pluginApi.pluginSettings.enabled = !root.enabled;
      pluginApi.saveSettings();
      root.reloadSettings();
    }
  }
}
