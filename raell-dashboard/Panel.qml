import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Modules.Cards
import qs.Modules.Panels.Settings
import qs.Services.Compositor
import qs.Services.Hardware
import qs.Services.Media
import qs.Services.Networking
import qs.Services.Noctalia
import qs.Services.Power
import qs.Services.System
import qs.Services.UI
import qs.Widgets

Item {
  id: root

  property var pluginApi: null
  property var cfg: pluginApi?.pluginSettings || ({})
  property var defaults: pluginApi?.manifest?.metadata?.defaultSettings || ({})

  readonly property var activeScreen: pluginApi?.panelOpenScreen
  readonly property bool panelDetached: cfg.panelDetached ?? defaults.panelDetached ?? true
  readonly property string panelPosition: cfg.panelPosition ?? defaults.panelPosition ?? "center"
  readonly property bool followBarEdge: cfg.followBarEdge ?? defaults.followBarEdge ?? true
  readonly property string barPosition: Settings.getBarPositionForScreen(activeScreen?.name)
  readonly property string resolvedPanelPosition: (!panelDetached && followBarEdge) ? barPosition : panelPosition
  readonly property real localScale: cfg.panelScale ?? defaults.panelScale ?? 1
  readonly property real panelBaseWidth: cfg.panelWidth ?? defaults.panelWidth ?? 1120
  readonly property real panelBaseHeight: cfg.panelHeight ?? defaults.panelHeight ?? 700
  readonly property string configuredAvatar: cfg.avatarPath ?? defaults.avatarPath ?? ""
  readonly property string avatarPath: configuredAvatar !== "" ? configuredAvatar : Settings.data.general.avatarImage
  readonly property string profileDanceGifPath: cfg.profileDanceGifPath ?? defaults.profileDanceGifPath ?? ""
  readonly property string resolvedProfileDanceGifPath: profileDanceGifPath !== "" ? Settings.preprocessPath(profileDanceGifPath) : ""
  readonly property bool showProfileDanceGif: cfg.showProfileDanceGif ?? defaults.showProfileDanceGif ?? true
  readonly property string mediaVisualizerEffect: cfg.mediaVisualizerEffect ?? defaults.mediaVisualizerEffect ?? "bars"
  readonly property string avatarMusicEffect: cfg.avatarMusicEffect ?? defaults.avatarMusicEffect ?? "ring"
  readonly property bool musicActive: MediaService.currentPlayer !== null && MediaService.isPlaying
  readonly property string panelSpectrumComponentId: "plugin:raell-dashboard:panel:" + (activeScreen?.name ?? "unknown")
  readonly property bool needsPanelSpectrum: musicActive && mediaVisualizerEffect !== "" && mediaVisualizerEffect !== "none"
  readonly property real maxPanelWidth: Math.max(760, (activeScreen?.width ?? 1280) - Style.marginXL * 4)
  readonly property real maxPanelHeight: Math.max(560, (activeScreen?.height ?? 760) - Style.marginXL * 4)
  readonly property real panelUnit: Style.uiScaleRatio * localScale

  readonly property var geometryPlaceholder: panelContainer
  readonly property bool allowAttach: !panelDetached
  property bool panelAnchorRight: resolvedPanelPosition === "right"
  property bool panelAnchorLeft: resolvedPanelPosition === "left"
  property bool panelAnchorHorizontalCenter: resolvedPanelPosition === "center" || resolvedPanelPosition === "top" || resolvedPanelPosition === "bottom"
  property bool panelAnchorVerticalCenter: resolvedPanelPosition === "center" || resolvedPanelPosition === "left" || resolvedPanelPosition === "right"
  property bool panelAnchorTop: resolvedPanelPosition === "top"
  property bool panelAnchorBottom: resolvedPanelPosition === "bottom"
  property real contentPreferredWidth: Math.min(panelBaseWidth * panelUnit, maxPanelWidth)
  property real contentPreferredHeight: Math.min(panelBaseHeight * panelUnit, maxPanelHeight)
  property string expandedNotificationId: ""
  property var pendingIpcCommand: []
  property string pendingNativePanelName: ""
  property string pendingCaptureAction: ""
  property string pendingScreenshotMode: ""
  property string pendingRecordFormat: "gif"
  property string lastRecordStatus: ""
  property string lastRecordOutputPath: ""
  property string lastRecordFormat: ""
  property string toolkitRecordState: ""
  readonly property bool toolkitRecording: toolkitRecordState === "recording"
  readonly property string captureScriptPath: {
    const url = Qt.resolvedUrl("scripts/capture.sh").toString();
    return url.startsWith("file://") ? url.slice(7) : url;
  }
  readonly property string screenshotScriptPath: {
    const url = Qt.resolvedUrl("scripts/screenshot.sh").toString();
    return url.startsWith("file://") ? url.slice(7) : url;
  }

  anchors.fill: parent

  Component.onCompleted: {
    SystemStatService.registerComponent("raell-dashboard");
    if (root.needsPanelSpectrum)
      SpectrumService.registerComponent(root.panelSpectrumComponentId);
  }

  Component.onDestruction: {
    SystemStatService.unregisterComponent("raell-dashboard");
    SpectrumService.unregisterComponent(root.panelSpectrumComponentId);
  }

  onNeedsPanelSpectrumChanged: {
    if (root.needsPanelSpectrum)
      SpectrumService.registerComponent(root.panelSpectrumComponentId);
    else
      SpectrumService.unregisterComponent(root.panelSpectrumComponentId);
  }

  function tr(key) {
    return pluginApi?.tr("panel." + key);
  }

  function updateAvatar(path) {
    if (!pluginApi || !path || path.length === 0) {
      return;
    }
    pluginApi.pluginSettings.avatarPath = path;
    pluginApi.saveSettings();
  }

  function compositorName() {
    if (CompositorService.isHyprland)
      return "Hyprland";
    if (CompositorService.isNiri)
      return "Niri";
    if (CompositorService.isSway)
      return "Sway";
    if (CompositorService.isLabwc)
      return "Labwc";
    if (CompositorService.isMango)
      return "MangoWC";
    return "Wayland";
  }

  function formatBytes(value) {
    const n = Number(value || 0);
    if (n < 1024)
      return n.toFixed(0) + " B/s";
    if (n < 1024 * 1024)
      return (n / 1024).toFixed(1) + " KB/s";
    return (n / 1024 / 1024).toFixed(1) + " MB/s";
  }

  function primaryDiskPercent() {
    const path = Settings.data.controlCenter.diskPath || "/";
    if (SystemStatService.diskPercents[path] !== undefined)
      return SystemStatService.diskPercents[path];
    const keys = Object.keys(SystemStatService.diskPercents);
    return keys.length > 0 ? SystemStatService.diskPercents[keys[0]] : 0;
  }

  function diskPaths() {
    const all = Object.keys(SystemStatService.diskPercents || {});
    const useful = all.filter(path => {
                                const size = Number(SystemStatService.diskSizeGb[path] || 0);
                                if (size > 0 && size < 2)
                                  return false;
                                if (path === "/" || path === "/home")
                                  return true;
                                if (path.startsWith("/run/media/") || path.startsWith("/media/") || path.startsWith("/mnt/"))
                                  return true;
                                if (path === "/boot" || path.startsWith("/boot/") || path === "/efi" || path.startsWith("/efi/"))
                                  return false;
                                if (path === "/tmp" || path.startsWith("/tmp/") || path === "/var/tmp" || path.startsWith("/var/tmp/"))
                                  return false;
                                if (path.startsWith("/run") || path.startsWith("/dev") || path.startsWith("/proc") || path.startsWith("/sys"))
                                  return false;

                                const parts = path.split("/").filter(part => part.length > 0);
                                const reservedTopLevel = ["bin", "etc", "nix", "opt", "root", "srv", "usr", "var"];
                                return parts.length === 1 && !reservedTopLevel.includes(parts[0]);
                              });
    const paths = useful.length > 0 ? useful : all;
    const preferred = Settings.data.controlCenter.diskPath || "/";
    paths.sort((a, b) => {
                 if (a === preferred)
                   return -1;
                 if (b === preferred)
                   return 1;
                 if (a === "/")
                   return -1;
                 if (b === "/")
                   return 1;
                 return a.localeCompare(b);
               });
    return paths;
  }

  function diskPathAt(index) {
    const paths = diskPaths();
    if (paths.length === 0)
      return "/";
    return paths[root.clamp(index, 0, paths.length - 1)];
  }

  function diskLabel(path) {
    if (!path || path === "/")
      return root.tr("disk");
    const parts = path.split("/").filter(part => part.length > 0);
    return parts.length > 0 ? parts[parts.length - 1] : path;
  }

  function currentBrightness() {
    const monitors = BrightnessService.monitors || [];
    if (monitors.length === 0)
      return 0;
    return monitors[0].brightness || 0;
  }

  function activePanelScreen() {
    return pluginApi?.panelOpenScreen || activeScreen;
  }

  function toggleNativePanel(panelName) {
    const panel = PanelService.getPanel(panelName, activePanelScreen());
    panel?.toggle(null);
  }

  function closeDashboardPanel() {
    if (PanelService.openedPanel && !PanelService.openedPanel.isClosing) {
      PanelService.openedPanel.close();
    }
  }

  function runNoctaliaIpc(target, action, args, closeFirst) {
    const command = ["qs", "-c", "noctalia-shell", "ipc", "call", target, action];
    const extraArgs = args || [];
    for (let i = 0; i < extraArgs.length; i++) {
      command.push(String(extraArgs[i]));
    }

    if (closeFirst === false) {
      Quickshell.execDetached(command);
      return;
    }

    pendingIpcCommand = command;
    closeDashboardPanel();
    deferredIpcTimer.restart();
  }

  function showCaptureNotice(message, detail, icon) {
    const body = detail && String(detail).length > 0 ? message + "\n" + detail : message;
    ToastService.showNotice(root.tr("screenTools"), body, icon || "camera", 3000);
  }

  function showCaptureError(message) {
    ToastService.showError(root.tr("screenTools"), message, 3000);
  }

  function openWallpaperSelector() {
    root.pendingNativePanelName = "wallpaperPanel";
    root.closeDashboardPanel();
    deferredNativePanelTimer.restart();
  }

  function takeDashboardScreenshot(mode) {
    root.pendingScreenshotMode = mode;
    root.pendingCaptureAction = "screenshot";
    root.closeDashboardPanel();
    deferredCaptureTimer.restart();
  }

  function startDashboardRecording(format) {
    if (root.toolkitRecordState !== "" || root.lastRecordStatus === "selecting" || root.lastRecordStatus === "recording" || root.lastRecordStatus === "converting")
      return;

    root.pendingRecordFormat = format === "mp4" ? "mp4" : "gif";
    root.pendingCaptureAction = "record-area";
    root.closeDashboardPanel();
    deferredCaptureTimer.restart();
  }

  function stopDashboardRecording() {
    if (!root.toolkitRecording)
      return;

    Quickshell.execDetached(["bash", root.captureScriptPath, "stop"]);
    root.toolkitRecordState = "converting";
  }

  function runPendingScreenshot() {
    Quickshell.execDetached(["bash", root.screenshotScriptPath, root.pendingScreenshotMode]);
  }

  function parseNotificationActions(actions) {
    try {
      const parsed = JSON.parse(actions || "[]");
      return parsed.filter(action => (action.identifier || "").length > 0);
    } catch (e) {
      return [];
    }
  }

  function notificationCanExpand(notificationData) {
    return String(notificationData.body || "").length > 0 || parseNotificationActions(notificationData.actionsJson).length > 0;
  }

  function activateNotification(notificationData) {
    const actions = parseNotificationActions(notificationData.actionsJson);
    const hasDefault = actions.some(action => action.identifier === "default");
    if (hasDefault && NotificationService.invokeAction(notificationData.id, "default"))
      return;
    NotificationService.focusSenderWindow(notificationData.appName || "");
  }

  function notificationTimeText(timestamp) {
    if (!timestamp)
      return "";
    return Time.formatRelativeTime(timestamp);
  }

  function clamp(value, minValue, maxValue) {
    return Math.max(minValue, Math.min(maxValue, value));
  }

  Timer {
    id: deferredIpcTimer
    interval: 180
    repeat: false
    onTriggered: {
      if (root.pendingIpcCommand.length > 0) {
        Quickshell.execDetached(root.pendingIpcCommand);
        root.pendingIpcCommand = [];
      }
    }
  }

  Timer {
    id: deferredNativePanelTimer
    interval: 180
    repeat: false
    onTriggered: {
      if (root.pendingNativePanelName.length > 0) {
        root.toggleNativePanel(root.pendingNativePanelName);
        root.pendingNativePanelName = "";
      }
    }
  }

  Timer {
    id: deferredCaptureTimer
    interval: 220
    repeat: false
    onTriggered: {
      if (root.pendingCaptureAction === "screenshot") {
        root.runPendingScreenshot();
      } else if (root.pendingCaptureAction === "record-area") {
        root.toolkitRecordState = "selecting";
        Quickshell.execDetached(["bash", root.captureScriptPath, "start", root.pendingRecordFormat]);
      }
      root.pendingCaptureAction = "";
    }
  }

  Timer {
    interval: 700
    repeat: true
    running: true
    triggeredOnStart: true
    onTriggered: {
      if (!recordStatusProcess.running)
        recordStatusProcess.exec({ command: ["bash", root.captureScriptPath, "status"] });
    }
  }

  Process {
    id: recordStatusProcess
    stdout: StdioCollector {}
    onExited: code => {
      if (code !== 0)
        return;

      const text = String(stdout.text || "").trim();
      const parts = text.split("|");
      const state = parts[0] || "";
      const outputPath = parts[1] || "";
      const format = parts[2] || "";
      const changed = state !== root.lastRecordStatus || outputPath !== root.lastRecordOutputPath;

      if (changed && state === "done") {
        root.showCaptureNotice(root.tr("captureSaved"), outputPath, format === "mp4" ? "video" : "movie");
      } else if (changed && state === "failed") {
        root.showCaptureError(root.tr("captureFailed"));
      }

      root.toolkitRecordState = (state === "recording" || state === "converting") ? state : "";
      root.lastRecordStatus = state;
      root.lastRecordOutputPath = outputPath;
      root.lastRecordFormat = format;
    }
  }

  Rectangle {
    id: panelContainer
    anchors.fill: parent
    color: "transparent"
    clip: true

    Flickable {
      id: contentFlick
      anchors.fill: parent
      contentWidth: Math.max(width, dashboardLayout.implicitWidth + Style.margin2L)
      contentHeight: Math.max(height, dashboardLayout.implicitHeight + Style.margin2L)
      boundsBehavior: Flickable.StopAtBounds
      clip: true

      RowLayout {
        id: dashboardLayout
        x: Style.marginL
        y: Style.marginL
        width: Math.max(contentFlick.width - Style.margin2L, implicitWidth)
        height: Math.max(contentFlick.height - Style.margin2L, implicitHeight)
        spacing: Style.marginL

        ColumnLayout {
          Layout.preferredWidth: Math.round(300 * root.panelUnit)
          Layout.fillHeight: true
          spacing: Style.marginL

          ProfileCard {
            Layout.fillWidth: true
            Layout.preferredHeight: Math.round(132 * root.panelUnit)
          }

          QuickActionsCard {
            Layout.fillWidth: true
            Layout.preferredHeight: Math.round(300 * root.panelUnit)
          }

          RecordingCard {
            visible: root.cfg.showRecordingCard ?? root.defaults.showRecordingCard ?? true
            Layout.fillWidth: true
            Layout.preferredHeight: Math.round((root.toolkitRecording ? 226 : 208) * root.panelUnit)

            Behavior on Layout.preferredHeight {
              NumberAnimation { duration: Style.animationNormal; easing.type: Easing.OutCubic }
            }
          }
        }

        ColumnLayout {
          Layout.preferredWidth: Math.round(386 * root.panelUnit)
          Layout.fillHeight: true
          spacing: Style.marginL

          PerformanceCard {
            Layout.fillWidth: true
            Layout.preferredHeight: Math.round(388 * root.panelUnit)
          }

          SystemControlsCard {
            Layout.fillWidth: true
            Layout.fillHeight: true
          }
        }

        ColumnLayout {
          Layout.preferredWidth: Math.round(392 * root.panelUnit)
          Layout.fillHeight: true
          spacing: Style.marginL

          NotificationsCard {
            visible: root.cfg.showNotifications ?? root.defaults.showNotifications ?? true
            Layout.fillWidth: true
            Layout.preferredHeight: Math.round(272 * root.panelUnit)
          }

          MediaCard {
            visible: root.cfg.showMedia ?? root.defaults.showMedia ?? true
            Layout.fillWidth: true
            Layout.preferredHeight: visible ? Math.round(132 * root.panelUnit) : 0
          }

          CalendarShell {
            visible: root.cfg.showCalendar ?? root.defaults.showCalendar ?? true
            Layout.fillWidth: true
            Layout.fillHeight: true
          }
        }
      }
    }
  }

  NFilePicker {
    id: avatarPicker
    title: root.tr("changeAvatar")
    initialPath: Quickshell.env("HOME") || "/home"
    nameFilters: ["*.gif", "*.png", "*.jpg", "*.jpeg", "*.webp"]
    onAccepted: paths => {
      if (paths && paths.length > 0) {
        root.updateAvatar(paths[0]);
      }
    }
  }

  component DashboardCard: NBox {
    color: Qt.alpha(Color.mSurfaceVariant, 0.82)
    radius: Style.radiusM
    border.color: Qt.alpha(Color.mOutline, 0.16)
  }

  component ProfileCard: DashboardCard {
    clip: true

    Item {
      id: profileContent

      anchors.fill: parent
      anchors.margins: Style.marginL

      readonly property bool showDanceGif: root.showProfileDanceGif && root.resolvedProfileDanceGifPath !== ""
      readonly property real avatarSize: Math.round((showDanceGif ? 70 : 78) * root.panelUnit)

      RowLayout {
        anchors.fill: parent
        spacing: Style.marginM

        Item {
          id: avatarStage

          Layout.preferredWidth: profileContent.avatarSize
          Layout.preferredHeight: profileContent.avatarSize

          readonly property bool ringEffect: root.musicActive && (root.avatarMusicEffect === "ring" || root.avatarMusicEffect === "both")
          readonly property bool morphEffect: root.musicActive && (root.avatarMusicEffect === "morph" || root.avatarMusicEffect === "both")

          Rectangle {
            anchors.centerIn: parent
            width: parent.width + Math.round(6 * root.panelUnit)
            height: width
            radius: width / 2
            color: "transparent"
            border.width: Math.round(2 * root.panelUnit)
            border.color: Color.mPrimary
            opacity: avatarStage.ringEffect ? 0.55 : 0

            SequentialAnimation on scale {
              running: avatarStage.ringEffect
              loops: Animation.Infinite
              NumberAnimation { to: 1.08; duration: 420; easing.type: Easing.OutCubic }
              NumberAnimation { to: 1.0; duration: 520; easing.type: Easing.InOutSine }
            }
          }

          Rectangle {
            anchors.centerIn: parent
            width: parent.width + Math.round(12 * root.panelUnit)
            height: width
            radius: width / 2
            color: "transparent"
            border.width: Math.round(1 * root.panelUnit)
            border.color: Color.mSecondary
            opacity: avatarStage.ringEffect ? 0.22 : 0

            SequentialAnimation on scale {
              running: avatarStage.ringEffect
              loops: Animation.Infinite
              NumberAnimation { to: 1.12; duration: 640; easing.type: Easing.OutCubic }
              NumberAnimation { to: 0.98; duration: 500; easing.type: Easing.InOutSine }
            }
          }

          Item {
            id: avatarWarp
            anchors.fill: parent

            transform: Scale {
              id: avatarWarpScale
              origin.x: avatarWarp.width / 2
              origin.y: avatarWarp.height / 2
              xScale: 1
              yScale: 1
            }

            SequentialAnimation {
              running: avatarStage.morphEffect
              loops: Animation.Infinite
              ParallelAnimation {
                NumberAnimation { target: avatarWarpScale; property: "xScale"; to: 1.05; duration: 260; easing.type: Easing.InOutSine }
                NumberAnimation { target: avatarWarpScale; property: "yScale"; to: 0.96; duration: 260; easing.type: Easing.InOutSine }
              }
              ParallelAnimation {
                NumberAnimation { target: avatarWarpScale; property: "xScale"; to: 0.98; duration: 300; easing.type: Easing.InOutSine }
                NumberAnimation { target: avatarWarpScale; property: "yScale"; to: 1.04; duration: 300; easing.type: Easing.InOutSine }
              }
              ParallelAnimation {
                NumberAnimation { target: avatarWarpScale; property: "xScale"; to: 1.0; duration: 260; easing.type: Easing.InOutSine }
                NumberAnimation { target: avatarWarpScale; property: "yScale"; to: 1.0; duration: 260; easing.type: Easing.InOutSine }
              }
            }

            NImageRounded {
              anchors.fill: parent
              radius: width / 2
              imagePath: Settings.preprocessPath(root.avatarPath)
              fallbackIcon: "user"
              fallbackIconSize: Style.fontSizeXXXL
              borderColor: root.musicActive && avatarStage.ringEffect ? Color.mSecondary : Color.mPrimary
              borderWidth: Style.borderM
            }
          }

          MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onEntered: TooltipService.show(parent, root.tr("profileTooltip"))
            onExited: TooltipService.hide()
            onClicked: avatarPicker.openFilePicker()
          }
        }

        ColumnLayout {
          Layout.fillWidth: true
          Layout.fillHeight: true
          spacing: Style.marginXS

          NText {
            Layout.fillWidth: true
            text: HostService.displayName
            pointSize: Style.fontSizeXXL
            font.weight: Style.fontWeightSemiBold
            color: Color.mOnSurface
            elide: Text.ElideRight
          }

          InfoLine {
            iconName: "device-desktop"
            labelText: HostService.osPretty || "Linux"
          }

          InfoLine {
            iconName: "layout-dashboard"
            labelText: root.compositorName()
          }

          InfoLine {
            iconName: "clock"
            labelText: Qt.formatTime(Time.now, "HH:mm")
          }
        }

        ReactiveRoundedImage {
          visible: profileContent.showDanceGif
          Layout.preferredWidth: Math.round(54 * root.panelUnit)
          Layout.preferredHeight: Math.round(82 * root.panelUnit)
          radius: Style.radiusS
          imagePath: root.resolvedProfileDanceGifPath
          animatedPlaying: root.musicActive
          fallbackIcon: "gif"
          opacity: root.musicActive ? 1 : 0.32
        }
      }
    }
  }

  component InfoLine: RowLayout {
    property string iconName: ""
    property string labelText: ""
    spacing: Style.marginS

    NIcon {
      icon: iconName
      pointSize: Style.fontSizeM
      color: Color.mPrimary
    }

    NText {
      Layout.fillWidth: true
      text: labelText
      color: Color.mOnSurfaceVariant
      pointSize: Style.fontSizeS
      elide: Text.ElideRight
    }
  }

  component QuickActionsCard: DashboardCard {
    ColumnLayout {
      anchors.fill: parent
      anchors.margins: Style.marginL
      spacing: Style.marginM

      HeaderRow {
        title: root.tr("controls")
        subtitle: root.tr("quick")
      }

      GridLayout {
        Layout.fillWidth: true
        columns: 2
        columnSpacing: Style.marginS
        rowSpacing: Style.marginS

        ActionTile {
          labelText: root.tr("network")
          detailText: NetworkService.wifiConnected ? (NetworkService.activeWifiDetails.connectionName || NetworkService.activeWifiIf || root.tr("openPanel")) : root.tr("openPanel")
          secondaryIcon: "settings"
          secondaryTooltip: root.tr("networkDetails")
          iconName: NetworkService.wifiEnabled ? "wifi" : "wifi-off"
          active: NetworkService.wifiEnabled
          onTriggered: NetworkService.setWifiEnabled(!NetworkService.wifiEnabled)
          onSecondaryTriggered: root.toggleNativePanel("networkPanel")
        }

        ActionTile {
          labelText: root.tr("bluetooth")
          detailText: root.tr("openPanel")
          secondaryIcon: "settings"
          secondaryTooltip: root.tr("bluetoothDetails")
          iconName: "bluetooth"
          active: BluetoothService.enabled
          onTriggered: BluetoothService.setBluetoothEnabled(!BluetoothService.enabled)
          onSecondaryTriggered: root.toggleNativePanel("bluetoothPanel")
        }

        ActionTile {
          labelText: root.tr("dnd")
          detailText: root.tr("clearNotifications")
          secondaryIcon: "trash"
          secondaryTooltip: root.tr("clearNotifications")
          iconName: NotificationService.doNotDisturb ? "bell-off" : "bell"
          active: NotificationService.doNotDisturb
          onTriggered: NotificationService.doNotDisturb = !NotificationService.doNotDisturb
          onSecondaryTriggered: NotificationService.clearHistory()
        }

        ActionTile {
          labelText: root.tr("microphone")
          detailText: Math.round(AudioService.inputVolume * 100) + "%"
          secondaryIcon: "adjustments-horizontal"
          secondaryTooltip: root.tr("audioDetails")
          iconName: AudioService.inputMuted ? "microphone-off" : "microphone"
          active: !AudioService.inputMuted
          onTriggered: AudioService.setInputMuted(!AudioService.inputMuted)
          onSecondaryTriggered: root.toggleNativePanel("audioPanel")
        }

        ActionTile {
          labelText: root.tr("game")
          detailText: root.tr("openPanel")
          secondaryIcon: "activity"
          secondaryTooltip: root.tr("systemDetails")
          iconName: "device-gamepad-2"
          active: PowerProfileService.noctaliaPerformanceMode
          onTriggered: PowerProfileService.toggleNoctaliaPerformance()
          onSecondaryTriggered: root.toggleNativePanel("systemStatsPanel")
        }

        ActionTile {
          labelText: root.tr("awake")
          detailText: IdleInhibitorService.isInhibited ? root.tr("enabled") : root.tr("disabled")
          secondaryIcon: "power"
          secondaryTooltip: root.tr("sessionMenu")
          iconName: "moon"
          active: IdleInhibitorService.isInhibited
          onTriggered: IdleInhibitorService.manualToggle()
          onSecondaryTriggered: root.toggleNativePanel("sessionMenuPanel")
        }
      }

      NButton {
        Layout.fillWidth: true
        text: root.tr("settings")
        icon: "settings"
        backgroundColor: Qt.alpha(Color.mPrimary, 0.12)
        textColor: Color.mOnSurface
        hoverColor: Color.mHover
        textHoverColor: Color.mOnHover
        horizontalAlignment: Qt.AlignLeft
        onClicked: {
          const panel = PanelService.getPanel("settingsPanel", pluginApi?.panelOpenScreen);
          if (panel) {
            panel.requestedTab = SettingsPanel.Tab.General;
            panel.open();
          }
        }
      }
    }
  }

  component ActionTile: DashboardCard {
    id: actionTile

    property string labelText: ""
    property string detailText: ""
    property string iconName: ""
    property string secondaryIcon: ""
    property string secondaryTooltip: ""
    property bool active: false
    signal triggered
    signal secondaryTriggered

    Layout.fillWidth: true
    Layout.preferredHeight: hoverHandler.hovered ? Math.round(86 * root.panelUnit) : Math.round(58 * root.panelUnit)
    color: active ? Qt.alpha(Color.mPrimary, 0.18) : Qt.alpha(Color.mSurface, 0.45)
    radius: Style.radiusS
    border.color: active ? Qt.alpha(Color.mPrimary, 0.45) : "transparent"

    Behavior on Layout.preferredHeight {
      NumberAnimation { duration: Style.animationNormal; easing.type: Easing.OutCubic }
    }

    Behavior on color {
      ColorAnimation { duration: Style.animationNormal; easing.type: Easing.OutCubic }
    }

    Behavior on border.color {
      ColorAnimation { duration: Style.animationNormal; easing.type: Easing.OutCubic }
    }

    HoverHandler {
      id: hoverHandler
    }

    ColumnLayout {
      anchors.fill: parent
      anchors.margins: Style.marginM
      spacing: Style.marginXS

      RowLayout {
        Layout.fillWidth: true
        spacing: Style.marginS

        NIcon {
          icon: iconName
          color: active ? Color.mPrimary : Color.mOnSurfaceVariant
          pointSize: Style.fontSizeXL
        }

        NText {
          Layout.fillWidth: true
          text: labelText
          color: active ? Color.mOnSurface : Color.mOnSurfaceVariant
          pointSize: Style.fontSizeM
          elide: Text.ElideRight
        }
      }

      RowLayout {
        Layout.fillWidth: true
        visible: hoverHandler.hovered
        opacity: visible ? 1 : 0
        spacing: Style.marginS

        NText {
          Layout.fillWidth: true
          text: detailText
          pointSize: Style.fontSizeS
          color: Color.mOnSurfaceVariant
          elide: Text.ElideRight
        }

        NIconButton {
          visible: secondaryIcon !== ""
          icon: secondaryIcon
          baseSize: Math.round(24 * root.panelUnit)
          tooltipText: secondaryTooltip
          onClicked: actionTile.secondaryTriggered()
        }
      }
    }

    TapHandler {
      onTapped: parent.triggered()
    }
  }

  component RecordingCard: DashboardCard {
    clip: true

    ColumnLayout {
      anchors.fill: parent
      anchors.margins: Style.marginM
      spacing: Style.marginS

      RowLayout {
        Layout.fillWidth: true
        spacing: Style.marginS

        NIcon {
          icon: "crosshair"
          pointSize: Style.fontSizeXL
          color: Color.mPrimary
        }

        ColumnLayout {
          Layout.fillWidth: true
          spacing: Style.marginXXS

          NText {
            text: root.tr("screenTools")
            font.weight: Style.fontWeightSemiBold
            color: Color.mOnSurface
          }

          NText {
            text: root.toolkitRecordState === "recording" ? root.tr("recordingNow") : (root.toolkitRecordState === "converting" ? root.tr("recordingConverting") : root.tr("screenToolsSubtitle"))
            pointSize: Style.fontSizeS
            color: root.toolkitRecording ? Color.mError : Color.mOnSurfaceVariant
          }
        }
      }

      GridLayout {
        Layout.fillWidth: true
        columns: 2
        columnSpacing: Style.marginS
        rowSpacing: Style.marginS

        ToolkitButton {
          labelText: root.tr("recordGif")
          iconName: "movie"
          active: true
          onTriggered: root.startDashboardRecording("gif")
        }

        ToolkitButton {
          labelText: root.tr("recordMp4")
          iconName: "video"
          active: true
          onTriggered: root.startDashboardRecording("mp4")
        }

        ToolkitButton {
          labelText: root.tr("screenshotArea")
          iconName: "crop"
          onTriggered: root.takeDashboardScreenshot("region")
        }

        ToolkitButton {
          labelText: root.tr("screenshotScreen")
          iconName: "camera"
          onTriggered: root.takeDashboardScreenshot("active-screen")
        }

        ToolkitButton {
          Layout.columnSpan: 2
          labelText: root.tr("stopRecording")
          iconName: "square"
          visible: root.toolkitRecording
          destructive: true
          onTriggered: root.stopDashboardRecording()
        }

        ToolkitButton {
          Layout.columnSpan: 2
          labelText: root.tr("wallpaperSelector")
          iconName: "wallpaper-selector"
          active: true
          onTriggered: root.openWallpaperSelector()
        }
      }
    }
  }

  component ToolkitButton: DashboardCard {
    id: toolkitButton

    property string labelText: ""
    property string iconName: ""
    property bool active: false
    property bool destructive: false
    signal triggered

    Layout.fillWidth: true
    Layout.preferredHeight: Math.round(32 * root.panelUnit)
    color: destructive ? Qt.alpha(Color.mError, 0.14) : (active ? Qt.alpha(Color.mPrimary, 0.16) : Qt.alpha(Color.mSurface, 0.42))
    radius: Style.radiusS
    border.color: mouseArea.containsMouse ? (destructive ? Color.mError : Color.mPrimary) : "transparent"
    scale: mouseArea.containsMouse ? 1.02 : 1.0

    Behavior on border.color {
      ColorAnimation { duration: Style.animationFast; easing.type: Easing.OutCubic }
    }

    Behavior on scale {
      NumberAnimation { duration: Style.animationFast; easing.type: Easing.OutCubic }
    }

    RowLayout {
      anchors.fill: parent
      anchors.margins: Style.marginS
      spacing: Style.marginS

      NIcon {
        icon: iconName
        pointSize: Style.fontSizeM
        color: destructive ? Color.mError : Color.mPrimary
      }

      NText {
        Layout.fillWidth: true
        text: labelText
        color: Color.mOnSurface
        pointSize: Style.fontSizeS
        font.weight: Style.fontWeightSemiBold
        elide: Text.ElideRight
      }
    }

    MouseArea {
      id: mouseArea
      anchors.fill: parent
      hoverEnabled: true
      cursorShape: Qt.PointingHandCursor
      onClicked: toolkitButton.triggered()
    }
  }

  component PerformanceCard: DashboardCard {
    ColumnLayout {
      anchors.fill: parent
      anchors.margins: Style.marginL
      spacing: Style.marginM

      HeaderRow {
        title: root.tr("performance")
        subtitle: root.tr("details")
      }

      RowLayout {
        Layout.fillWidth: true
        spacing: Style.marginM

        StatTile {
          Layout.fillWidth: true
          labelText: root.tr("cpu")
          valueText: Math.round(SystemStatService.cpuUsage) + "%"
          detailText: Math.round(SystemStatService.cpuTemp) + "°C"
          iconName: "cpu"
          ratio: SystemStatService.cpuUsage / 100
          fillColor: SystemStatService.cpuColor
        }

        StatTile {
          Layout.fillWidth: true
          labelText: root.tr("ram")
          valueText: Math.round(SystemStatService.memPercent) + "%"
          detailText: SystemStatService.memGb.toFixed(1) + " / " + SystemStatService.memTotalGb.toFixed(1) + " GiB"
          iconName: "device-desktop-analytics"
          ratio: SystemStatService.memPercent / 100
          fillColor: SystemStatService.memColor
        }
      }

      RowLayout {
        Layout.fillWidth: true
        spacing: Style.marginM

        DiskPager {
          Layout.fillWidth: true
        }

        MiniMeter {
          Layout.fillWidth: true
          Layout.preferredHeight: Math.round(76 * root.panelUnit)
          labelText: root.tr("gpu")
          iconName: "device-desktop"
          valueText: SystemStatService.gpuAvailable ? Math.round(SystemStatService.gpuTemp) + "°C" : "--"
          ratio: SystemStatService.gpuAvailable ? Math.min(1, SystemStatService.gpuTemp / 100) : 0
        }
      }

      DashboardCard {
        Layout.fillWidth: true
        Layout.fillHeight: true
        color: Qt.alpha(Color.mSurface, 0.42)
        radius: Style.radiusS

        ColumnLayout {
          anchors.fill: parent
          anchors.margins: Style.marginM
          spacing: Style.marginM

          NText {
            text: root.tr("networkTraffic")
            color: Color.mOnSurface
            font.weight: Style.fontWeightSemiBold
          }

          RowLayout {
            Layout.fillWidth: true
            spacing: Style.marginM

            TrafficTile {
              Layout.fillWidth: true
              iconName: "download"
              titleText: root.tr("down")
              valueText: root.formatBytes(SystemStatService.rxSpeed)
            }

            TrafficTile {
              Layout.fillWidth: true
              iconName: "upload"
              titleText: root.tr("up")
              valueText: root.formatBytes(SystemStatService.txSpeed)
            }
          }
        }
      }
    }
  }

  component HeaderRow: RowLayout {
    property string title: ""
    property string subtitle: ""
    Layout.fillWidth: true
    spacing: Style.marginM

    NText {
      Layout.fillWidth: true
      text: title
      pointSize: Style.fontSizeL
      font.weight: Style.fontWeightSemiBold
      color: Color.mOnSurface
      elide: Text.ElideRight
    }

    NText {
      text: subtitle
      pointSize: Style.fontSizeS
      font.family: Settings.data.ui.fontFixed
      color: Color.mOnSurfaceVariant
    }
  }

  component PageDots: Row {
    id: pageDots

    property int count: 0
    property int currentIndex: 0
    signal selected(int index)

    spacing: Math.round(5 * root.panelUnit)
    visible: count > 1

    Repeater {
      model: pageDots.count

      Rectangle {
        width: Math.round((index === pageDots.currentIndex ? 16 : 6) * root.panelUnit)
        height: Math.round(6 * root.panelUnit)
        radius: height / 2
        color: index === pageDots.currentIndex ? Color.mPrimary : Qt.alpha(Color.mOnSurfaceVariant, 0.36)

        Behavior on width {
          NumberAnimation { duration: Style.animationFast; easing.type: Easing.OutCubic }
        }

        MouseArea {
          anchors.fill: parent
          cursorShape: Qt.PointingHandCursor
          onClicked: pageDots.selected(index)
        }
      }
    }
  }

  component StatTile: DashboardCard {
    id: statTile

    property string labelText: ""
    property string valueText: ""
    property string detailText: ""
    property string iconName: ""
    property real ratio: 0
    property color fillColor: Color.mPrimary

    Layout.preferredHeight: Math.round(104 * root.panelUnit)
    color: Qt.alpha(Color.mSurface, 0.42)
    radius: Style.radiusS

    RowLayout {
      anchors.fill: parent
      anchors.margins: Style.marginM
      spacing: Style.marginM

      NCircleStat {
        ratio: statTile.ratio
        icon: statTile.iconName
        fillColor: statTile.fillColor
        contentScale: 0.78 * root.localScale
      }

      ColumnLayout {
        Layout.fillWidth: true
        spacing: Style.marginXXS

        NText {
          text: labelText
          color: Color.mOnSurfaceVariant
          pointSize: Style.fontSizeS
        }

        NText {
          text: valueText
          pointSize: Style.fontSizeXXL
          color: Color.mOnSurface
          font.weight: Style.fontWeightSemiBold
        }

        NText {
          Layout.fillWidth: true
          text: detailText
          color: Color.mOnSurfaceVariant
          pointSize: Style.fontSizeS
          elide: Text.ElideRight
        }
      }
    }
  }

  component MiniMeter: DashboardCard {
    property string labelText: ""
    property string iconName: ""
    property string valueText: ""
    property real ratio: 0

    Layout.preferredHeight: Math.round(62 * root.panelUnit)
    color: Qt.alpha(Color.mSurface, 0.42)
    radius: Style.radiusS

    ColumnLayout {
      anchors.fill: parent
      anchors.margins: Style.marginM
      spacing: Style.marginS

      RowLayout {
        Layout.fillWidth: true
        spacing: Style.marginS

        NIcon {
          icon: iconName
          pointSize: Style.fontSizeM
          color: Color.mPrimary
        }

        NText {
          Layout.fillWidth: true
          text: labelText
          color: Color.mOnSurfaceVariant
          pointSize: Style.fontSizeS
        }

        NText {
          text: valueText
          color: Color.mOnSurface
          pointSize: Style.fontSizeS
          font.weight: Style.fontWeightSemiBold
        }
      }

      Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: Math.max(4, Math.round(5 * root.panelUnit))
        radius: height / 2
        color: Qt.alpha(Color.mOutline, 0.22)

        Rectangle {
          width: parent.width * Math.max(0, Math.min(1, ratio))
          height: parent.height
          radius: parent.radius
          color: Color.mPrimary

          Behavior on width {
            NumberAnimation { duration: Style.animationNormal; easing.type: Easing.OutCubic }
          }
        }
      }
    }
  }

  component DiskPager: DashboardCard {
    id: diskPager

    property int currentIndex: 0
    readonly property var paths: root.diskPaths()
    readonly property int pageCount: paths.length
    readonly property int safeIndex: Math.min(currentIndex, Math.max(0, pageCount - 1))
    readonly property string currentPath: pageCount > 0 ? paths[safeIndex] : "/"
    readonly property real percent: Number(SystemStatService.diskPercents[currentPath] || 0)
    readonly property real usedGb: Number(SystemStatService.diskUsedGb[currentPath] || 0)
    readonly property real sizeGb: Number(SystemStatService.diskSizeGb[currentPath] || 0)

    Layout.preferredHeight: Math.round(76 * root.panelUnit)
    color: Qt.alpha(Color.mSurface, 0.42)
    radius: Style.radiusS

    onPageCountChanged: currentIndex = Math.min(currentIndex, Math.max(0, pageCount - 1))

    function previous() {
      if (pageCount <= 1)
        return;
      currentIndex = (safeIndex + pageCount - 1) % pageCount;
    }

    function next() {
      if (pageCount <= 1)
        return;
      currentIndex = (safeIndex + 1) % pageCount;
    }

    WheelHandler {
      acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
      onWheel: event => {
                 if (event.angleDelta.y > 0)
                   diskPager.previous();
                 else if (event.angleDelta.y < 0)
                   diskPager.next();
                 event.accepted = diskPager.pageCount > 1;
               }
    }

    ColumnLayout {
      anchors.fill: parent
      anchors.margins: Style.marginM
      spacing: Style.marginXS

      RowLayout {
        Layout.fillWidth: true
        spacing: Style.marginS

        NIcon {
          icon: "database"
          pointSize: Style.fontSizeM
          color: Color.mPrimary
        }

        ColumnLayout {
          Layout.fillWidth: true
          spacing: 0

          NText {
            Layout.fillWidth: true
            text: root.diskLabel(diskPager.currentPath)
            color: Color.mOnSurfaceVariant
            pointSize: Style.fontSizeS
            elide: Text.ElideRight
          }

          NText {
            Layout.fillWidth: true
            text: diskPager.currentPath
            color: Qt.alpha(Color.mOnSurfaceVariant, 0.72)
            pointSize: Style.fontSizeXXS
            elide: Text.ElideMiddle
            visible: diskPager.pageCount > 1
          }
        }

        NText {
          text: Math.round(diskPager.percent) + "%"
          color: Color.mOnSurface
          pointSize: Style.fontSizeS
          font.weight: Style.fontWeightSemiBold
        }
      }

      Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: Math.max(4, Math.round(5 * root.panelUnit))
        radius: height / 2
        color: Qt.alpha(Color.mOutline, 0.22)

        Rectangle {
          width: parent.width * Math.max(0, Math.min(1, diskPager.percent / 100))
          height: parent.height
          radius: parent.radius
          color: SystemStatService.getDiskColor(diskPager.currentPath)

          Behavior on width {
            NumberAnimation { duration: Style.animationNormal; easing.type: Easing.OutCubic }
          }
        }
      }

      RowLayout {
        Layout.fillWidth: true
        spacing: Style.marginS
        visible: diskPager.pageCount > 1

        NText {
          Layout.fillWidth: true
          text: diskPager.sizeGb > 0 ? (diskPager.usedGb.toFixed(1) + " / " + diskPager.sizeGb.toFixed(1) + " GB") : ""
          color: Qt.alpha(Color.mOnSurfaceVariant, 0.72)
          pointSize: Style.fontSizeXXS
          elide: Text.ElideRight
        }

        PageDots {
          count: diskPager.pageCount
          currentIndex: diskPager.safeIndex
          onSelected: index => diskPager.currentIndex = index
        }
      }

      TapHandler {
        acceptedButtons: Qt.LeftButton
        enabled: diskPager.pageCount > 1
        onTapped: diskPager.next()
      }
    }
  }

  component TrafficTile: DashboardCard {
    property string iconName: ""
    property string titleText: ""
    property string valueText: ""

    Layout.preferredHeight: Math.round(64 * root.panelUnit)
    color: Qt.alpha(Color.mPrimary, 0.09)
    radius: Style.radiusS

    RowLayout {
      anchors.fill: parent
      anchors.margins: Style.marginM
      spacing: Style.marginS

      NIcon {
        icon: iconName
        pointSize: Style.fontSizeM
        color: Color.mPrimary
      }

      ColumnLayout {
        Layout.fillWidth: true
        spacing: Style.marginXXS

        NText {
          text: titleText
          color: Color.mOnSurfaceVariant
          pointSize: Style.fontSizeS
        }

        NText {
          text: valueText
          color: Color.mOnSurface
          font.weight: Style.fontWeightSemiBold
          elide: Text.ElideRight
        }
      }
    }
  }

  component SystemControlsCard: DashboardCard {
    ColumnLayout {
      anchors.fill: parent
      anchors.margins: Style.marginL
      spacing: Style.marginL

      HeaderRow {
        title: root.tr("system")
        subtitle: ""
      }

      ControlSlider {
        iconName: AudioService.muted ? "volume-off" : "volume"
        labelText: root.tr("volume")
        valueText: Math.round(AudioService.volume * 100) + "%"
        value: AudioService.volume
        enabled: AudioService.sink !== null || AudioService.wpctlAvailable
        onMoved: value => AudioService.setVolume(value)
      }

      ControlSlider {
        iconName: AudioService.inputMuted ? "microphone-off" : "microphone"
        labelText: root.tr("microphone")
        valueText: Math.round(AudioService.inputVolume * 100) + "%"
        value: AudioService.inputVolume
        enabled: AudioService.hasInput || AudioService.wpctlAvailable
        onMoved: value => AudioService.setInputVolume(value)
      }

      ControlSlider {
        iconName: "brightness-up"
        labelText: root.tr("brightness")
        valueText: Math.round(root.currentBrightness() * 100) + "%"
        value: root.currentBrightness()
        enabled: BrightnessService.monitors.length > 0
        onMoved: value => BrightnessService.setBrightness(value)
      }

      Item {
        Layout.fillHeight: true
      }
    }
  }

  component ControlSlider: ColumnLayout {
    property string iconName: ""
    property string labelText: ""
    property string valueText: ""
    property real value: 0
    signal moved(real value)

    Layout.fillWidth: true
    spacing: Style.marginS
    opacity: enabled ? 1 : 0.45

    RowLayout {
      Layout.fillWidth: true
      spacing: Style.marginM

      NIcon {
        icon: iconName
        pointSize: Style.fontSizeL
        color: Color.mPrimary
      }

      NText {
        Layout.fillWidth: true
        text: labelText
        color: Color.mOnSurface
        font.weight: Style.fontWeightMedium
      }

      NText {
        text: valueText
        color: Color.mOnSurfaceVariant
        font.family: Settings.data.ui.fontFixed
      }
    }

    NSlider {
      Layout.fillWidth: true
      from: 0
      to: 1
      stepSize: 0.01
      value: parent.value
      onMoved: parent.moved(value)
    }
  }

  component NotificationsCard: DashboardCard {
    ColumnLayout {
      anchors.fill: parent
      anchors.margins: Style.marginL
      spacing: Style.marginM

      RowLayout {
        Layout.fillWidth: true
        spacing: Style.marginM

        NText {
          Layout.fillWidth: true
          text: root.tr("notifications")
          pointSize: Style.fontSizeL
          font.weight: Style.fontWeightSemiBold
          color: Color.mOnSurface
          elide: Text.ElideRight
        }

        NIconButton {
          icon: NotificationService.doNotDisturb ? "bell-off" : "bell"
          tooltipText: root.tr("dnd")
          baseSize: Math.round(30 * root.panelUnit)
          onClicked: NotificationService.doNotDisturb = !NotificationService.doNotDisturb
        }

        NIconButton {
          icon: "trash"
          tooltipText: root.tr("clearNotifications")
          baseSize: Math.round(30 * root.panelUnit)
          enabled: NotificationService.historyModel.count > 0
          onClicked: NotificationService.clearHistory()
        }
      }

      NText {
        visible: NotificationService.historyModel.count === 0
        Layout.fillWidth: true
        Layout.fillHeight: true
        text: root.tr("noNotifications")
        color: Color.mOnSurfaceVariant
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
      }

      Flickable {
        Layout.fillWidth: true
        Layout.fillHeight: true
        contentWidth: width
        contentHeight: notificationsColumn.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        ColumnLayout {
          id: notificationsColumn
          width: parent.width
          spacing: Style.marginS

          Repeater {
            model: NotificationService.historyModel.count

            NotificationRow {
              Layout.fillWidth: true
              notificationData: NotificationService.historyModel.get(index)
            }
          }
        }
      }
    }
  }

  component NotificationRow: DashboardCard {
    id: notificationRow

    property var notificationData: ({})
    readonly property bool isExpanded: root.expandedNotificationId === notificationData.id
    readonly property var actionsList: root.parseNotificationActions(notificationData.actionsJson)
    readonly property bool canExpand: root.notificationCanExpand(notificationData)

    Layout.fillWidth: true
    Layout.preferredHeight: Math.max(Math.round(66 * root.panelUnit), contentColumn.implicitHeight + Style.marginS * 2)
    color: isExpanded ? Qt.alpha(Color.mSurface, 0.52) : Qt.alpha(Color.mSurface, 0.28)
    radius: Style.radiusS
    border.color: isExpanded ? Qt.alpha(Color.mPrimary, 0.22) : Qt.alpha(Color.mOutline, 0.10)
    border.width: Style.borderS
    clip: true

    Behavior on Layout.preferredHeight {
      NumberAnimation { duration: Style.animationNormal; easing.type: Easing.OutCubic }
    }

    Behavior on color {
      ColorAnimation { duration: Style.animationFast; easing.type: Easing.OutCubic }
    }

    Behavior on border.color {
      ColorAnimation { duration: Style.animationFast; easing.type: Easing.OutCubic }
    }

    ColumnLayout {
      id: contentColumn
      anchors.fill: parent
      anchors.margins: Style.marginS
      spacing: Style.marginS

      RowLayout {
        Layout.fillWidth: true
        spacing: Style.marginM

        NImageRounded {
          Layout.preferredWidth: Math.round(42 * root.panelUnit)
          Layout.preferredHeight: Math.round(42 * root.panelUnit)
          Layout.alignment: Qt.AlignTop
          radius: Math.min(Style.radiusL, width / 2)
          imagePath: notificationData.cachedImage || notificationData.originalImage || ""
          fallbackIcon: "bell"
          fallbackIconSize: Style.fontSizeXL
          borderColor: Qt.alpha(Color.mOutline, 0.12)
          borderWidth: Style.borderS
        }

        ColumnLayout {
          Layout.fillWidth: true
          Layout.alignment: Qt.AlignVCenter
          spacing: Style.marginXXS

          RowLayout {
            Layout.fillWidth: true
            spacing: Style.marginS

            Rectangle {
              Layout.preferredWidth: Math.round(6 * root.panelUnit)
              Layout.preferredHeight: Math.round(6 * root.panelUnit)
              Layout.alignment: Qt.AlignVCenter
              radius: width / 2
              visible: notificationData.urgency !== 1
              color: notificationData.urgency === 2 ? Color.mError : Color.mOnSurfaceVariant
            }

            NText {
              Layout.fillWidth: true
              text: notificationData.appName || "Unknown"
              pointSize: Style.fontSizeS
              color: Color.mOnSurfaceVariant
              font.weight: Style.fontWeightSemiBold
              elide: Text.ElideRight
            }

            NText {
              text: root.notificationTimeText(notificationData.timestamp)
              pointSize: Style.fontSizeXS
              color: Color.mOnSurfaceVariant
              font.family: Settings.data.ui.fontFixed
              horizontalAlignment: Text.AlignRight
            }
          }

          NText {
            Layout.fillWidth: true
            text: notificationData.summary || notificationData.body || ""
            color: Color.mOnSurface
            textFormat: Text.StyledText
            wrapMode: isExpanded ? Text.WordWrap : Text.NoWrap
            maximumLineCount: isExpanded ? 3 : 1
            elide: Text.ElideRight
            pointSize: Style.fontSizeS
          }

          TapHandler {
            acceptedButtons: Qt.LeftButton
            onTapped: {
              if (notificationRow.isExpanded) {
                root.activateNotification(notificationData);
              } else if (notificationRow.canExpand) {
                root.expandedNotificationId = notificationData.id;
              } else {
                root.activateNotification(notificationData);
              }
            }
          }
        }

        NIconButton {
          icon: isExpanded ? "chevron-up" : "chevron-down"
          baseSize: Math.round(26 * root.panelUnit)
          tooltipText: isExpanded ? root.tr("collapseNotification") : root.tr("expandNotification")
          enabled: canExpand
          opacity: canExpand ? 1 : 0.35
          onClicked: root.expandedNotificationId = isExpanded ? "" : notificationData.id
        }

        NIconButton {
          icon: "x"
          baseSize: Math.round(26 * root.panelUnit)
          tooltipText: root.tr("removeNotification")
          onClicked: NotificationService.removeFromHistory(notificationData.id)
        }
      }

      NText {
        visible: isExpanded && String(notificationData.body || "").length > 0
        Layout.fillWidth: true
        text: notificationData.body || ""
        color: Color.mOnSurfaceVariant
        pointSize: Style.fontSizeS
        textFormat: Text.StyledText
        wrapMode: Text.WordWrap
        maximumLineCount: 8
        onLinkActivated: link => Qt.openUrlExternally(link)
      }

      Flow {
        visible: isExpanded && actionsList.length > 0
        Layout.fillWidth: true
        spacing: Style.marginS

        Repeater {
          model: actionsList

          NButton {
            text: modelData.text || root.tr("notificationAction")
            icon: modelData.identifier === "default" ? "external-link" : ""
            fontSize: Style.fontSizeS
            implicitHeight: Math.round(26 * root.panelUnit)
            backgroundColor: Qt.alpha(Color.mPrimary, 0.16)
            textColor: Color.mOnSurface
            hoverColor: Color.mHover
            textHoverColor: Color.mOnHover
            onClicked: NotificationService.invokeAction(notificationData.id, modelData.identifier)
          }
        }
      }
    }
  }

  component MediaCard: DashboardCard {
    id: mediaCard

    color: root.musicActive ? Qt.alpha(Color.mSurfaceVariant, 0.9) : Qt.alpha(Color.mSurfaceVariant, 0.82)
    border.color: root.musicActive ? Qt.alpha(Color.mPrimary, 0.32) : Qt.alpha(Color.mOutline, 0.16)
    clip: true

    Behavior on color {
      ColorAnimation { duration: Style.animationNormal; easing.type: Easing.OutCubic }
    }

    Behavior on border.color {
      ColorAnimation { duration: Style.animationNormal; easing.type: Easing.OutCubic }
    }

    Rectangle {
      anchors.fill: parent
      color: Color.mPrimary
      opacity: root.musicActive ? 0.04 : 0
      Behavior on opacity {
        NumberAnimation { duration: Style.animationNormal; easing.type: Easing.OutCubic }
      }
    }

    MusicVisualizer {
      anchors.fill: parent
      anchors.margins: Math.round(4 * root.panelUnit)
      effect: root.mediaVisualizerEffect
      active: root.musicActive
    }

    ColumnLayout {
      anchors.fill: parent
      anchors.margins: Style.marginM
      spacing: Style.marginS

      RowLayout {
        Layout.fillWidth: true
        Layout.fillHeight: true
        spacing: Style.marginM

        NImageRounded {
          id: coverArt
          Layout.preferredWidth: Math.round(70 * root.panelUnit)
          Layout.preferredHeight: Math.round(70 * root.panelUnit)
          radius: Style.radiusS
          imagePath: MediaService.trackArtUrl
          fallbackIcon: "music"
          fallbackIconSize: Style.fontSizeXXL
          borderColor: Qt.alpha(Color.mOutline, 0.18)
          borderWidth: Style.borderS

          property string _lastTitle: MediaService.trackTitle
          on_LastTitleChanged: coverBounce.restart()

          SequentialAnimation on scale {
            id: coverBounce
            running: false
            NumberAnimation { to: 1.04; duration: 150; easing.type: Easing.OutCubic }
            NumberAnimation { to: 1.0; duration: 300; easing.type: Easing.OutBounce }
          }
        }

        ColumnLayout {
          Layout.fillWidth: true
          Layout.alignment: Qt.AlignVCenter
          spacing: Style.marginXXS

          NText {
            text: root.tr("media")
            color: Color.mOnSurfaceVariant
            pointSize: Style.fontSizeXS
            font.weight: Style.fontWeightSemiBold
          }

          NText {
            Layout.fillWidth: true
            text: MediaService.trackTitle || root.tr("nothingPlaying")
            color: Color.mOnSurface
            font.weight: Style.fontWeightSemiBold
            elide: Text.ElideRight
          }

          NText {
            Layout.fillWidth: true
            text: MediaService.trackArtist || MediaService.playerIdentity || ""
            color: Color.mOnSurfaceVariant
            pointSize: Style.fontSizeS
            elide: Text.ElideRight
          }
        }

        RowLayout {
          spacing: Style.marginXS
          Layout.alignment: Qt.AlignVCenter

          NIconButton {
            icon: "player-track-prev"
            baseSize: Math.round(30 * root.panelUnit)
            enabled: MediaService.canGoPrevious
            onClicked: MediaService.previous()
          }

          NIconButton {
            icon: MediaService.isPlaying ? "player-pause" : "player-play"
            baseSize: Math.round(34 * root.panelUnit)
            enabled: MediaService.currentPlayer !== null
            onClicked: MediaService.playPause()
          }

          NIconButton {
            icon: "player-track-next"
            baseSize: Math.round(30 * root.panelUnit)
            enabled: MediaService.canGoNext
            onClicked: MediaService.next()
          }
        }
      }

      Item {
        id: mediaProgressWrapper

        visible: MediaService.currentPlayer !== null && MediaService.trackLength > 0
        Layout.fillWidth: true
        Layout.preferredHeight: visible ? Math.round(28 * root.panelUnit) : 0

        property real localSeekRatio: -1
        property real lastSentSeekRatio: -1
        property real seekEpsilon: 0.01
        property real progressRatio: {
          if (!MediaService.currentPlayer || MediaService.trackLength <= 0)
            return 0;
          const r = MediaService.currentPosition / MediaService.trackLength;
          if (isNaN(r) || !isFinite(r))
            return 0;
          return Math.max(0, Math.min(1, r));
        }

        Timer {
          id: mediaSeekDebounce
          interval: 75
          repeat: false
          onTriggered: {
            if (MediaService.isSeeking && mediaProgressWrapper.localSeekRatio >= 0) {
              const next = Math.max(0, Math.min(1, mediaProgressWrapper.localSeekRatio));
              if (mediaProgressWrapper.lastSentSeekRatio < 0 || Math.abs(next - mediaProgressWrapper.lastSentSeekRatio) >= mediaProgressWrapper.seekEpsilon) {
                MediaService.seekByRatio(next);
                mediaProgressWrapper.lastSentSeekRatio = next;
              }
            }
          }
        }

        ColumnLayout {
          anchors.fill: parent
          spacing: 0

          NSlider {
            id: mediaProgressSlider
            Layout.fillWidth: true
            Layout.preferredHeight: Math.round(16 * root.panelUnit)
            from: 0
            to: 1
            stepSize: 0
            snapAlways: false
            enabled: MediaService.trackLength > 0 && MediaService.canSeek
            heightRatio: 0.36
            value: (!MediaService.isSeeking) ? mediaProgressWrapper.progressRatio : (mediaProgressWrapper.localSeekRatio >= 0 ? mediaProgressWrapper.localSeekRatio : 0)

            onMoved: {
              mediaProgressWrapper.localSeekRatio = value;
              mediaSeekDebounce.restart();
            }

            onPressedChanged: {
              if (pressed) {
                MediaService.isSeeking = true;
                mediaProgressWrapper.localSeekRatio = value;
                MediaService.seekByRatio(value);
                mediaProgressWrapper.lastSentSeekRatio = value;
              } else {
                mediaSeekDebounce.stop();
                MediaService.seekByRatio(value);
                MediaService.isSeeking = false;
                mediaProgressWrapper.localSeekRatio = -1;
                mediaProgressWrapper.lastSentSeekRatio = -1;
              }
            }
          }

          RowLayout {
            Layout.fillWidth: true
            spacing: 0

            NText {
              text: MediaService.positionString || "0:00"
              pointSize: Style.fontSizeXS
              color: Color.mOnSurfaceVariant
              font.family: Settings.data.ui.fontFixed
            }

            Item {
              Layout.fillWidth: true
            }

            NText {
              text: MediaService.lengthString || "0:00"
              pointSize: Style.fontSizeXS
              color: Color.mOnSurfaceVariant
              font.family: Settings.data.ui.fontFixed
              horizontalAlignment: Text.AlignRight
            }
          }
        }
      }
    }
  }

  component MusicVisualizer: Item {
    id: visualizer

    property string effect: "bars"
    property bool active: false
    property var values: SpectrumService.values
    property real phase: 0

    visible: effect !== "none"
    opacity: active ? 1 : 0.24

    Behavior on opacity {
      NumberAnimation { duration: Style.animationNormal; easing.type: Easing.OutCubic }
    }

    onValuesChanged: {
      visualizer.phase += 0.18;
      visualCanvas.requestPaint();
    }

    onEffectChanged: visualCanvas.requestPaint()
    onActiveChanged: visualCanvas.requestPaint()

    function sample(index, fallback) {
      if (!values)
        return fallback;
      const len = values.length;
      if (len === undefined || len === 0)
        return fallback;
      const safeIndex = Math.max(0, Math.min(len - 1, Math.round(index)));
      const value = Number(values[safeIndex] || 0);
      return root.clamp(value, 0, 1);
    }

    function average() {
      if (!values)
        return 0;
      const len = values.length;
      if (len === undefined || len === 0)
        return 0;
      let total = 0;
      for (let i = 0; i < len; i++)
        total += Number(values[i] || 0);
      return root.clamp(total / len, 0, 1);
    }

    function colorToRgba(c, alpha) {
        return "rgba(" + Math.round(c.r * 255) + "," + Math.round(c.g * 255) + "," + Math.round(c.b * 255) + "," + alpha + ")";
    }

    function roundedRect(ctx, x, y, w, h, r) {
      const radius = Math.max(0, Math.min(r, w / 2, h / 2));
      ctx.moveTo(x + radius, y);
      ctx.lineTo(x + w - radius, y);
      ctx.quadraticCurveTo(x + w, y, x + w, y + radius);
      ctx.lineTo(x + w, y + h - radius);
      ctx.quadraticCurveTo(x + w, y + h, x + w - radius, y + h);
      ctx.lineTo(x + radius, y + h);
      ctx.quadraticCurveTo(x, y + h, x, y + h - radius);
      ctx.lineTo(x, y + radius);
      ctx.quadraticCurveTo(x, y, x + radius, y);
    }

    Canvas {
      id: visualCanvas
      anchors.fill: parent
      antialiasing: true

      onPaint: {
        const ctx = getContext("2d");
        ctx.clearRect(0, 0, width, height);
        if (visualizer.effect === "none" || width <= 0 || height <= 0)
          return;

        const t = visualizer.phase;
        const avg = visualizer.average();
        const beat = visualizer.active ? root.clamp(0.25 + avg * 1.8, 0.25, 1.35) : 0.16;
        
        const primary = Color.mPrimary;
        const secondary = Color.mSecondary;
        const tertiary = Color.mTertiary;

        if (visualizer.effect === "bars") {
          const bars = 24;
          const gap = 4;
          const barWidth = Math.max(2, (width - gap * (bars - 1)) / bars);
          for (let i = 0; i < bars; i++) {
            const sampleIndex = (i / Math.max(1, bars - 1)) * ((visualizer.values?.length ?? 1) - 1);
            const level = root.clamp(0.08 + visualizer.sample(sampleIndex, 0) * beat, 0.06, 0.92);
            const h = height * level;
            const x = i * (barWidth + gap);
            const y = height - h;
            
            const grad = ctx.createLinearGradient(x, y, x, height);
            grad.addColorStop(0, visualizer.colorToRgba(primary, 0.08 + level * 0.4));
            grad.addColorStop(1, visualizer.colorToRgba(secondary, 0.08 + level * 0.2));
            ctx.fillStyle = grad;
            
            ctx.beginPath();
            visualizer.roundedRect(ctx, x, y, barWidth, h, barWidth / 2);
            ctx.fill();
            
            ctx.fillStyle = visualizer.colorToRgba(primary, 0.2 + level * 0.5);
            ctx.beginPath();
            ctx.arc(x + barWidth/2, y + barWidth/2, barWidth/2, 0, Math.PI * 2);
            ctx.fill();
          }
          return;
        }

        if (visualizer.effect === "wave") {
          ctx.lineWidth = Math.max(1.5, 2.5 * root.panelUnit);
          
          ctx.strokeStyle = visualizer.colorToRgba(secondary, visualizer.active ? 0.2 : 0.1);
          ctx.beginPath();
          for (let x = 0; x <= width; x += 4) {
            const p = x / width;
            const sampleIndex = p * ((visualizer.values?.length ?? 1) - 1);
            const amp = height * (0.03 + visualizer.sample(sampleIndex, 0) * 0.25 * beat);
            const y = height * 0.5 + Math.sin(p * Math.PI * 3 + t * 0.8) * amp;
            if (x === 0) ctx.moveTo(x, y);
            else ctx.lineTo(x, y);
          }
          ctx.stroke();

          ctx.strokeStyle = visualizer.colorToRgba(primary, visualizer.active ? 0.45 : 0.2);
          ctx.beginPath();
          for (let x = 0; x <= width; x += 4) {
            const p = x / width;
            const sampleIndex = p * ((visualizer.values?.length ?? 1) - 1);
            const amp = height * (0.05 + visualizer.sample(sampleIndex, 0) * 0.36 * beat);
            const y = height * 0.5 + Math.sin(p * Math.PI * 4 + t) * amp;
            if (x === 0) ctx.moveTo(x, y);
            else ctx.lineTo(x, y);
          }
          ctx.stroke();
          
          ctx.lineTo(width, height);
          ctx.lineTo(0, height);
          ctx.closePath();
          const grad = ctx.createLinearGradient(0, height * 0.5, 0, height);
          grad.addColorStop(0, visualizer.colorToRgba(primary, 0.1));
          grad.addColorStop(1, visualizer.colorToRgba(primary, 0.0));
          ctx.fillStyle = grad;
          ctx.fill();
          
          return;
        }

        if (visualizer.effect === "shock") {
          const cx = width * 0.5;
          const cy = height * 0.5;
          const maxR = Math.max(width, height) * 0.9;
          
          for (let i = 0; i < 5; i++) {
            const progress = (t * (0.06 + avg * 0.16) + i * 0.2) % 1;
            const radius = 16 + progress * maxR;
            const colors = [primary, secondary, tertiary];
            const color = colors[i % 3];
            
            ctx.lineWidth = Math.max(1, (1.4 + beat * 2 * (1-progress)) * root.panelUnit);
            
            ctx.strokeStyle = visualizer.colorToRgba(color, (1 - progress) * (visualizer.active ? 0.42 : 0.12));
            ctx.beginPath();
            ctx.arc(cx, cy, radius, 0, Math.PI * 2);
            ctx.stroke();
          }
          return;
        }

        if (visualizer.effect === "pulse") {
          for (let i = 0; i < 38; i++) {
            const sampleIndex = (i / 37) * ((visualizer.values?.length ?? 1) - 1);
            const amp = visualizer.sample(sampleIndex, 0);
            const p = (i * 0.618 + t * 0.03) % 1;
            const x = width * ((i * 37 % 101) / 100);
            const y = height * ((Math.sin(i * 7.3 + t) + 1) / 2);
            const r = 1.2 + 7 * amp * beat;
            
            const colors = [primary, secondary, tertiary];
            const color = colors[i % 3];
            
            if (amp > 0.4 && visualizer.active) {
                for(let j=0; j<5; j++) {
                    const jx = width * (((i+j) * 37 % 101) / 100);
                    const jy = height * ((Math.sin((i+j) * 7.3 + t) + 1) / 2);
                    const dist = Math.sqrt(Math.pow(x-jx, 2) + Math.pow(y-jy, 2));
                    if(dist < 50) {
                        ctx.strokeStyle = visualizer.colorToRgba(color, 0.05 + amp*0.1);
                        ctx.lineWidth = 1;
                        ctx.beginPath();
                        ctx.moveTo(x, y);
                        ctx.lineTo(jx, jy);
                        ctx.stroke();
                    }
                }
            }

            ctx.fillStyle = visualizer.colorToRgba(color, 0.04 + p * 0.1);
            ctx.beginPath();
            ctx.arc(x, y, r * 2.5, 0, Math.PI * 2);
            ctx.fill();

            ctx.fillStyle = visualizer.colorToRgba(color, 0.2 + p * 0.3);
            ctx.beginPath();
            ctx.arc(x, y, r, 0, Math.PI * 2);
            ctx.fill();
          }
          return;
        }
        
        if (visualizer.effect === "nebula") {
           for (let i = 0; i < 6; i++) {
               const sampleIndex = (i / 5) * ((visualizer.values?.length ?? 1) - 1);
               const amp = visualizer.sample(sampleIndex, 0.2);
               const x = width * (0.2 + 0.6 * ((i * 1.618 + t * 0.02) % 1));
               const y = height * (0.2 + 0.6 * ((i * 2.718 + Math.sin(t * 0.05)) % 1));
               const r = Math.max(width, height) * 0.3 * (1 + amp * beat * 0.5);
               
               const colors = [primary, secondary, tertiary];
               const color = colors[i % 3];
               
               const grad = ctx.createRadialGradient(x, y, 0, x, y, r);
               grad.addColorStop(0, visualizer.colorToRgba(color, 0.15 + amp * 0.15));
               grad.addColorStop(1, visualizer.colorToRgba(color, 0));
               
               ctx.fillStyle = grad;
               ctx.beginPath();
               ctx.arc(x, y, r, 0, Math.PI * 2);
               ctx.fill();
           }
           return;
        }
        
        if (visualizer.effect === "aurora") {
            const bands = 3;
            for(let b=0; b<bands; b++) {
                const colors = [primary, secondary, tertiary];
                const color = colors[b % 3];
                
                ctx.beginPath();
                ctx.moveTo(0, height);
                
                for(let x=0; x<=width; x+=10) {
                    const p = x / width;
                    const sampleIndex = p * ((visualizer.values?.length ?? 1) - 1);
                    const amp = visualizer.sample(sampleIndex, 0);
                    
                    const wave1 = Math.sin(p * Math.PI * 2 + t * 0.5 + b * 2);
                    const wave2 = Math.sin(p * Math.PI * 4 - t * 0.3 + b);
                    const y = height * 0.5 + (wave1 * 0.3 + wave2 * 0.2) * height * (1 + amp * beat);
                    
                    ctx.lineTo(x, y);
                }
                
                ctx.lineTo(width, height);
                ctx.closePath();
                
                const grad = ctx.createLinearGradient(0, 0, 0, height);
                grad.addColorStop(0, visualizer.colorToRgba(color, 0));
                grad.addColorStop(0.5, visualizer.colorToRgba(color, 0.1 + b * 0.05 + beat * 0.05));
                grad.addColorStop(1, visualizer.colorToRgba(color, 0.02));
                
                ctx.fillStyle = grad;
                ctx.fill();
            }
            return;
        }
        
        if (visualizer.effect === "constellation") {
            const nodes = 30;
            const points = [];
            for(let i=0; i<nodes; i++) {
                const px = ((i * 137.5) % 100) / 100 * width;
                const py = ((i * 93.1) % 100) / 100 * height;
                points.push({x: px, y: py, i: i});
            }
            
            ctx.lineWidth = 1;
            for(let i=0; i<nodes; i++) {
                const p1 = points[i];
                for(let j=i+1; j<nodes; j++) {
                    const p2 = points[j];
                    const dist = Math.sqrt(Math.pow(p1.x-p2.x, 2) + Math.pow(p1.y-p2.y, 2));
                    if(dist < width * 0.3) {
                        const sampleIndex = ((i+j) / (nodes*2)) * ((visualizer.values?.length ?? 1) - 1);
                        const amp = visualizer.sample(sampleIndex, 0);
                        
                        if(amp > 0.3) {
                            ctx.strokeStyle = visualizer.colorToRgba(secondary, (1 - dist/(width*0.3)) * amp * beat * 0.5);
                            ctx.beginPath();
                            ctx.moveTo(p1.x, p1.y);
                            ctx.lineTo(p2.x, p2.y);
                            ctx.stroke();
                        }
                    }
                }
            }
            
            for(let i=0; i<nodes; i++) {
                const p = points[i];
                const sampleIndex = (i / nodes) * ((visualizer.values?.length ?? 1) - 1);
                const amp = visualizer.sample(sampleIndex, 0);
                
                const r = 1 + amp * 4 * beat;
                ctx.fillStyle = visualizer.colorToRgba(primary, 0.3 + amp * 0.7);
                ctx.beginPath();
                ctx.arc(p.x, p.y, r, 0, Math.PI*2);
                ctx.fill();
            }
            return;
        }
        
        if (visualizer.effect === "radar") {
            const cx = width / 2;
            const cy = height + 10;
            const r = Math.max(width, height);
            
            const sweepAngle = Math.PI + (t * 0.8) % Math.PI;
            
            ctx.beginPath();
            ctx.moveTo(cx, cy);
            ctx.arc(cx, cy, r, sweepAngle - 0.5, sweepAngle);
            ctx.closePath();
            
            ctx.fillStyle = visualizer.colorToRgba(primary, 0.15);
            ctx.fill();
            
            for(let i=0; i<30; i++) {
                const sampleIndex = (i / 30) * ((visualizer.values?.length ?? 1) - 1);
                const amp = visualizer.sample(sampleIndex, 0);
                
                if(amp > 0.4) {
                    const blipAngle = Math.PI + (i / 30) * Math.PI;
                    const blipDist = amp * r * 0.9;
                    const bx = cx + Math.cos(blipAngle) * blipDist;
                    const by = cy + Math.sin(blipAngle) * blipDist;
                    
                    const age = (sweepAngle - blipAngle + Math.PI*2) % (Math.PI*2);
                    if(age < Math.PI) {
                        const alpha = Math.max(0, 1 - age/Math.PI);
                        ctx.fillStyle = visualizer.colorToRgba(tertiary, alpha * beat);
                        ctx.beginPath();
                        ctx.arc(bx, by, 3 + amp*3, 0, Math.PI*2);
                        ctx.fill();
                    }
                }
            }
            
            ctx.strokeStyle = visualizer.colorToRgba(primary, 0.1);
            ctx.lineWidth = 1;
            for(let i=1; i<=3; i++) {
                ctx.beginPath();
                ctx.arc(cx, cy, r * (i/3), Math.PI, Math.PI*2);
                ctx.stroke();
            }
            return;
        }
      }
    }
  }

  component ReactiveRoundedImage: Item {
    id: reactiveImage

    property real radius: 0
    property string imagePath: ""
    property string fallbackIcon: ""
    property real fallbackIconSize: Style.fontSizeXXL
    property bool animatedPlaying: true
    property int imageFillMode: Image.PreserveAspectCrop

    readonly property bool isAnimated: imagePath.toLowerCase().endsWith(".gif")
    readonly property Item imageSource: imageSourceLoader.item
    readonly property bool showFallback: fallbackIcon !== "" && (imagePath === "" || (imageSource && imageSource.status === Image.Error))
    readonly property int status: imageSource ? imageSource.status : Image.Null

    Rectangle {
      anchors.fill: parent
      radius: reactiveImage.radius
      color: Qt.alpha(Color.mSurface, 0.28)
      border.width: Style.borderS
      border.color: Qt.alpha(Color.mOutline, 0.18)

      Loader {
        id: imageSourceLoader
        anchors.fill: parent
        active: reactiveImage.imagePath !== ""
        sourceComponent: reactiveImage.isAnimated ? animatedImageComponent : staticImageComponent
      }

      Component {
        id: staticImageComponent
        Image {
          visible: false
          source: reactiveImage.imagePath
          mipmap: true
          smooth: true
          asynchronous: true
          antialiasing: true
          fillMode: reactiveImage.imageFillMode
        }
      }

      Component {
        id: animatedImageComponent
        AnimatedImage {
          visible: false
          source: reactiveImage.imagePath
          playing: reactiveImage.animatedPlaying
          mipmap: true
          smooth: true
          asynchronous: true
          antialiasing: true
          fillMode: reactiveImage.imageFillMode
        }
      }

      ShaderEffectSource {
        id: safeFallback
        sourceItem: Rectangle {
          width: 1
          height: 1
          color: "transparent"
        }
        visible: false
        live: false
      }

      ShaderEffect {
        anchors.fill: parent
        visible: !reactiveImage.showFallback && reactiveImage.imageSource !== null && reactiveImage.status === Image.Ready
        property var source: reactiveImage.imageSource ?? safeFallback
        property real itemWidth: width
        property real itemHeight: height
        property real sourceWidth: reactiveImage.imageSource?.sourceSize.width ?? 0
        property real sourceHeight: reactiveImage.imageSource?.sourceSize.height ?? 0
        property real cornerRadius: reactiveImage.radius
        property real imageOpacity: 1.0
        property int fillMode: reactiveImage.imageFillMode

        fragmentShader: Qt.resolvedUrl(Quickshell.shellDir + "/Shaders/qsb/rounded_image.frag.qsb")
        supportsAtlasTextures: false
        blending: true
      }

      NIcon {
        anchors.fill: parent
        visible: reactiveImage.showFallback
        icon: reactiveImage.fallbackIcon
        pointSize: reactiveImage.fallbackIconSize
        color: Color.mOnSurfaceVariant
      }
    }
  }

  component CalendarShell: DashboardCard {
    id: calendarShell

    clip: true

    SwipeView {
      id: calendarSwipe
      anchors.fill: parent
      anchors.margins: Style.marginS
      anchors.bottomMargin: Math.round(18 * root.panelUnit)
      currentIndex: 0
      clip: true
      interactive: true

      Item {
        WeatherCard {
          anchors.fill: parent
          forecastDays: 5
          showLocation: false
          radius: Style.radiusS
          color: Qt.alpha(Color.mSurface, 0.42)
          border.color: "transparent"
        }
      }

      CompactCalendarPage {}
    }

    WheelHandler {
      acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
      onWheel: event => {
                 if (event.angleDelta.y > 0)
                   calendarSwipe.currentIndex = Math.max(0, calendarSwipe.currentIndex - 1);
                 else if (event.angleDelta.y < 0)
                   calendarSwipe.currentIndex = Math.min(calendarSwipe.count - 1, calendarSwipe.currentIndex + 1);
                 event.accepted = calendarSwipe.count > 1;
               }
    }

    PageDots {
      anchors.horizontalCenter: parent.horizontalCenter
      anchors.bottom: parent.bottom
      anchors.bottomMargin: Style.marginS
      count: calendarSwipe.count
      currentIndex: calendarSwipe.currentIndex
      onSelected: index => calendarSwipe.currentIndex = index
    }
  }

  component CompactCalendarPage: Item {
    id: compactCalendar

    readonly property var now: Time.now
    property int calendarMonth: now.getMonth()
    property int calendarYear: now.getFullYear()
    readonly property int firstDayOfWeek: Settings.data.location.firstDayOfWeek === -1 ? I18n.locale.firstDayOfWeek : Settings.data.location.firstDayOfWeek

    function navigate(delta) {
      const date = new Date(calendarYear, calendarMonth + delta, 1);
      calendarMonth = date.getMonth();
      calendarYear = date.getFullYear();
    }

    function today() {
      calendarMonth = now.getMonth();
      calendarYear = now.getFullYear();
    }

    function daysModel() {
      const firstOfMonth = new Date(calendarYear, calendarMonth, 1);
      const lastOfMonth = new Date(calendarYear, calendarMonth + 1, 0);
      const daysInMonth = lastOfMonth.getDate();
      const firstOfMonthDayOfWeek = firstOfMonth.getDay();
      const daysBefore = (firstOfMonthDayOfWeek - firstDayOfWeek + 7) % 7;
      const days = [];
      const todayDate = new Date();
      const prevMonth = new Date(calendarYear, calendarMonth, 0);

      for (let i = daysBefore - 1; i >= 0; i--) {
        days.push({
                    "day": prevMonth.getDate() - i,
                    "month": calendarMonth - 1,
                    "year": calendarMonth === 0 ? calendarYear - 1 : calendarYear,
                    "today": false,
                    "currentMonth": false
                  });
      }

      for (let day = 1; day <= daysInMonth; day++) {
        const date = new Date(calendarYear, calendarMonth, day);
        days.push({
                    "day": day,
                    "month": calendarMonth,
                    "year": calendarYear,
                    "today": date.getFullYear() === todayDate.getFullYear() && date.getMonth() === todayDate.getMonth() && date.getDate() === todayDate.getDate(),
                    "currentMonth": true
                  });
      }

      for (let day = 1; days.length < 42; day++) {
        days.push({
                    "day": day,
                    "month": calendarMonth + 1,
                    "year": calendarMonth === 11 ? calendarYear + 1 : calendarYear,
                    "today": false,
                    "currentMonth": false
                  });
      }

      return days;
    }

    ColumnLayout {
      anchors.fill: parent
      anchors.margins: Style.marginM
      spacing: Style.marginS

      RowLayout {
        Layout.fillWidth: true
        Layout.preferredHeight: Math.round(30 * root.panelUnit)
        spacing: Style.marginS

        NText {
          Layout.fillWidth: true
          text: I18n.locale.monthName(compactCalendar.calendarMonth, Locale.LongFormat).toUpperCase() + " " + compactCalendar.calendarYear
          pointSize: Style.fontSizeM
          font.weight: Style.fontWeightBold
          color: Color.mOnSurface
          elide: Text.ElideRight
        }

        NIconButton {
          icon: "chevron-left"
          baseSize: Math.round(28 * root.panelUnit)
          onClicked: compactCalendar.navigate(-1)
        }

        NIconButton {
          icon: "calendar"
          baseSize: Math.round(28 * root.panelUnit)
          onClicked: compactCalendar.today()
        }

        NIconButton {
          icon: "chevron-right"
          baseSize: Math.round(28 * root.panelUnit)
          onClicked: compactCalendar.navigate(1)
        }
      }

      GridLayout {
        Layout.fillWidth: true
        Layout.preferredHeight: Math.round(20 * root.panelUnit)
        columns: 7
        columnSpacing: 0
        rowSpacing: 0

        Repeater {
          model: 7

          NText {
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignHCenter
            text: I18n.locale.dayName((compactCalendar.firstDayOfWeek + index) % 7, Locale.ShortFormat).substring(0, 2).toUpperCase()
            color: Color.mPrimary
            pointSize: Style.fontSizeXS
            font.weight: Style.fontWeightBold
          }
        }
      }

      GridLayout {
        Layout.fillWidth: true
        Layout.fillHeight: true
        columns: 7
        rows: 6
        columnSpacing: Style.marginXXS
        rowSpacing: Style.marginXXS

        Repeater {
          model: compactCalendar.daysModel()

          Item {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.minimumHeight: 0

            Rectangle {
              anchors.centerIn: parent
              width: Math.min(parent.width, parent.height, Math.round(28 * root.panelUnit))
              height: width
              radius: width / 2
              color: modelData.today ? Color.mSecondary : "transparent"

              NText {
                anchors.centerIn: parent
                text: modelData.day
                color: modelData.today ? Color.mOnSecondary : (modelData.currentMonth ? Color.mOnSurface : Color.mOnSurfaceVariant)
                opacity: modelData.currentMonth ? 1 : 0.36
                pointSize: Style.fontSizeS
                font.weight: modelData.today ? Style.fontWeightBold : Style.fontWeightMedium
              }
            }
          }
        }
      }
    }
  }
}
