#!/usr/bin/env python3
"""D2.1 — regenera o AppIcon.appiconset do iOS a partir do icone oficial aprovado.

FONTE UNICA DE VERDADE:
    macos/Runner/Assets.xcassets/AppIcon.appiconset/app_icon_1024.png
    1024x1024, RGB (sem alpha), fundo preto #020202, emblema OPPER PRO ao centro.
    E o mesmo asset ja aprovado e em uso no app do Mac (build 0.3.9+115).

NAO redesenha nada: apenas reamostra o master aprovado nos tamanhos exigidos.

Requisitos da Apple atendidos:
    - PNG sem canal alpha (RGB)      -> App Store recusa alpha
    - quadrado, tamanho exato         -> sem interpolacao pelo sistema
    - sem cantos arredondados         -> iOS aplica o mask sozinho

Uso:
    python3 tool/generate_ios_appicon.py --check    # so valida
    python3 tool/generate_ios_appicon.py --apply    # grava
"""

from __future__ import annotations

import hashlib
import json
import shutil
import sys
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
SOURCE = ROOT / "macos/Runner/Assets.xcassets/AppIcon.appiconset/app_icon_1024.png"
TARGET_DIR = ROOT / "ios/Runner/Assets.xcassets/AppIcon.appiconset"
BACKUP_ROOT = ROOT / ".backups_eventpro"

# (arquivo, lado em px) — conforme Contents.json do target iOS
SIZES = [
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


def sha(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def dominant_rgb(path: Path) -> str:
    im = Image.open(path).convert("RGB").resize((32, 32))
    colors = sorted(im.getcolors(im.width * im.height) or [], reverse=True)
    r, g, b = colors[0][1]
    return f"#{r:02x}{g:02x}{b:02x}"


def main() -> int:
    apply = "--apply" in sys.argv

    if not SOURCE.exists():
        print(f"ERRO: fonte aprovada ausente: {SOURCE}")
        return 1

    src = Image.open(SOURCE)
    print("── fonte oficial aprovada ──")
    print(f"  {SOURCE.relative_to(ROOT)}")
    print(f"  {src.size[0]}x{src.size[1]}  modo={src.mode}  cor dominante={dominant_rgb(SOURCE)}")
    if src.mode != "RGB":
        print(f"  ATENCAO: modo {src.mode} — sera convertido para RGB (sem alpha)")
    if src.size != (1024, 1024):
        print(f"  ERRO: fonte deveria ser 1024x1024, encontrado {src.size}")
        return 1

    # estado atual
    print("\n── estado atual do iOS ──")
    current = TARGET_DIR / "Icon-App-1024x1024@1x.png"
    if current.exists():
        print(f"  cor dominante HOJE = {dominant_rgb(current)}  (azul #54c5f8 = template Flutter)")
        print(f"  sha256 = {sha(current)[:16]}…")

    if not apply:
        print("\n── dry-run: nada alterado ──")
        print(f"  seriam gerados {len(SIZES)} arquivos a partir do master aprovado")
        for name, side in SIZES:
            print(f"    {name:30s} {side}x{side}")
        return 0

    # backup
    import datetime

    stamp = datetime.datetime.now().strftime("%Y%m%d-%H%M%S")
    backup = BACKUP_ROOT / f"ios_appicon_pre_oppperpro_{stamp}"
    backup.mkdir(parents=True, exist_ok=True)
    manifest = []
    for name, _ in SIZES:
        f = TARGET_DIR / name
        if f.exists():
            shutil.copy2(f, backup / name)
            manifest.append(f"{sha(f)}  {name}")
    (backup / "ORIGINAL_SHA256.txt").write_text("\n".join(manifest) + "\n", encoding="utf-8")
    print(f"\n── backup ──\n  {backup.relative_to(ROOT)}  ({len(manifest)} arquivos)")

    # geracao
    print("\n── gerando ──")
    rgb = src.convert("RGB")
    out_manifest = []
    for name, side in SIZES:
        resized = rgb.resize((side, side), Image.LANCZOS)
        dest = TARGET_DIR / name
        resized.save(dest, format="PNG", optimize=True)

        # validacao imediata
        chk = Image.open(dest)
        assert chk.size == (side, side), f"{name}: tamanho errado {chk.size}"
        assert chk.mode == "RGB", f"{name}: deveria ser RGB, e {chk.mode}"
        out_manifest.append(f"{sha(dest)}  {name}")
        print(f"  OK {name:30s} {side}x{side}  modo={chk.mode}")

    (TARGET_DIR / "GENERATED_FROM_APPROVED_MASTER.txt").write_text(
        "Gerado por tool/generate_ios_appicon.py\n"
        f"Fonte: {SOURCE.relative_to(ROOT)}\n"
        f"sha256(fonte): {sha(SOURCE)}\n\n" + "\n".join(out_manifest) + "\n",
        encoding="utf-8",
    )

    print(f"\n── resumo ──\n  {len(SIZES)} icones regenerados")
    print(f"  cor dominante AGORA = {dominant_rgb(current)}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
