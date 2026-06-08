# Folder Color Sync

Folder Color Sync is a Noctalia v4 plugin that synchronizes GTK folder icon colors with the active Noctalia palette.

The plugin reads `~/.config/noctalia/colors.json`, picks the closest available folder color from the selected icon pack, creates a local derived icon theme under `~/.local/share/icons`, and can apply it as the current GTK icon theme.

## Current Status

- Papirus: supported through a generated local derived theme.
- Tela Icons: supported through installed theme variants.
- Reversal: supported through installed theme variants.
- McMojave Circle: supported through installed theme variants.
- WhiteSur: supported through installed theme variants.
- Colloid: supported through installed theme variants.
- No sudo is required to sync colors. Papirus writes only to the user's local icon directory; variant-based packs only switch to an installed icon theme.

## Supported Icon Themes

### Papirus

Papirus is the recommended first target because it has many folder color variants and a consistent folder naming scheme.

Debian / Ubuntu / PikaOS:

```sh
sudo apt install papirus-icon-theme
```

Arch / CachyOS / EndeavourOS / Manjaro:

```sh
sudo pacman -S papirus-icon-theme
```

Fedora:

```sh
sudo dnf install papirus-icon-theme
```

Upstream:

```text
https://github.com/PapirusDevelopmentTeam/papirus-icon-theme
```

Optional Papirus helper:

```sh
sudo apt install papirus-folders
sudo pacman -S papirus-folders
sudo dnf install papirus-folders
```

The plugin does not require `papirus-folders`; it creates a local derived theme instead.

### Tela Icons

Tela is supported when its color variants are installed. For best results, install all variants.

Arch / CachyOS / EndeavourOS / Manjaro:

```sh
yay -S tela-icon-theme
```

Debian / Ubuntu / PikaOS / Fedora:

```sh
git clone https://github.com/vinceliuice/Tela-icon-theme
cd Tela-icon-theme
./install.sh -a
```

### Reversal

Reversal is supported when its color variants are installed. For best results, install all variants.

Arch / CachyOS / EndeavourOS / Manjaro:

```sh
yay -S reversal-icon-theme-git
```

Debian / Ubuntu / PikaOS / Fedora:

```sh
git clone https://github.com/yeyushengfan258/Reversal-icon-theme
cd Reversal-icon-theme
./install.sh -t all
```

### McMojave Circle

McMojave Circle is supported when its color variants are installed. For best results, install all variants.

Arch / CachyOS / EndeavourOS / Manjaro:

```sh
yay -S mcmojave-circle-icon-theme
```

Debian / Ubuntu / PikaOS / Fedora:

```sh
git clone https://github.com/vinceliuice/McMojave-circle
cd McMojave-circle
./install.sh -t all
```

### WhiteSur

WhiteSur is supported when its color variants are installed. For best results, install all variants.

Arch / CachyOS / EndeavourOS / Manjaro:

```sh
yay -S whitesur-icon-theme-git
```

Debian / Ubuntu / PikaOS / Fedora:

```sh
git clone https://github.com/vinceliuice/WhiteSur-icon-theme
cd WhiteSur-icon-theme
./install.sh -t all
```

### Colloid

Colloid is supported when its color variants are installed. For best results, install all variants.

Arch / CachyOS / EndeavourOS / Manjaro:

```sh
yay -S colloid-icon-theme-git
```

Debian / Ubuntu / PikaOS / Fedora:

```sh
git clone https://github.com/vinceliuice/Colloid-icon-theme
cd Colloid-icon-theme
./install.sh -t all
```

## How It Works

1. Reads the selected Noctalia palette color, by default `mPrimary`.
2. Compares it with the supported folder color variants for the selected pack.
3. Picks the nearest color with a perceptual score that preserves hue for pastel Noctalia colors.
4. Creates a local theme named like `Noctalia-Papirus-blue`.
5. Makes that local theme inherit from the selected base theme.
6. Symlinks matching colored folder icons into the derived theme.
7. Applies the generated theme through `gsettings` and GTK settings files when enabled.

## Manual Commands

Inspect status:

```sh
python3 scripts/folder_color_sync.py status --pack papirus --color-key mPrimary
```

Apply once:

```sh
python3 scripts/folder_color_sync.py apply --pack papirus --color-key mPrimary
```

Dry run:

```sh
python3 scripts/folder_color_sync.py apply --pack papirus --color-key mPrimary --dry-run
```

## Sharing Notes

This plugin intentionally does not bundle third-party icon packs. Users install their preferred supported icon pack, and the plugin manages only local user-level derived themes.
