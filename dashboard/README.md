# Raell Dashboard for Noctalia v5

A modern Luau dashboard for Noctalia v5. The archived QML dashboard is used as
a design reference; the implementation uses the current declarative plugin
runtime, native system statistics and retained `ui.*` trees.

![Raell Dashboard](thumbnail.webp)

## Requirements

- Noctalia **5.0.1 or newer**
- Plugin API **24**

API 24 is intentional: API 22 added relative Luau modules and API 24 added the
direct argv form of `noctalia.runAsync()`. The dashboard does not use features
from unreleased API levels.

## Install

```sh
noctalia msg plugins source add raell-plugins git https://github.com/raellx22/raell-noctalia-plugins
noctalia msg plugins enable raell/dashboard
```

Add `raell/dashboard:bar` to a bar and open the panel with:

```sh
noctalia msg panel-toggle raell/dashboard:dashboard
```

## Design and features

The 1120×700 desktop layout restores the v4 hierarchy with three deliberate
column widths (approximately 300 / 386 / 392 px) instead of three equal widget
stacks. A compact single-column scroll layout is used on smaller outputs.

- **Profile** — name, session, clock and static or animated avatar. When a
  cover is configured, the Profile Compositor restores the banner-backed card.
- **Quick controls** — compact Wi-Fi, Bluetooth, DND, microphone, power,
  caffeine, theme, settings and wallpaper actions.
- **Performance** — CPU, RAM, disk, GPU, temperatures, frequencies, capacity,
  network traffic, retained history graph and detailed disk view.
- **System controls** — small volume, microphone and brightness sliders with
  mute actions. Brightness can use a laptop backlight or DDC/CI monitor.
- **Notifications** — real Noctalia history, application, relative time,
  urgency and active state. Scrolling is contained inside the card.
- **Media** — album art, title, artist, album, progress when the player exposes
  duration, position and previous/play/next controls.
- **Capture** — area GIF/MP4 recording plus Noctalia's native area and
  fullscreen screenshots and wallpaper panel.
- **Weather and calendar** — explicit weather/calendar state, five-day
  forecast and monthly calendar; the old scroll-as-pager workaround is gone.
- **Localisation** — English, Portuguese and Brazilian Portuguese.

## Architecture

`panel.luau` only coordinates state, routes, desktop/responsive assembly and
the panel lifecycle. UI and data responsibilities are separated:

```text
dashboard/
├── panel.luau                  # routing, columns, lifecycle, frame tick
├── service.luau                # collector/action orchestrator
├── bar.luau
├── components/                 # profile, controls, performance, media, …
├── services/                   # stats, devices, media, weather, capture, …
├── lib/                        # formatting, theme, UI and process helpers
└── scripts/capture.sh
```

Collectors prefer the native Noctalia runtime. External processes that remain
necessary run asynchronously with argv arrays; shell is retained only for the
recording workflow, where process supervision and conversion are required.

## Profile Compositor

In Noctalia 5.0.1, `ui.image` is still a leaf node: it cannot contain the avatar
and text, and `ui.row`/`ui.column` do not provide image backgrounds or stacking.
The compositor therefore builds a small 300×132 image containing:

- cover crop and dark readability overlay;
- circular avatar and border;
- profile name, session and clock.

FFmpeg preprocessing is asynchronous. Static inputs produce one cached frame;
animated avatar/cover inputs produce at most 80 cached PNG frames at 8 FPS.
The source images are decoded again only when their path, size or modification
time changes. Theme, identity and minute changes invalidate only the relevant
cache pass. FFmpeg is never run once per displayed frame, and the panel enables
frame ticks only while an animated result is active.

Fallbacks are independent:

- no cover: render the normal native Profile Card;
- static cover: compose one frame;
- GIF cover/avatar: preprocess and animate cached frames;
- missing FFmpeg or failed cache: keep the native card and show the cover as a
  secondary thumbnail;
- missing/invalid avatar: use the profile glyph.

## Optional tools

The dashboard remains usable when optional tools are absent.

| Tool | Feature |
| --- | --- |
| `ffmpeg` | Profile composition/GIF frames and GIF recording conversion |
| `playerctl` | MPRIS metadata and media transport |
| `wpctl` | PipeWire volume and microphone readback |
| `brightnessctl` | Laptop backlight readback (when class is `backlight`) |
| `ddcutil` | External-monitor brightness fallback |
| `slurp`, `wf-recorder` | Region selection and GIF/MP4 recording |

Screenshots use Noctalia's native `screenshot-region` and
`screenshot-fullscreen` actions, so this plugin no longer builds a
compositor-specific `grim | wl-copy` pipeline.

## Remaining differences from v4

The v5 API does not expose per-application PipeWire streams, the old custom
audio spectrum, active-window usage tracking, arbitrary QML canvas effects or
stacked declarative images. The Profile Compositor covers the most visible
stacking gap without adding a runtime dependency beyond optional FFmpeg. Other
effects use current palette roles, translucent surfaces, borders and
separators instead of fragile QML emulation.

Noctalia's own internal toasts are not persisted in notification history, so
the list contains notifications supplied by real applications.
