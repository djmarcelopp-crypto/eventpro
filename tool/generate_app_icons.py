#!/usr/bin/env python3
"""Gera TODOS os icones de aplicativo das plataformas a partir do master oficial.

FONTE UNICA DE VERDADE (ordem de precedencia):
    1. assets/branding/opper_pro/app_icon_master_1024.png   (canonico no repo)
    2. ~/Desktop/OPPER_PRO_icone_oficial.png                (master entregue)

O canonico no repo e uma copia byte-a-byte do master oficial, para que o build
nao dependa da Mesa do Mac. O SHA256 de ambos e conferido: se divergirem, o
script recusa rodar (evita gerar icone de fonte errada).

NAO redesenha, NAO reinterpreta, NAO recombina: apenas reamostra o master.

Plataformas:
    iOS     -> 15 PNGs, RGB sem alpha (App Store recusa alpha)
    Android -> 5 mipmaps (mdpi..xxxhdpi)
    macOS   -> 7 PNGs
    web     -> 4 PNGs (inclui maskable)

Uso:
    python3 tool/generate_app_icons.py --check   # diagnostico, nao grava
    python3 tool/generate_app_icons.py --apply   # grava
"""

from __future__ import annotations

import hashlib
import shutil
import sys
import datetime
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
DESKTOP_MASTER = Path.home() / "Desktop" / "OPPER_PRO_icone_oficial.png"
CANONICAL = ROOT / "assets/branding/opper_pro/app_icon_master_1024.png"
BACKUP_ROOT = ROOT / ".backups_eventpro"

# (diretorio, arquivo, lado em px)
IOS_DIR = ROOT / "ios/Runner/Assets.xcassets/AppIcon.appiconset"
IOS_SIZES = [
    ("Icon-App-20x20@1x.png", 20),
    ("Icon-App-20x20@2x.png", 40),
    ("Icon-App-20x20@3x.png", 60),
    ("Icon-App-29x29@1x.png", 29),
    ("Icon-App-29x29@2x.png", 58),
    ("Icon-App-29x29@3x.png", 87),
    ("Icon-App-40x40@1x.png", 40),
    ("Icon-App-40x40@2x.png", 80),
    ("Icon-App-40x40@3x.png", 120),
    ("Icon-App-60x60@2x.png", 120),
    ("Icon-App-60x60@3x.png", 180),
    ("Icon-App-76x76@1x.png", 76),
    ("Icon-App-76x76@2x.png", 152),
    ("Icon-App-83.5x83.5@2x.png", 167),
    ("Icon-App-1024x1024@1x.png", 1024),
]

MACOS_DIR = ROOT / "macos/Runner/Assets.xcassets/AppIcon.appiconset"
MACOS_SIZES = [
    ("app_icon_16.png", 16),
    ("app_icon_32.png", 32),
    ("app_icon_64.png", 64),
    ("app_icon_128.png", 128),
    ("app_icon_256.png", 256),
    ("app_icon_512.png", 512),
    ("app_icon_1024.png", 1024),
]

ANDROID_RES = ROOT / "android/app/src/main/res"
ANDROID_SIZES = [
    ("mipmap-mdpi", 48),
    ("mipmap-hdpi", 72),
    ("mipmap-xhdpi", 96),
    ("mipmap-xxhdpi", 144),
    ("mipmap-xxxhdpi", 192),
]

WEB_DIR = ROOT / "web/icons"
WEB_SIZES = [
    ("Icon-192.png", 192),
    ("Icon-512.png", 512),
    ("Icon-maskable-192.png", 192),
    ("Icon-maskable-512.png", 512),
]


def sha(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def resolve_master() -> tuple[Path, str] | None:
    """Escolhe o master confiavel e valida a correspondencia com o oficial."""
    desktop_sha = sha(DESKTOP_MASTER) if DESKTOP_MASTER.exists() else None
    canonical_sha = sha(CANONICAL) if CANONICAL.exists() else None

    if desktop_sha and canonical_sha and desktop_sha != canonical_sha:
        print("ERRO: o canonico do repo NAO corresponde ao master oficial da Mesa.")
        print(f"  oficial  {desktop_sha[:16]}  {DESKTOP_MASTER}")
        print(f"  canonico {canonical_sha[:16]}  {CANONICAL}")
        print("  Atualize o canonico com o master oficial antes de gerar icones.")
        return None

    if canonical_sha:
        return CANONICAL, canonical_sha
    if desktop_sha:
        return DESKTOP_MASTER, desktop_sha

    print("ERRO: nenhum master encontrado.")
    print(f"  esperado em {CANONICAL}")
    print(f"  ou em       {DESKTOP_MASTER}")
    return None


def main() -> int:
    apply = "--apply" in sys.argv

    resolved = resolve_master()
    if resolved is None:
        return 1
    master_path, master_sha = resolved

    src = Image.open(master_path)
    print("── master oficial ──")
    print(f"  {master_path}")
    print(f"  {src.size[0]}x{src.size[1]}  modo={src.mode}  sha256={master_sha[:16]}…")
    if src.size != (1024, 1024):
        print(f"  ERRO: master deve ser 1024x1024, encontrado {src.size}")
        return 1
    if src.mode != "RGB":
        print(f"  aviso: modo {src.mode} — sera convertido para RGB (sem alpha)")

    targets: list[tuple[Path, str, int]] = []
    for name, side in IOS_SIZES:
        targets.append((IOS_DIR, name, side))
    for name, side in MACOS_SIZES:
        targets.append((MACOS_DIR, name, side))
    for folder, side in ANDROID_SIZES:
        targets.append((ANDROID_RES / folder, "ic_launcher.png", side))
    for name, side in WEB_SIZES:
        targets.append((WEB_DIR, name, side))

    print(f"\n── alvos ──  {len(targets)} arquivos")
    for folder, name, side in targets:
        rel = folder.relative_to(ROOT) if folder.is_relative_to(ROOT) else folder
        print(f"  {str(rel):55s} {name:30s} {side}px")

    if not apply:
        print("\n── dry-run: nada foi alterado ──")
        return 0

    # ── backup verificavel de cada alvo existente ─────────────────────────
    stamp = datetime.datetime.now().strftime("%Y%m%d-%H%M%S")
    backup = BACKUP_ROOT / f"app_icons_pre_oficial_{stamp}"
    backup.mkdir(parents=True, exist_ok=True)
    manifest: list[str] = []
    for folder, name, _ in targets:
        f = folder / name
        if f.exists():
            dest = backup / f"{folder.name}__{name}"
            shutil.copy2(f, dest)
            manifest.append(f"{sha(f)}  {folder.name}/{name}")
    (backup / "ORIGINAL_SHA256.txt").write_text("\n".join(manifest) + "\n", encoding="utf-8")
    (backup / "MASTER_SHA256.txt").write_text(f"{master_sha}  {master_path.name}\n", encoding="utf-8")
    print(f"\n── backup ──\n  {backup.relative_to(ROOT)}  ({len(manifest)} arquivos)")

    # ── geracao ───────────────────────────────────────────────────────────
    print("\n── gerando ──")
    rgb = src.convert("RGB")
    out: list[str] = []
    for folder, name, side in targets:
        folder.mkdir(parents=True, exist_ok=True)
        dest = folder / name
        rgb.resize((side, side), Image.LANCZOS).save(dest, format="PNG", optimize=True)

        chk = Image.open(dest)
        assert chk.size == (side, side), f"{name}: {chk.size} != {side}"
        assert chk.mode == "RGB", f"{name}: modo {chk.mode}"
        out.append(f"{sha(dest)}  {folder.name}/{name}")

    # ── manifesto de procedencia ──────────────────────────────────────────
    header = (
        "Gerado por tool/generate_app_icons.py\n"
        f"Master: {master_path.name}\n"
        f"sha256(master): {master_sha}\n\n"
    )
    (IOS_DIR / "GENERATED_FROM_APPROVED_MASTER.txt").write_text(header + "\n".join(out) + "\n", encoding="utf-8")
    (BACKUP_ROOT / f"app_icons_pre_oficial_{stamp}" / "GENERATED_SHA256.txt").write_text(
        header + "\n".join(out) + "\n", encoding="utf-8"
    )

    print(f"\n── resumo ──\n  {len(targets)} icones gerados de 1 master")
    for line in out[:3]:
        print(f"  {line}")
    print("  ...")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
