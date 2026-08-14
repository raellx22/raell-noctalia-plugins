# Raell Dashboard for Noctalia v5

Luau port of the Raell Dashboard, rebuilt for the Noctalia v5 plugin API.

![Raell Dashboard](thumbnail.webp)

## Install

Add this repository as a plugin source, then enable the plugin:

```sh
noctalia msg plugins source add raell-plugins git https://github.com/raellx22/raell-noctalia-plugins
noctalia msg plugins enable raell/dashboard
```

Open the panel, and optionally add the `raell/dashboard:bar` widget to a bar from
Noctalia's bar settings:

```sh
noctalia msg panel-toggle raell/dashboard:dashboard
```

## Included

- **Profile** – avatar, identity, desktop session, and clock in one compact band, with
  an optional cover image beside it. Local animated GIFs are supported for both.
- **Quick controls** – Wi-Fi, Bluetooth, Do Not Disturb, microphone mute, power profile,
  caffeine, theme toggle, and a shortcut to the plugin's own settings.
- **Performance** – live CPU, RAM, disk, and GPU cards with temperature, frequency and
  capacity, current network traffic, and a CPU/RAM history graph. The full physical-disk
  list lives in the performance detail view.
- **System controls** – output volume, microphone, and brightness sliders with mute
  toggles, driven through Noctalia IPC.
- **Notifications** – a real list of the host's notifications with app name, icon,
  relative time, summary, and body. Active entries are highlighted, and the card links to
  Noctalia's notification center. Read from Noctalia's own notification history, so it
  stays in sync with the shell.
- **Media** – title, artist, album, local/remote album art, elapsed-time progress, and
  previous/play/next controls through `playerctl`.
- **Capture** – area GIF and MP4 recording, area and full-screen screenshots, plus a
  shortcut to Noctalia's native wallpaper panel.
- **Weather and calendar** – a shared region paged with the mouse wheel: a compact
  Open-Meteo current-conditions face with a five-day forecast, and a monthly calendar
  grid. Detail views expand both.
- **Localisation** – English and Portuguese (`pt`, `pt-BR`).

## Settings

Configure the plugin from Noctalia's settings (Plugins → Raell Dashboard): profile name,
avatar and cover image paths, media visibility, weather (latitude, longitude, label,
refresh interval), physical-disk visibility, capture tools, and temperature display.

Weather is off by default; enable it and set your coordinates to populate the card.

## Optional external tools

The panel stays usable when these are absent — each feature degrades on its own instead
of breaking the panel. Install only what you use:

| Tool | Used for |
| --- | --- |
| `playerctl` | media metadata and transport controls |
| `wpctl` (WirePlumber) | volume and microphone readback |
| `brightnessctl` | brightness readback |
| `grim`, `slurp`, `wl-clipboard` | screenshots and area selection |
| `wf-recorder` | area GIF/MP4 recording |
| `ffmpeg` | GIF/MP4 conversion and animated profile GIF frames |

## v4 features with no v5 equivalent

The v5 declarative plugin UI has no public API for these, and the port does not emulate
them with compositor-specific or fragile workarounds:

- **Cover as the card background.** v4 painted the profile cover behind the avatar and
  text. The v5 UI tree has no stacking (`image` nodes cannot have children), so the cover
  sits beside the identity in the same band instead.
- **Per-application PipeWire streams** and panel **audio-spectrum** visualisers.
- **Active-window usage tracking.**
- **Custom blur and gradient borders.**

Note that Noctalia does not persist its own internal toasts to notification history, so
the notification list shows notifications from real applications.
