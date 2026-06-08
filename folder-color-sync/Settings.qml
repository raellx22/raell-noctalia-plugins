import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import qs.Commons
import qs.Widgets

ColumnLayout {
  id: root

  property var pluginApi: null
  readonly property var settings: pluginApi?.pluginSettings ?? ({})
  readonly property var defaults: pluginApi?.manifest?.metadata?.defaultSettings ?? ({})

  property bool editEnabled: settings.enabled ?? defaults.enabled ?? false
  property bool editAutoSync: settings.autoSync ?? defaults.autoSync ?? true
  property string editIconPack: settings.iconPack ?? defaults.iconPack ?? "papirus"
  property string editBaseTheme: settings.baseTheme ?? defaults.baseTheme ?? "auto"
  property string editColorKey: settings.colorKey ?? defaults.colorKey ?? "mPrimary"
  property bool editApplyGtkTheme: settings.applyGtkTheme ?? defaults.applyGtkTheme ?? true
  property int editSyncIntervalSeconds: settings.syncIntervalSeconds ?? defaults.syncIntervalSeconds ?? 5
  property string statusText: ""

  spacing: Style.marginM

  function saveSettings() {
    if (!pluginApi?.pluginSettings) return;
    pluginApi.pluginSettings.enabled = root.editEnabled;
    pluginApi.pluginSettings.autoSync = root.editAutoSync;
    pluginApi.pluginSettings.iconPack = root.editIconPack;
    pluginApi.pluginSettings.baseTheme = root.editBaseTheme;
    pluginApi.pluginSettings.colorKey = root.editColorKey;
    pluginApi.pluginSettings.applyGtkTheme = root.editApplyGtkTheme;
    pluginApi.pluginSettings.syncIntervalSeconds = root.editSyncIntervalSeconds;
    pluginApi.saveSettings();
    pluginApi?.mainInstance?.reloadSettings();
  }

  function readableStatus() {
    const output = pluginApi?.mainInstance?.lastOutput ?? "";
    const error = pluginApi?.mainInstance?.lastError ?? "";
    if (error) return error;
    if (!output) return pluginApi?.tr("settings.statusHint");

    try {
      const data = JSON.parse(output);
      if (!data.ok) return data.error || pluginApi?.tr("settings.statusError");

      const pack = data.packs ? data.packs[root.editIconPack] : null;
      const lines = [];
      if (data.gtkIconTheme) lines.push(pluginApi?.tr("settings.currentGtk") + ": " + data.gtkIconTheme);
      if (data.targetColor && data.match) {
        lines.push(pluginApi?.tr("settings.currentMatch") + ": " + data.targetColor + " -> " + data.match.name + " " + data.match.hex);
      } else if (data.match) {
        lines.push(pluginApi?.tr("settings.currentMatch") + ": " + data.match.name + " " + data.match.hex);
      }
      if (pack) {
        lines.push(pack.displayName + ": " + (pack.installed ? pluginApi?.tr("settings.installed") : pluginApi?.tr("settings.missing")));
        lines.push(pluginApi?.tr("settings.variations") + ": " + pack.availableColors + "/" + pack.knownColors);
        if (!pack.installed && pack.installCommand) lines.push(pluginApi?.tr("settings.install") + ": " + pack.installCommand);
      }
      if (data.theme) lines.push(pluginApi?.tr("settings.generatedTheme") + ": " + data.theme);
      if (data.linkedIcons !== undefined) lines.push(pluginApi?.tr("settings.linkedIcons") + ": " + data.linkedIcons);
      return lines.join("\n");
    } catch (e) {
      return output;
    }
  }

  NText {
    text: pluginApi?.tr("settings.title")
    pointSize: Style.fontSizeM
    font.weight: Style.fontWeightBold
    color: Color.mOnSurface
  }

  NToggle {
    Layout.fillWidth: true
    label: pluginApi?.tr("settings.enabled")
    description: pluginApi?.tr("settings.enabledDesc")
    checked: root.editEnabled
    onToggled: checked => {
      root.editEnabled = checked;
      root.saveSettings();
    }
  }

  NToggle {
    Layout.fillWidth: true
    label: pluginApi?.tr("settings.autoSync")
    description: pluginApi?.tr("settings.autoSyncDesc")
    checked: root.editAutoSync
    onToggled: checked => {
      root.editAutoSync = checked;
      root.saveSettings();
    }
  }

  NComboBox {
    Layout.fillWidth: true
    label: pluginApi?.tr("settings.iconPack")
    description: pluginApi?.tr("settings.iconPackDesc")
    currentKey: root.editIconPack
    model: [
      { "key": "papirus", "name": "Papirus" },
      { "key": "tela", "name": "Tela Icons" },
      { "key": "reversal", "name": "Reversal" },
      { "key": "mcmojave-circle", "name": "McMojave Circle" },
      { "key": "whitesur", "name": "WhiteSur" },
      { "key": "colloid", "name": "Colloid" }
    ]
    onSelected: key => {
      root.editIconPack = key;
      root.saveSettings();
    }
  }

  NComboBox {
    Layout.fillWidth: true
    label: pluginApi?.tr("settings.baseTheme")
    description: pluginApi?.tr("settings.baseThemeDesc")
    currentKey: root.editBaseTheme
    model: [
      { "key": "auto", "name": pluginApi?.tr("settings.auto") },
      { "key": "Papirus", "name": "Papirus" },
      { "key": "Papirus-Dark", "name": "Papirus Dark" },
      { "key": "Papirus-Light", "name": "Papirus Light" },
      { "key": "Papirus-Colors", "name": "Papirus Colors" },
      { "key": "Papirus-Colors-Dark", "name": "Papirus Colors Dark" },
      { "key": "ePapirus", "name": "ePapirus" },
      { "key": "ePapirus-Dark", "name": "ePapirus Dark" }
    ]
    onSelected: key => {
      root.editBaseTheme = key;
      root.saveSettings();
    }
  }

  NComboBox {
    Layout.fillWidth: true
    label: pluginApi?.tr("settings.colorKey")
    description: pluginApi?.tr("settings.colorKeyDesc")
    currentKey: root.editColorKey
    model: [
      { "key": "mPrimary", "name": "Primary" },
      { "key": "mSecondary", "name": "Secondary" },
      { "key": "mTertiary", "name": "Tertiary" },
      { "key": "mError", "name": "Error" },
      { "key": "mOnSurface", "name": "On surface" },
      { "key": "mHover", "name": "Hover" }
    ]
    onSelected: key => {
      root.editColorKey = key;
      root.saveSettings();
    }
  }

  NToggle {
    Layout.fillWidth: true
    label: pluginApi?.tr("settings.applyGtkTheme")
    description: pluginApi?.tr("settings.applyGtkThemeDesc")
    checked: root.editApplyGtkTheme
    onToggled: checked => {
      root.editApplyGtkTheme = checked;
      root.saveSettings();
    }
  }

  ColumnLayout {
    Layout.fillWidth: true
    spacing: Style.marginS

    NLabel {
      label: pluginApi?.tr("settings.interval") + ": " + root.editSyncIntervalSeconds + "s"
      description: pluginApi?.tr("settings.intervalDesc")
    }

    NSlider {
      Layout.fillWidth: true
      from: 2
      to: 60
      stepSize: 1
      value: root.editSyncIntervalSeconds
      onMoved: {
        root.editSyncIntervalSeconds = Math.round(value);
        root.saveSettings();
      }
    }
  }

  RowLayout {
    Layout.fillWidth: true
    spacing: Style.marginM

    NButton {
      text: pluginApi?.tr("settings.applyNow")
      onClicked: pluginApi?.mainInstance?.applyNow()
    }

    NButton {
      text: pluginApi?.tr("settings.refresh")
      onClicked: {
        pluginApi?.mainInstance?.refreshStatus();
        statusTimer.start();
      }
    }
  }

  RowLayout {
    Layout.fillWidth: true
    Layout.topMargin: Style.marginM
    spacing: Style.marginM

    Rectangle {
      width: Math.round(8 * Style.uiScaleRatio)
      height: Math.round(8 * Style.uiScaleRatio)
      radius: Math.round(4 * Style.uiScaleRatio)
      color: {
        const status = pluginApi?.mainInstance?.status ?? "stopped";
        if (status === "running") return Color.mPrimary;
        if (status === "error") return Color.mError;
        return Color.mOutline;
      }
    }

    NText {
      Layout.fillWidth: true
      text: {
        const status = pluginApi?.mainInstance?.status ?? "stopped";
        if (status === "running") return pluginApi?.tr("settings.statusRunning");
        if (status === "restarting") return pluginApi?.tr("settings.statusRestarting");
        if (status === "error") return pluginApi?.tr("settings.statusError");
        return pluginApi?.tr("settings.statusStopped");
      }
      color: Color.mOnSurface
    }
  }

  NText {
    Layout.fillWidth: true
    text: root.readableStatus()
    pointSize: Style.fontSizeXS
    color: Color.mOnSurfaceVariant
    wrapMode: Text.Wrap
  }

  Timer {
    id: statusTimer
    interval: 500
    repeat: false
    onTriggered: root.statusText = pluginApi?.mainInstance?.lastOutput ?? ""
  }
}
