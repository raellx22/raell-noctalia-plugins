# Raell Noctalia Plugins

Personal plugins for Noctalia Shell.

## Noctalia v5

Add the repository as a source, then enable **Raell Dashboard**. The v5 plugin is in `dashboard/`; use:

```sh
noctalia msg plugins source add raell-plugins git https://github.com/raellx22/raell-noctalia-plugins
noctalia msg plugins enable raell/dashboard
```

Add `raell/dashboard:bar` to a bar and open its panel with:

```sh
noctalia msg panel-toggle raell/dashboard:dashboard
```

## Noctalia v4

The QML plugins remain in `raell-dashboard/` and `folder-color-sync/` for archived Noctalia Shell v4 installs.

## Plugins

- `raell/dashboard`: Noctalia v5 dashboard panel and bar widget. See [`dashboard/README.md`](dashboard/README.md) for optional tools and v5 API limitations.
- `raell-dashboard`: archived Noctalia v4 QML dashboard.
- `folder-color-sync`: archived Noctalia v4 plugin that synchronizes GTK folder icon colors with the active Noctalia palette.
