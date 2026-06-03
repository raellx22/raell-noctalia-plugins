import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.Commons
import qs.Services.UI
import qs.Widgets

ColumnLayout {
  id: root

  property var pluginApi: null
  property var cfg: pluginApi?.pluginSettings || ({})
  property var defaults: pluginApi?.manifest?.metadata?.defaultSettings || ({})

  property string editAvatarPath: cfg.avatarPath ?? defaults.avatarPath ?? ""
  property bool editPanelDetached: cfg.panelDetached ?? defaults.panelDetached ?? true
  property string editPanelPosition: cfg.panelPosition ?? defaults.panelPosition ?? "center"
  property bool editFollowBarEdge: cfg.followBarEdge ?? defaults.followBarEdge ?? true
  property int editPanelWidth: cfg.panelWidth ?? defaults.panelWidth ?? 1120
  property int editPanelHeight: cfg.panelHeight ?? defaults.panelHeight ?? 700
  property real editPanelScale: cfg.panelScale ?? defaults.panelScale ?? 1
  property string editMediaVisualizerEffect: cfg.mediaVisualizerEffect ?? defaults.mediaVisualizerEffect ?? "bars"
  property string editAudioSliderEffect: cfg.audioSliderEffect ?? defaults.audioSliderEffect ?? "wave"
  property string editMicrophoneSliderEffect: cfg.microphoneSliderEffect ?? defaults.microphoneSliderEffect ?? "pulse"
  property string editAvatarMusicEffect: cfg.avatarMusicEffect ?? defaults.avatarMusicEffect ?? "ring"
  property string editAvatarShape: cfg.avatarShape ?? defaults.avatarShape ?? "circle"
  property string editProfileDanceGifPath: cfg.profileDanceGifPath ?? defaults.profileDanceGifPath ?? ""
  property bool editShowProfileDanceGif: cfg.showProfileDanceGif ?? defaults.showProfileDanceGif ?? true
  property bool editShowProfileWallpaper: cfg.showProfileWallpaper ?? defaults.showProfileWallpaper ?? true
  property bool editShowBarMediaInfo: cfg.showBarMediaInfo ?? defaults.showBarMediaInfo ?? true
  property bool editBarMediaShowWhenPaused: cfg.barMediaShowWhenPaused ?? defaults.barMediaShowWhenPaused ?? false
  property bool editBarMediaShowAlbumArt: cfg.barMediaShowAlbumArt ?? defaults.barMediaShowAlbumArt ?? true
  property bool editBarMediaShowVisualizer: cfg.barMediaShowVisualizer ?? defaults.barMediaShowVisualizer ?? true
  property string editBarMediaVisualizerType: cfg.barMediaVisualizerType ?? defaults.barMediaVisualizerType ?? "linear"
  property bool editBarMediaShowProgressRing: cfg.barMediaShowProgressRing ?? defaults.barMediaShowProgressRing ?? true
  property bool editBarMediaShowArtistFirst: cfg.barMediaShowArtistFirst ?? defaults.barMediaShowArtistFirst ?? true
  property string editBarMediaScrollingMode: cfg.barMediaScrollingMode ?? defaults.barMediaScrollingMode ?? "hover"
  property string editBarMediaLayout: cfg.barMediaLayout ?? defaults.barMediaLayout ?? "auto"
  property int editBarMediaMaxWidth: cfg.barMediaMaxWidth ?? defaults.barMediaMaxWidth ?? 170
  property bool editBarMediaUseFixedWidth: cfg.barMediaUseFixedWidth ?? defaults.barMediaUseFixedWidth ?? false
  property string editBarMediaTextColor: cfg.barMediaTextColor ?? defaults.barMediaTextColor ?? "none"
  property bool editShowNotifications: cfg.showNotifications ?? defaults.showNotifications ?? true
  property bool editShowMedia: cfg.showMedia ?? defaults.showMedia ?? true
  property bool editShowCalendar: cfg.showCalendar ?? defaults.showCalendar ?? true
  property bool editShowRecordingCard: cfg.showRecordingCard ?? defaults.showRecordingCard ?? true
  property string editIconName: cfg.iconName ?? defaults.iconName ?? "layout-dashboard"
  property string pendingImageTarget: ""

  spacing: Style.marginM

  NText {
    text: pluginApi?.tr("settings.panelBehavior")
    pointSize: Style.fontSizeM
    font.weight: Style.fontWeightBold
    color: Color.mOnSurface
  }

  NToggle {
    Layout.fillWidth: true
    label: pluginApi?.tr("settings.panelDetached")
    description: pluginApi?.tr("settings.panelDetachedDesc")
    checked: root.editPanelDetached
    onToggled: checked => root.editPanelDetached = checked
    defaultValue: defaults.panelDetached ?? true
  }

  NToggle {
    Layout.fillWidth: true
    visible: !root.editPanelDetached
    label: pluginApi?.tr("settings.followBarEdge")
    description: pluginApi?.tr("settings.followBarEdgeDesc")
    checked: root.editFollowBarEdge
    onToggled: checked => root.editFollowBarEdge = checked
    defaultValue: defaults.followBarEdge ?? true
  }

  NComboBox {
    Layout.fillWidth: true
    visible: root.editPanelDetached || !root.editFollowBarEdge
    label: pluginApi?.tr("settings.panelPosition")
    description: pluginApi?.tr("settings.panelPositionDesc")
    model: [
      {
        "key": "left",
        "name": pluginApi?.tr("settings.panelPositionLeft")
      },
      {
        "key": "center",
        "name": pluginApi?.tr("settings.panelPositionCenter")
      },
      {
        "key": "right",
        "name": pluginApi?.tr("settings.panelPositionRight")
      },
      {
        "key": "top",
        "name": pluginApi?.tr("settings.panelPositionTop")
      },
      {
        "key": "bottom",
        "name": pluginApi?.tr("settings.panelPositionBottom")
      }
    ]
    currentKey: root.editPanelPosition
    onSelected: key => root.editPanelPosition = key
    defaultValue: defaults.panelPosition ?? "center"
  }

  ColumnLayout {
    Layout.fillWidth: true
    spacing: Style.marginS

    NLabel {
      label: pluginApi?.tr("settings.panelWidth") + ": " + root.editPanelWidth + "px"
      description: pluginApi?.tr("settings.panelWidthDesc")
    }

    NSlider {
      Layout.fillWidth: true
      from: 760
      to: 1320
      stepSize: 10
      value: root.editPanelWidth
      onMoved: root.editPanelWidth = Math.round(value)
    }

    NLabel {
      label: pluginApi?.tr("settings.panelHeight") + ": " + root.editPanelHeight + "px"
      description: pluginApi?.tr("settings.panelHeightDesc")
    }

    NSlider {
      Layout.fillWidth: true
      from: 560
      to: 860
      stepSize: 10
      value: root.editPanelHeight
      onMoved: root.editPanelHeight = Math.round(value)
    }
  }

  NDivider {
    Layout.fillWidth: true
    Layout.topMargin: Style.marginM
    Layout.bottomMargin: Style.marginM
  }

  NText {
    text: pluginApi?.tr("settings.appearance")
    pointSize: Style.fontSizeM
    font.weight: Style.fontWeightBold
    color: Color.mOnSurface
  }

  NTextInputButton {
    Layout.fillWidth: true
    label: pluginApi?.tr("settings.avatarPath")
    description: pluginApi?.tr("settings.avatarPathDesc")
    placeholderText: "~/Pictures/profile.gif"
    text: root.editAvatarPath
    buttonIcon: "photo"
    buttonTooltip: pluginApi?.tr("settings.chooseImageFile")
    onInputTextChanged: text => root.editAvatarPath = text
    onButtonClicked: root.openImagePicker("avatar")
  }

  NToggle {
    Layout.fillWidth: true
    label: pluginApi?.tr("settings.showProfileWallpaper")
    description: pluginApi?.tr("settings.showProfileWallpaperDesc")
    checked: root.editShowProfileWallpaper
    onToggled: checked => root.editShowProfileWallpaper = checked
    defaultValue: defaults.showProfileWallpaper ?? true
  }

  NComboBox {
    Layout.fillWidth: true
    label: pluginApi?.tr("settings.avatarShape")
    description: pluginApi?.tr("settings.avatarShapeDesc")
    model: [
      {
        "key": "circle",
        "name": pluginApi?.tr("settings.avatarShapeCircle")
      },
      {
        "key": "rounded",
        "name": pluginApi?.tr("settings.avatarShapeRounded")
      }
    ]
    currentKey: root.editAvatarShape
    onSelected: key => root.editAvatarShape = key
    defaultValue: defaults.avatarShape ?? "circle"
  }

  ColumnLayout {
    Layout.fillWidth: true
    spacing: Style.marginS

    NLabel {
      label: pluginApi?.tr("settings.panelScale") + ": " + Math.round(root.editPanelScale * 100) + "%"
      description: pluginApi?.tr("settings.panelScaleDesc")
    }

    NSlider {
      Layout.fillWidth: true
      from: 0.75
      to: 1.25
      stepSize: 0.01
      value: root.editPanelScale
      onMoved: root.editPanelScale = value
    }
  }

  NTextInput {
    Layout.fillWidth: true
    label: pluginApi?.tr("settings.iconName")
    description: pluginApi?.tr("settings.iconNameDesc")
    placeholderText: "layout-dashboard"
    text: root.editIconName
    onTextChanged: root.editIconName = text
  }

  NDivider {
    Layout.fillWidth: true
    Layout.topMargin: Style.marginM
    Layout.bottomMargin: Style.marginM
  }

  NText {
    text: pluginApi?.tr("settings.musicReactivity")
    pointSize: Style.fontSizeM
    font.weight: Style.fontWeightBold
    color: Color.mOnSurface
  }

  NLabel {
    Layout.fillWidth: true
    label: pluginApi?.tr("settings.dashboardMusicEffects")
    description: pluginApi?.tr("settings.dashboardMusicEffectsDesc")
  }

  NComboBox {
    Layout.fillWidth: true
    label: pluginApi?.tr("settings.mediaVisualizerEffect")
    description: pluginApi?.tr("settings.mediaVisualizerEffectDesc")
    model: [
      {
        "key": "none",
        "name": pluginApi?.tr("settings.visualizerNone")
      },
      {
        "key": "bars",
        "name": pluginApi?.tr("settings.visualizerBars")
      },
      {
        "key": "wave",
        "name": pluginApi?.tr("settings.visualizerWave")
      },
      {
        "key": "shock",
        "name": pluginApi?.tr("settings.visualizerShock")
      },
      {
        "key": "pulse",
        "name": pluginApi?.tr("settings.visualizerPulse")
      },
      {
        "key": "nebula",
        "name": pluginApi?.tr("settings.visualizerNebula")
      },
      {
        "key": "aurora",
        "name": pluginApi?.tr("settings.visualizerAurora")
      },
      {
        "key": "constellation",
        "name": pluginApi?.tr("settings.visualizerConstellation")
      },
      {
        "key": "radar",
        "name": pluginApi?.tr("settings.visualizerRadar")
      }
    ]
    currentKey: root.editMediaVisualizerEffect
    onSelected: key => root.editMediaVisualizerEffect = key
    defaultValue: defaults.mediaVisualizerEffect ?? "bars"
  }

  NComboBox {
    Layout.fillWidth: true
    label: pluginApi?.tr("settings.audioSliderEffect")
    description: pluginApi?.tr("settings.audioSliderEffectDesc")
    model: [
      {
        "key": "none",
        "name": pluginApi?.tr("settings.sliderEffectNone")
      },
      {
        "key": "wave",
        "name": pluginApi?.tr("settings.sliderEffectWave")
      },
      {
        "key": "zigzag",
        "name": pluginApi?.tr("settings.sliderEffectZigzag")
      },
      {
        "key": "pulse",
        "name": pluginApi?.tr("settings.sliderEffectPulse")
      },
      {
        "key": "bars",
        "name": pluginApi?.tr("settings.sliderEffectBars")
      }
    ]
    currentKey: root.editAudioSliderEffect
    onSelected: key => root.editAudioSliderEffect = key
    defaultValue: defaults.audioSliderEffect ?? "wave"
  }

  NComboBox {
    Layout.fillWidth: true
    label: pluginApi?.tr("settings.microphoneSliderEffect")
    description: pluginApi?.tr("settings.microphoneSliderEffectDesc")
    model: [
      {
        "key": "none",
        "name": pluginApi?.tr("settings.sliderEffectNone")
      },
      {
        "key": "wave",
        "name": pluginApi?.tr("settings.sliderEffectWave")
      },
      {
        "key": "zigzag",
        "name": pluginApi?.tr("settings.sliderEffectZigzag")
      },
      {
        "key": "pulse",
        "name": pluginApi?.tr("settings.sliderEffectPulse")
      },
      {
        "key": "bars",
        "name": pluginApi?.tr("settings.sliderEffectBars")
      }
    ]
    currentKey: root.editMicrophoneSliderEffect
    onSelected: key => root.editMicrophoneSliderEffect = key
    defaultValue: defaults.microphoneSliderEffect ?? "pulse"
  }

  NComboBox {
    Layout.fillWidth: true
    label: pluginApi?.tr("settings.avatarMusicEffect")
    description: pluginApi?.tr("settings.avatarMusicEffectDesc")
    model: [
      {
        "key": "none",
        "name": pluginApi?.tr("settings.avatarEffectNone")
      },
      {
        "key": "ring",
        "name": pluginApi?.tr("settings.avatarEffectRing")
      },
      {
        "key": "morph",
        "name": pluginApi?.tr("settings.avatarEffectMorph")
      },
      {
        "key": "both",
        "name": pluginApi?.tr("settings.avatarEffectBoth")
      },
      {
        "key": "glow",
        "name": pluginApi?.tr("settings.avatarEffectGlow")
      },
      {
        "key": "orbit",
        "name": pluginApi?.tr("settings.avatarEffectOrbit")
      },
      {
        "key": "studio",
        "name": pluginApi?.tr("settings.avatarEffectStudio")
      }
    ]
    currentKey: root.editAvatarMusicEffect
    onSelected: key => root.editAvatarMusicEffect = key
    defaultValue: defaults.avatarMusicEffect ?? "ring"
  }

  NTextInputButton {
    Layout.fillWidth: true
    label: pluginApi?.tr("settings.profileDanceGifPath")
    description: pluginApi?.tr("settings.profileDanceGifPathDesc")
    placeholderText: "~/Pictures/dance.gif"
    text: root.editProfileDanceGifPath
    buttonIcon: "photo"
    buttonTooltip: pluginApi?.tr("settings.chooseImageFile")
    onInputTextChanged: text => root.editProfileDanceGifPath = text
    onButtonClicked: root.openImagePicker("dance")
  }

  NToggle {
    Layout.fillWidth: true
    label: pluginApi?.tr("settings.showProfileDanceGif")
    checked: root.editShowProfileDanceGif
    onToggled: checked => root.editShowProfileDanceGif = checked
    defaultValue: defaults.showProfileDanceGif ?? true
  }

  NDivider {
    Layout.fillWidth: true
    Layout.topMargin: Style.marginS
    Layout.bottomMargin: Style.marginS
  }

  NLabel {
    Layout.fillWidth: true
    label: pluginApi?.tr("settings.barMediaWidget")
    description: pluginApi?.tr("settings.barMediaWidgetDesc")
  }

  NToggle {
    Layout.fillWidth: true
    label: pluginApi?.tr("settings.showBarMediaInfo")
    description: pluginApi?.tr("settings.showBarMediaInfoDesc")
    checked: root.editShowBarMediaInfo
    onToggled: checked => root.editShowBarMediaInfo = checked
    defaultValue: defaults.showBarMediaInfo ?? true
  }

  NToggle {
    Layout.fillWidth: true
    visible: root.editShowBarMediaInfo
    label: pluginApi?.tr("settings.barMediaShowWhenPaused")
    description: pluginApi?.tr("settings.barMediaShowWhenPausedDesc")
    checked: root.editBarMediaShowWhenPaused
    onToggled: checked => root.editBarMediaShowWhenPaused = checked
    defaultValue: defaults.barMediaShowWhenPaused ?? false
  }

  NToggle {
    Layout.fillWidth: true
    visible: root.editShowBarMediaInfo
    label: pluginApi?.tr("settings.barMediaShowAlbumArt")
    description: pluginApi?.tr("settings.barMediaShowAlbumArtDesc")
    checked: root.editBarMediaShowAlbumArt
    onToggled: checked => root.editBarMediaShowAlbumArt = checked
    defaultValue: defaults.barMediaShowAlbumArt ?? true
  }

  NToggle {
    Layout.fillWidth: true
    visible: root.editShowBarMediaInfo
    label: pluginApi?.tr("settings.barMediaShowProgressRing")
    description: pluginApi?.tr("settings.barMediaShowProgressRingDesc")
    checked: root.editBarMediaShowProgressRing
    onToggled: checked => root.editBarMediaShowProgressRing = checked
    defaultValue: defaults.barMediaShowProgressRing ?? true
  }

  NToggle {
    Layout.fillWidth: true
    visible: root.editShowBarMediaInfo
    label: pluginApi?.tr("settings.barMediaShowVisualizer")
    description: pluginApi?.tr("settings.barMediaShowVisualizerDesc")
    checked: root.editBarMediaShowVisualizer
    onToggled: checked => root.editBarMediaShowVisualizer = checked
    defaultValue: defaults.barMediaShowVisualizer ?? true
  }

  NComboBox {
    Layout.fillWidth: true
    visible: root.editShowBarMediaInfo && root.editBarMediaShowVisualizer
    label: pluginApi?.tr("settings.barMediaVisualizerType")
    description: pluginApi?.tr("settings.barMediaVisualizerTypeDesc")
    model: [
      {
        "key": "linear",
        "name": pluginApi?.tr("settings.barVisualizerLinear")
      },
      {
        "key": "mirrored",
        "name": pluginApi?.tr("settings.barVisualizerMirrored")
      },
      {
        "key": "wave",
        "name": pluginApi?.tr("settings.barVisualizerWave")
      }
    ]
    currentKey: root.editBarMediaVisualizerType
    onSelected: key => root.editBarMediaVisualizerType = key
    defaultValue: defaults.barMediaVisualizerType ?? "linear"
  }

  NToggle {
    Layout.fillWidth: true
    visible: root.editShowBarMediaInfo
    label: pluginApi?.tr("settings.barMediaShowArtistFirst")
    description: pluginApi?.tr("settings.barMediaShowArtistFirstDesc")
    checked: root.editBarMediaShowArtistFirst
    onToggled: checked => root.editBarMediaShowArtistFirst = checked
    defaultValue: defaults.barMediaShowArtistFirst ?? true
  }

  NComboBox {
    Layout.fillWidth: true
    visible: root.editShowBarMediaInfo
    label: pluginApi?.tr("settings.barMediaLayout")
    description: pluginApi?.tr("settings.barMediaLayoutDesc")
    model: [
      {
        "key": "auto",
        "name": pluginApi?.tr("settings.barMediaLayoutAuto")
      },
      {
        "key": "media-left",
        "name": pluginApi?.tr("settings.barMediaLayoutLeft")
      },
      {
        "key": "media-right",
        "name": pluginApi?.tr("settings.barMediaLayoutRight")
      }
    ]
    currentKey: root.editBarMediaLayout
    onSelected: key => root.editBarMediaLayout = key
    defaultValue: defaults.barMediaLayout ?? "auto"
  }

  NComboBox {
    Layout.fillWidth: true
    visible: root.editShowBarMediaInfo
    label: pluginApi?.tr("settings.barMediaScrollingMode")
    description: pluginApi?.tr("settings.barMediaScrollingModeDesc")
    model: [
      {
        "key": "always",
        "name": pluginApi?.tr("settings.scrollingAlways")
      },
      {
        "key": "hover",
        "name": pluginApi?.tr("settings.scrollingHover")
      },
      {
        "key": "never",
        "name": pluginApi?.tr("settings.scrollingNever")
      }
    ]
    currentKey: root.editBarMediaScrollingMode
    onSelected: key => root.editBarMediaScrollingMode = key
    defaultValue: defaults.barMediaScrollingMode ?? "hover"
  }

  ColumnLayout {
    Layout.fillWidth: true
    visible: root.editShowBarMediaInfo
    spacing: Style.marginS

    NLabel {
      label: pluginApi?.tr("settings.barMediaMaxWidth") + ": " + root.editBarMediaMaxWidth + "px"
      description: pluginApi?.tr("settings.barMediaMaxWidthDesc")
    }

    NSlider {
      Layout.fillWidth: true
      from: 90
      to: 260
      stepSize: 5
      value: root.editBarMediaMaxWidth
      onMoved: root.editBarMediaMaxWidth = Math.round(value)
    }
  }

  NToggle {
    Layout.fillWidth: true
    visible: root.editShowBarMediaInfo
    label: pluginApi?.tr("settings.barMediaUseFixedWidth")
    description: pluginApi?.tr("settings.barMediaUseFixedWidthDesc")
    checked: root.editBarMediaUseFixedWidth
    onToggled: checked => root.editBarMediaUseFixedWidth = checked
    defaultValue: defaults.barMediaUseFixedWidth ?? false
  }

  NColorChoice {
    visible: root.editShowBarMediaInfo
    currentKey: root.editBarMediaTextColor
    onSelected: key => root.editBarMediaTextColor = key
    defaultValue: defaults.barMediaTextColor ?? "none"
  }

  NDivider {
    Layout.fillWidth: true
    Layout.topMargin: Style.marginM
    Layout.bottomMargin: Style.marginM
  }

  NText {
    text: pluginApi?.tr("settings.sections")
    pointSize: Style.fontSizeM
    font.weight: Style.fontWeightBold
    color: Color.mOnSurface
  }

  NToggle {
    Layout.fillWidth: true
    label: pluginApi?.tr("settings.showNotifications")
    checked: root.editShowNotifications
    onToggled: checked => root.editShowNotifications = checked
  }

  NToggle {
    Layout.fillWidth: true
    label: pluginApi?.tr("settings.showMedia")
    checked: root.editShowMedia
    onToggled: checked => root.editShowMedia = checked
  }

  NToggle {
    Layout.fillWidth: true
    label: pluginApi?.tr("settings.showCalendar")
    checked: root.editShowCalendar
    onToggled: checked => root.editShowCalendar = checked
  }

  NToggle {
    Layout.fillWidth: true
    label: pluginApi?.tr("settings.showRecordingCard")
    checked: root.editShowRecordingCard
    onToggled: checked => root.editShowRecordingCard = checked
  }

  function saveSettings() {
    if (!pluginApi) {
      Logger.e("RaellDashboard", "Cannot save settings: pluginApi is null");
      return;
    }

    pluginApi.pluginSettings.avatarPath = root.editAvatarPath;
    pluginApi.pluginSettings.panelDetached = root.editPanelDetached;
    pluginApi.pluginSettings.panelPosition = root.editPanelPosition;
    pluginApi.pluginSettings.followBarEdge = root.editFollowBarEdge;
    pluginApi.pluginSettings.panelWidth = root.editPanelWidth;
    pluginApi.pluginSettings.panelHeight = root.editPanelHeight;
    pluginApi.pluginSettings.panelScale = root.editPanelScale;
    pluginApi.pluginSettings.mediaVisualizerEffect = root.editMediaVisualizerEffect;
    pluginApi.pluginSettings.audioSliderEffect = root.editAudioSliderEffect;
    pluginApi.pluginSettings.microphoneSliderEffect = root.editMicrophoneSliderEffect;
    pluginApi.pluginSettings.avatarMusicEffect = root.editAvatarMusicEffect;
    pluginApi.pluginSettings.avatarShape = root.editAvatarShape;
    pluginApi.pluginSettings.profileDanceGifPath = root.editProfileDanceGifPath;
    pluginApi.pluginSettings.showProfileDanceGif = root.editShowProfileDanceGif;
    pluginApi.pluginSettings.showProfileWallpaper = root.editShowProfileWallpaper;
    pluginApi.pluginSettings.showBarMediaInfo = root.editShowBarMediaInfo;
    pluginApi.pluginSettings.barMediaShowWhenPaused = root.editBarMediaShowWhenPaused;
    pluginApi.pluginSettings.barMediaShowAlbumArt = root.editBarMediaShowAlbumArt;
    pluginApi.pluginSettings.barMediaShowVisualizer = root.editBarMediaShowVisualizer;
    pluginApi.pluginSettings.barMediaVisualizerType = root.editBarMediaVisualizerType;
    pluginApi.pluginSettings.barMediaShowProgressRing = root.editBarMediaShowProgressRing;
    pluginApi.pluginSettings.barMediaShowArtistFirst = root.editBarMediaShowArtistFirst;
    pluginApi.pluginSettings.barMediaScrollingMode = root.editBarMediaScrollingMode;
    pluginApi.pluginSettings.barMediaLayout = root.editBarMediaLayout;
    pluginApi.pluginSettings.barMediaMaxWidth = root.editBarMediaMaxWidth;
    pluginApi.pluginSettings.barMediaUseFixedWidth = root.editBarMediaUseFixedWidth;
    pluginApi.pluginSettings.barMediaTextColor = root.editBarMediaTextColor;
    pluginApi.pluginSettings.showNotifications = root.editShowNotifications;
    pluginApi.pluginSettings.showMedia = root.editShowMedia;
    pluginApi.pluginSettings.showCalendar = root.editShowCalendar;
    pluginApi.pluginSettings.showRecordingCard = root.editShowRecordingCard;
    pluginApi.pluginSettings.iconName = root.editIconName;
    delete pluginApi.pluginSettings.attachmentStyle;
    delete pluginApi.pluginSettings.recordingDir;
    pluginApi.saveSettings();

    Logger.i("RaellDashboard", "Settings saved");
  }

  function pickerInitialPath(path) {
    const resolved = Settings.preprocessPath(path || "");
    const slash = resolved.lastIndexOf("/");
    if (slash > 0)
      return resolved.substring(0, slash);
    return Quickshell.env("HOME") || "/home";
  }

  function openImagePicker(target) {
    root.pendingImageTarget = target;
    const currentPath = target === "dance" ? root.editProfileDanceGifPath : root.editAvatarPath;
    imagePicker.initialPath = root.pickerInitialPath(currentPath);
    imagePicker.openFilePicker();
  }

  NFilePicker {
    id: imagePicker
    title: pluginApi?.tr("settings.chooseImageFile")
    selectionMode: "files"
    nameFilters: ImageCacheService.extendedImageFilters
    initialPath: Quickshell.env("HOME") || "/home"
    onAccepted: paths => {
      if (!paths || paths.length === 0)
        return;
      if (root.pendingImageTarget === "dance")
        root.editProfileDanceGifPath = paths[0];
      else
        root.editAvatarPath = paths[0];
    }
  }
}
