#!/usr/bin/env python3
import argparse
import atexit
import colorsys
import configparser
import json
import math
import os
import re
import shutil
import subprocess
import sys
import time
from pathlib import Path


HOME = Path.home()
NOCTALIA_COLORS = HOME / ".config/noctalia/colors.json"
CACHE_DIR = HOME / ".cache/noctalia"
PID_FILE = CACHE_DIR / "folder-color-sync.pid"
LOCAL_ICONS = HOME / ".local/share/icons"
SYSTEM_ICON_DIRS = [LOCAL_ICONS, Path("/usr/share/icons")]
GTK3_SETTINGS = HOME / ".config/gtk-3.0/settings.ini"
GTK4_SETTINGS = HOME / ".config/gtk-4.0/settings.ini"
HEX_COLOR_RE = re.compile(r"#[0-9a-fA-F]{6}\b")


def plugin_root() -> Path:
    return Path(__file__).resolve().parents[1]


def data_file() -> Path:
    return plugin_root() / "data/icon_packs.json"


def load_pack_data() -> dict:
    with data_file().open("r", encoding="utf-8") as handle:
        return json.load(handle)


def load_noctalia_colors() -> dict:
    if not NOCTALIA_COLORS.exists():
        return {}
    with NOCTALIA_COLORS.open("r", encoding="utf-8") as handle:
        return json.load(handle)


def normalize_hex(value: str) -> str:
    value = (value or "").strip()
    if not value:
        return ""
    if value.startswith("#"):
        value = value[1:]
    if len(value) == 3:
        value = "".join(ch * 2 for ch in value)
    if len(value) != 6:
        return ""
    try:
        int(value, 16)
    except ValueError:
        return ""
    return f"#{value.lower()}"


def hex_to_rgb(value: str) -> tuple[int, int, int]:
    value = normalize_hex(value)
    if not value:
        return (0, 0, 0)
    return tuple(int(value[i:i + 2], 16) for i in (1, 3, 5))


def srgb_to_linear(channel: float) -> float:
    channel = channel / 255.0
    if channel <= 0.04045:
        return channel / 12.92
    return ((channel + 0.055) / 1.055) ** 2.4


def rgb_to_lab(value: str) -> tuple[float, float, float]:
    r, g, b = (srgb_to_linear(c) for c in hex_to_rgb(value))
    x = r * 0.4124 + g * 0.3576 + b * 0.1805
    y = r * 0.2126 + g * 0.7152 + b * 0.0722
    z = r * 0.0193 + g * 0.1192 + b * 0.9505
    x, y, z = x / 0.95047, y / 1.0, z / 1.08883

    def f(component: float) -> float:
        if component > 0.008856:
            return component ** (1 / 3)
        return 7.787 * component + 16 / 116

    fx, fy, fz = f(x), f(y), f(z)
    return (116 * fy - 16, 500 * (fx - fy), 200 * (fy - fz))


def color_distance(a: str, b: str) -> float:
    lab_a = rgb_to_lab(a)
    lab_b = rgb_to_lab(b)
    lab_distance = math.sqrt(sum((lab_a[index] - lab_b[index]) ** 2 for index in range(3)))
    target_hue, _target_lightness, target_saturation = rgb_to_hls(a)
    candidate_hue, _candidate_lightness, candidate_saturation = rgb_to_hls(b)
    hue_distance = min(abs(target_hue - candidate_hue), 1 - abs(target_hue - candidate_hue))
    hue_penalty = hue_distance * 45 * max(target_saturation, candidate_saturation)
    chroma_penalty = abs(target_saturation - candidate_saturation) * 8
    return lab_distance + hue_penalty + chroma_penalty


def rgb_to_hls(value: str) -> tuple[float, float, float]:
    r, g, b = (channel / 255 for channel in hex_to_rgb(value))
    return colorsys.rgb_to_hls(r, g, b)


def hls_to_hex(hue: float, lightness: float, saturation: float) -> str:
    r, g, b = colorsys.hls_to_rgb(hue, lightness, saturation)
    return "#{:02x}{:02x}{:02x}".format(round(r * 255), round(g * 255), round(b * 255))


def visual_match_target(value: str) -> str:
    value = normalize_hex(value)
    if not value:
        return ""
    hue, lightness, saturation = rgb_to_hls(value)
    if saturation < 0.1:
        return value
    return hls_to_hex(hue, min(0.68, max(0.42, lightness)), min(0.78, max(0.45, saturation)))


def nearest_color(target: str, colors: dict[str, str]) -> tuple[str, str, float]:
    target = normalize_hex(target)
    compare_target = visual_match_target(target)
    best_name = ""
    best_hex = ""
    best_distance = float("inf")
    for name, value in colors.items():
        candidate = normalize_hex(value)
        if not candidate:
            continue
        distance = color_distance(compare_target, candidate)
        if distance < best_distance:
            best_name = name
            best_hex = candidate
            best_distance = distance
    return best_name, best_hex, round(best_distance, 2)


def find_theme_path(theme_name: str) -> Path | None:
    for root in SYSTEM_ICON_DIRS:
        candidate = root / theme_name
        if (candidate / "index.theme").exists():
            return candidate
    return None


def installed_themes() -> set[str]:
    names = set()
    for root in SYSTEM_ICON_DIRS:
        if not root.exists():
            continue
        for child in root.iterdir():
            if child.is_dir() and (child / "index.theme").exists():
                names.add(child.name)
    return names


def choose_base_theme(pack: dict, requested: str) -> str:
    installed = installed_themes()
    if requested and requested != "auto" and requested in installed:
        return requested
    current = current_gtk_theme()
    if current in installed and current in pack.get("detectThemes", []):
        return current
    for theme in pack.get("detectThemes", []):
        if theme in installed and current.startswith(f"Noctalia-{theme}-"):
            return theme
    for theme in pack.get("preferredThemes", pack.get("detectThemes", [])):
        if theme in installed:
            return theme
    return ""


def read_os_release() -> dict[str, str]:
    values = {}
    try:
        with Path("/etc/os-release").open("r", encoding="utf-8") as handle:
            for line in handle:
                if "=" not in line:
                    continue
                key, value = line.rstrip().split("=", 1)
                values[key] = value.strip('"')
    except OSError:
        pass
    return values


def distro_family() -> str:
    data = read_os_release()
    ids = " ".join([data.get("ID", ""), data.get("ID_LIKE", "")]).lower()
    if any(item in ids for item in ["arch", "cachyos", "endeavouros", "manjaro"]):
        return "arch"
    if "fedora" in ids or "rhel" in ids:
        return "fedora"
    if any(item in ids for item in ["debian", "ubuntu", "pikaos"]):
        return "debian"
    return "upstream"


def current_gtk_theme() -> str:
    try:
        result = subprocess.run(
            ["gsettings", "get", "org.gnome.desktop.interface", "icon-theme"],
            check=False,
            capture_output=True,
            text=True,
        )
        value = result.stdout.strip().strip("'")
        if value:
            return value
    except OSError:
        pass
    return ""


def count_available_colors(theme_name: str, pack: dict) -> int:
    theme_path = find_theme_path(theme_name)
    if not theme_path:
        return 0
    available = set()
    for name in pack.get("folderColors", {}):
        if find_color_icon_path(theme_name, name):
            available.add(name)
    return len(available)


def color_score(value: str) -> float:
    hue, lightness, saturation = rgb_to_hls(value)
    if lightness < 0.08 or lightness > 0.94:
        return -1
    return saturation * 3 + (1 - abs(lightness - 0.55)) + (0.1 if saturation > 0.18 else 0)


def representative_svg_color(path: Path) -> str:
    try:
        text = path.read_text(encoding="utf-8", errors="ignore")
    except OSError:
        return ""
    scores: dict[str, float] = {}
    for raw in HEX_COLOR_RE.findall(text):
        color = normalize_hex(raw)
        score = color_score(color)
        if score < 0:
            continue
        scores[color] = scores.get(color, 0) + score
    if not scores:
        return ""
    return max(scores.items(), key=lambda item: item[1])[0]


def find_color_icon_path(theme_name: str, color_name: str) -> Path | None:
    theme_path = find_theme_path(theme_name)
    if not theme_path:
        return None
    preferred = [
        theme_path / "scalable/places" / f"folder-{color_name}.svg",
        theme_path / "64x64/places" / f"folder-{color_name}.svg",
        theme_path / "48x48/places" / f"folder-{color_name}.svg",
        theme_path / "32x32/places" / f"folder-{color_name}.svg",
        theme_path / "24x24/places" / f"folder-{color_name}.svg",
        theme_path / "22x22/places" / f"folder-{color_name}.svg",
        theme_path / "16x16/places" / f"folder-{color_name}.svg",
        theme_path / "16/places" / f"folder-{color_name}.svg",
        theme_path / "22/places" / f"folder-{color_name}.svg",
        theme_path / "24/places" / f"folder-{color_name}.svg",
    ]
    for path in preferred:
        if path.exists():
            return path
    matches = sorted(theme_path.glob(f"*/places/folder-{color_name}.svg"))
    return matches[-1] if matches else None


def resolved_folder_colors(pack: dict, base_theme: str = "") -> dict[str, str]:
    colors = dict(pack.get("folderColors", {}))
    if not pack.get("deriveColorsFromIcons"):
        return colors
    theme_name = base_theme or choose_base_theme(pack, "auto")
    if not theme_name:
        return colors
    for name in list(colors):
        path = find_color_icon_path(theme_name, name)
        if not path:
            continue
        color = representative_svg_color(path)
        if color:
            colors[name] = color
    return colors


def mode_preference() -> list[str]:
    current = current_gtk_theme().lower()
    if "dark" in current:
        return ["dark", "default", "light"]
    if "light" in current:
        return ["light", "default", "dark"]
    return ["default", "dark", "light"]


def variant_candidates(pack: dict, color_name: str, modes: list[str] | None = None) -> list[str]:
    base = pack.get("themeVariants", {}).get(color_name)
    if not base:
        return []
    suffixes = pack.get("modeSuffixes", {"default": "", "dark": "-dark", "light": "-light"})
    ordered_modes = modes or mode_preference()
    names = []
    for mode in ordered_modes:
        suffix = suffixes.get(mode)
        if suffix is None:
            continue
        names.append(f"{base}{suffix}")
    if base not in names:
        names.append(base)
    return names


def available_variant_colors(pack: dict) -> dict[str, str]:
    installed = installed_themes()
    available = {}
    for color_name, color_value in pack.get("folderColors", {}).items():
        if any(theme in installed for theme in variant_candidates(pack, color_name)):
            available[color_name] = color_value
    return available


def select_variant_theme(pack: dict, color_name: str) -> str:
    installed = installed_themes()
    for theme in variant_candidates(pack, color_name):
        if theme in installed:
            return theme
    return ""


def pack_status(pack_id: str, pack: dict) -> dict:
    installed = installed_themes()
    detected = [theme for theme in pack.get("detectThemes", []) if theme in installed]
    base_theme = choose_base_theme(pack, "auto")
    if pack.get("type") == "theme-variant":
        available_colors = len(available_variant_colors(pack))
    else:
        available_colors = count_available_colors(base_theme, pack) if base_theme else 0
    family = distro_family()
    install = pack.get("install", {})
    return {
        "id": pack_id,
        "displayName": pack.get("displayName", pack_id),
        "description": pack.get("description", ""),
        "type": pack.get("type", ""),
        "installed": bool(detected),
        "detectedThemes": detected,
        "baseTheme": base_theme,
        "knownColors": len(pack.get("folderColors", {})),
        "availableColors": available_colors,
        "installCommand": install.get(family, install.get("upstream", "")),
        "upstream": install.get("upstream", ""),
    }


def status(args) -> dict:
    data = load_pack_data()
    colors = load_noctalia_colors()
    target = normalize_hex(args.color or colors.get(args.color_key, ""))
    packs = {
        pack_id: pack_status(pack_id, pack)
        for pack_id, pack in data.get("packs", {}).items()
    }
    pack = data.get("packs", {}).get(args.pack, {})
    if target and pack and pack.get("type") == "theme-variant":
        color_pool = available_variant_colors(pack) or pack.get("folderColors", {})
        color_name, color_hex, distance = nearest_color(target, color_pool)
    elif target and pack:
        base_theme = choose_base_theme(pack, args.base_theme)
        color_name, color_hex, distance = nearest_color(target, resolved_folder_colors(pack, base_theme))
    else:
        color_name, color_hex, distance = ("", "", 0)
    return {
        "ok": True,
        "mode": "status",
        "distroFamily": distro_family(),
        "gtkIconTheme": current_gtk_theme(),
        "colorKey": args.color_key,
        "targetColor": target,
        "match": {
            "name": color_name,
            "hex": color_hex,
            "distance": distance,
            "applicable": bool(available_variant_colors(pack)) if pack.get("type") == "theme-variant" else bool(color_name),
        },
        "packs": packs,
    }


def write_index_theme(target_dir: Path, theme_name: str, base_theme: str) -> None:
    target_dir.mkdir(parents=True, exist_ok=True)
    (target_dir / "index.theme").write_text(
        "\n".join([
            "[Icon Theme]",
            f"Name={theme_name}",
            f"Comment=Noctalia folder color sync derived from {base_theme}",
            f"Inherits={base_theme},hicolor",
            "Directories=scalable/places,16/places,22/places,24/places,32/places,48/places,64/places,16x16/places,22x22/places,24x24/places,32x32/places,48x48/places,64x64/places",
            "",
            "[scalable/places]",
            "Size=64",
            "Context=Places",
            "Type=Scalable",
            "MinSize=16",
            "MaxSize=512",
            "",
            "[16/places]",
            "Size=16",
            "Context=Places",
            "Type=Fixed",
            "",
            "[22/places]",
            "Size=22",
            "Context=Places",
            "Type=Fixed",
            "",
            "[24/places]",
            "Size=24",
            "Context=Places",
            "Type=Fixed",
            "",
            "[32/places]",
            "Size=32",
            "Context=Places",
            "Type=Fixed",
            "",
            "[48/places]",
            "Size=48",
            "Context=Places",
            "Type=Fixed",
            "",
            "[64/places]",
            "Size=64",
            "Context=Places",
            "Type=Fixed",
            "",
            "[16x16/places]",
            "Size=16",
            "Context=Places",
            "Type=Fixed",
            "",
            "[22x22/places]",
            "Size=22",
            "Context=Places",
            "Type=Fixed",
            "",
            "[24x24/places]",
            "Size=24",
            "Context=Places",
            "Type=Fixed",
            "",
            "[32x32/places]",
            "Size=32",
            "Context=Places",
            "Type=Fixed",
            "",
            "[48x48/places]",
            "Size=48",
            "Context=Places",
            "Type=Fixed",
            "",
            "[64x64/places]",
            "Size=64",
            "Context=Places",
            "Type=Fixed",
            "",
        ]),
        encoding="utf-8",
    )


def folder_color_target(source_name: str, color_name: str) -> str | None:
    stem = Path(source_name).stem
    if stem == "folder":
        return f"folder-{color_name}.svg"
    if stem == "folder-open":
        return f"folder-{color_name}-open.svg"
    if stem.startswith("folder-"):
        suffix = stem[len("folder-"):]
        return f"folder-{color_name}-{suffix}.svg"
    if stem == "inode-directory":
        return f"folder-{color_name}.svg"
    return None


def build_derived_theme(base_theme: str, color_name: str, dry_run: bool) -> tuple[str, int]:
    base_path = find_theme_path(base_theme)
    if not base_path:
        raise RuntimeError(f"Base theme not found: {base_theme}")

    theme_name = f"Noctalia-{base_theme}-{color_name}"
    target_dir = LOCAL_ICONS / theme_name
    if not dry_run and target_dir.exists():
        shutil.rmtree(target_dir)
    if not dry_run:
        write_index_theme(target_dir, theme_name, base_theme)

    linked = 0
    for places_dir in base_path.glob("*/places"):
        if not places_dir.is_dir():
            continue
        rel_dir = places_dir.relative_to(base_path)
        output_dir = target_dir / rel_dir
        if not dry_run:
            output_dir.mkdir(parents=True, exist_ok=True)

        for source in places_dir.glob("folder*.svg"):
            target_name = folder_color_target(source.name, color_name)
            if not target_name:
                continue
            color_source = places_dir / target_name
            if not color_source.exists() or source.name == color_source.name:
                continue
            destination = output_dir / source.name
            linked += 1
            if dry_run:
                continue
            os.symlink(color_source, destination)

        inode = places_dir / "inode-directory.svg"
        color_source = places_dir / f"folder-{color_name}.svg"
        if inode.exists() and color_source.exists():
            destination = output_dir / "inode-directory.svg"
            linked += 1
            if not dry_run:
                os.symlink(color_source, destination)

    return theme_name, linked


def set_gtk_theme(theme_name: str) -> None:
    try:
        subprocess.run(
            ["gsettings", "set", "org.gnome.desktop.interface", "icon-theme", theme_name],
            check=False,
        )
    except OSError:
        pass

    for path in [GTK3_SETTINGS, GTK4_SETTINGS]:
        path.parent.mkdir(parents=True, exist_ok=True)
        parser = configparser.ConfigParser()
        if path.exists():
            parser.read(path, encoding="utf-8")
        if "Settings" not in parser:
            parser["Settings"] = {}
        parser["Settings"]["gtk-icon-theme-name"] = theme_name
        with path.open("w", encoding="utf-8") as handle:
            parser.write(handle)


def process_exists(pid: int) -> bool:
    try:
        os.kill(pid, 0)
        return True
    except ProcessLookupError:
        return False
    except PermissionError:
        return True


def enforce_singleton(pid_file: Path) -> None:
    pid_file.parent.mkdir(parents=True, exist_ok=True)
    current_pid = os.getpid()
    if pid_file.exists():
        try:
            old_pid = int(pid_file.read_text(encoding="utf-8").strip())
        except (OSError, ValueError):
            old_pid = 0
        if old_pid and old_pid != current_pid and process_exists(old_pid):
            try:
                os.kill(old_pid, 15)
                time.sleep(0.2)
            except OSError:
                pass
    pid_file.write_text(str(current_pid), encoding="utf-8")

    def cleanup() -> None:
        try:
            if pid_file.exists() and pid_file.read_text(encoding="utf-8").strip() == str(current_pid):
                pid_file.unlink()
        except OSError:
            pass

    atexit.register(cleanup)


def apply(args) -> dict:
    data = load_pack_data()
    packs = data.get("packs", {})
    if args.pack not in packs:
        raise RuntimeError(f"Unsupported icon pack: {args.pack}")
    pack = packs[args.pack]
    pack_type = pack.get("type")
    if pack_type not in ["prefix-folder-svg", "theme-variant"]:
        raise RuntimeError(f"{pack.get('displayName', args.pack)} is listed, but sync support is not implemented yet")

    colors = load_noctalia_colors()
    target = normalize_hex(args.color or colors.get(args.color_key, ""))
    if not target:
        raise RuntimeError(f"No usable Noctalia color found for {args.color_key}")

    base_theme = ""
    if pack_type == "theme-variant":
        color_pool = available_variant_colors(pack)
        if not color_pool:
            install = pack.get("install", {})
            command = install.get(distro_family(), install.get("upstream", ""))
            raise RuntimeError(
                f"No installed color variants found for {pack.get('displayName', args.pack)}. "
                f"Install it first: {command}"
            )
    else:
        base_theme = choose_base_theme(pack, args.base_theme)
        color_pool = resolved_folder_colors(pack, base_theme)

    color_name, color_hex, distance = nearest_color(target, color_pool)
    if not color_name:
        raise RuntimeError("No folder color variants are configured for this pack")

    link_count = 0
    if pack_type == "theme-variant":
        theme_name = select_variant_theme(pack, color_name)
        if not theme_name:
            raise RuntimeError(f"No installed theme variant found for {color_name}")
    else:
        if not base_theme:
            raise RuntimeError(f"No installed theme found for {pack.get('displayName', args.pack)}")
        theme_name, link_count = build_derived_theme(base_theme, color_name, args.dry_run)

    if args.apply_gtk and not args.dry_run:
        set_gtk_theme(theme_name)

    return {
        "ok": True,
        "mode": "apply",
        "dryRun": args.dry_run,
        "pack": args.pack,
        "baseTheme": base_theme,
        "type": pack_type,
        "theme": theme_name,
        "targetColor": target,
        "match": {
            "name": color_name,
            "hex": color_hex,
            "distance": distance,
        },
        "linkedIcons": link_count,
        "gtkApplied": bool(args.apply_gtk and not args.dry_run),
    }


def daemon(args) -> None:
    args.dry_run = False
    enforce_singleton(Path(args.pid_file).expanduser())
    last_signature = ""
    last_mtime = 0.0
    while True:
        try:
            try:
                current_mtime = NOCTALIA_COLORS.stat().st_mtime
            except OSError:
                current_mtime = 0.0
            colors = load_noctalia_colors()
            target = normalize_hex(args.color or colors.get(args.color_key, ""))
            signature = "|".join([args.pack, args.base_theme, args.color_key, target, str(args.apply_gtk)])
            if target and (signature != last_signature or current_mtime != last_mtime):
                print(json.dumps(apply(args), ensure_ascii=False), flush=True)
                last_signature = signature
                last_mtime = current_mtime
        except Exception as exc:
            print(json.dumps({"ok": False, "error": str(exc)}, ensure_ascii=False), file=sys.stderr, flush=True)
        time.sleep(max(1, args.interval))


def build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(description="Synchronize GTK folder icon colors with Noctalia")
    sub = parser.add_subparsers(dest="command", required=True)

    def add_common(command):
        command.add_argument("--pack", default="papirus")
        command.add_argument("--base-theme", default="auto")
        command.add_argument("--color-key", default="mPrimary")
        command.add_argument("--color", default="")
        command.add_argument("--apply-gtk", action=argparse.BooleanOptionalAction, default=True)
        return command

    add_common(sub.add_parser("status"))
    apply_parser = add_common(sub.add_parser("apply"))
    apply_parser.add_argument("--dry-run", action="store_true")
    daemon_parser = add_common(sub.add_parser("daemon"))
    daemon_parser.add_argument("--interval", type=int, default=5)
    daemon_parser.add_argument("--pid-file", default=str(PID_FILE))
    return parser


def main() -> int:
    parser = build_parser()
    args = parser.parse_args()
    try:
        if args.command == "status":
            print(json.dumps(status(args), ensure_ascii=False, indent=2))
        elif args.command == "apply":
            print(json.dumps(apply(args), ensure_ascii=False, indent=2))
        elif args.command == "daemon":
            daemon(args)
        return 0
    except Exception as exc:
        print(json.dumps({"ok": False, "error": str(exc)}, ensure_ascii=False), file=sys.stderr)
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
