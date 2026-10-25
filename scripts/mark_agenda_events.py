#!/usr/bin/env python3
"""Classifica DOIS registros da agenda como eventos reais (`kind = 'event'`).

Contexto
--------
Antes da v37 a agenda só tinha duas origens: orçamento (verde/âmbar, conforme o
status) e `agenda_blocks` (sempre cinza, rótulo "Bloqueio"). Não existia
entidade de evento independente. Por isso dois compromissos reais acabaram
gravados como bloqueio de disponibilidade:

  * INAUGURACAO IGREJA MATRIZ        (29/10/2026 17:00–21:00)
  * LEILAO DO AMOR - ZEBU LEILÕES    (30/10/2026 18:00–23:00)

O tipo agora é persistido (`agenda_blocks.kind`), mas a migration v37 preenche
tudo com o default `block` — de propósito. Promover um registo a evento é uma
decisão de conteúdo, não de schema, e por isso mora aqui, com allowlist.

Garantias
---------
* `--dry-run` é o padrão: só lê e imprime o plano. Nada é escrito.
* `--apply` exige o app fechado, backup do banco com SHA-256, transação única.
* A allowlist é FECHADA por id, e cada id ainda é conferido contra o título e
  os horários esperados. Registro divergente aborta tudo — nunca "todos que
  parecem evento".
* Altera APENAS a coluna `kind`. Título, notas, início, fim, escopo e
  `updated_at` ficam byte-idênticos (não é uma edição de conteúdo).
* Nenhuma linha é apagada, recriada ou duplicada. Orçamentos não são tocados.
* É idempotente: registro já em `event` é reportado e ignorado.
* Depois da escrita: `integrity_check`, `foreign_key_check`, diff completo de
  TODAS as linhas de `agenda_blocks` e impressão digital dos orçamentos.

Pré-requisito
-------------
A coluna `kind` precisa existir — ou seja, o app já foi aberto uma vez com a
build que contém a migration v37. Este script NÃO altera schema.

Uso:
    python3 scripts/mark_agenda_events.py                  # dry-run no oficial
    python3 scripts/mark_agenda_events.py --db copia.sqlite
    python3 scripts/mark_agenda_events.py --apply          # executa
"""
from __future__ import annotations

import argparse
import hashlib
import json
import shutil
import sqlite3
import subprocess
import sys
from datetime import datetime, timezone
from pathlib import Path

HOME = Path.home()

DEFAULT_DB = (
    HOME
    / "Library/Containers/com.example.eventpro/Data/Library/"
    "Application Support/com.example.eventpro/eventpro/db/eventpro.sqlite"
)

# Allowlist FECHADA. Título e horários são pré-condição: se o conteúdo mudou,
# não é o registro que foi diagnosticado e o script para.
EXPECTED: dict[str, dict[str, object]] = {
    "01a15f70-e037-74ab-bee7-3b97eaa19cea": {
        "title": "INAUGURACAO IGREJA MATRIZ",
        "start": 1793307600000,
        "end": 1793322000000,
    },
    "01a15f6b-1c0f-74d1-bc48-0d76797beb48": {
        "title": "LEILAO DO AMOR - ZEBU LEILÕES",
        "start": 1793397600000,
        "end": 1793415600000,
    },
}

BLOCK_COLUMNS = (
    "id",
    "title",
    "notes",
    "start",
    "end",
    "created_at",
    "updated_at",
    "scope",
    "kind",
)


def open_ro(path: Path) -> sqlite3.Connection:
    conn = sqlite3.connect(f"file:{path}?mode=ro", uri=True)
    conn.row_factory = sqlite3.Row
    return conn


def sha256_file(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for chunk in iter(lambda: handle.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


def app_running() -> list[str]:
    try:
        out = subprocess.run(
            ["pgrep", "-lf", "OPPERAI.app/Contents/MacOS/eventpro"],
            capture_output=True,
            text=True,
            check=False,
        ).stdout.strip()
        return [line for line in out.splitlines() if line]
    except OSError:
        return []


def table_columns(conn: sqlite3.Connection) -> set[str]:
    return {row["name"] for row in conn.execute("PRAGMA table_info(agenda_blocks)")}


def snapshot(conn: sqlite3.Connection) -> dict[str, list]:
    """Todas as linhas de agenda_blocks, em todas as colunas, indexadas por id."""
    cols = table_columns(conn)
    ordered = [c for c in BLOCK_COLUMNS if c in cols]
    sql = "SELECT {} FROM agenda_blocks ORDER BY id".format(
        ", ".join(f'"{c}"' for c in ordered)
    )
    rows = conn.execute(sql).fetchall()
    return {row["id"]: {c: row[c] for c in ordered} for row in rows}


def quotes_fingerprint(conn: sqlite3.Connection) -> str:
    """Prova que nenhum orçamento (e portanto nenhuma cor verde/âmbar) mudou."""
    payload = {
        "quotes": [
            list(r) for r in conn.execute("SELECT * FROM quotes ORDER BY id")
        ],
        "quote_event_snapshots": [
            list(r)
            for r in conn.execute(
                "SELECT * FROM quote_event_snapshots ORDER BY quote_id"
            )
        ],
    }
    blob = json.dumps(payload, sort_keys=True, ensure_ascii=False, default=str)
    return hashlib.sha256(blob.encode()).hexdigest()


def fmt_ms(value: int) -> str:
    moment = datetime.fromtimestamp(value / 1000, tz=timezone.utc).astimezone()
    return moment.strftime("%d/%m/%Y %H:%M")


def validate(conn: sqlite3.Connection) -> tuple[dict[str, dict], list[str], list[str]]:
    """Retorna (a_promover, já_classificados, erros)."""
    to_promote: dict[str, dict] = {}
    already: list[str] = []
    errors: list[str] = []

    cols = table_columns(conn)
    if "kind" not in cols:
        return (
            {},
            [],
            [
                "coluna `kind` ausente: abra o app uma vez com a build que contém "
                "a migration v37 antes de rodar este script",
            ],
        )

    for block_id, expected in EXPECTED.items():
        row = conn.execute(
            "SELECT * FROM agenda_blocks WHERE id = ?", (block_id,)
        ).fetchone()
        if row is None:
            errors.append(f"registro ausente: {block_id}")
            continue

        if row["title"] != expected["title"]:
            errors.append(
                f"{block_id}: título divergente (banco={row['title']!r}, "
                f"esperado={expected['title']!r})"
            )
        if int(row["start"]) != int(expected["start"]):
            errors.append(
                f"{block_id}: início divergente "
                f"(banco={fmt_ms(int(row['start']))}, "
                f"esperado={fmt_ms(int(expected['start']))})"
            )
        if int(row["end"]) != int(expected["end"]):
            errors.append(
                f"{block_id}: fim divergente "
                f"(banco={fmt_ms(int(row['end']))}, "
                f"esperado={fmt_ms(int(expected['end']))})"
            )

        if row["kind"] == "event":
            already.append(block_id)
            continue
        if row["kind"] != "block":
            errors.append(f"{block_id}: kind inesperado {row['kind']!r}")
            continue

        to_promote[block_id] = dict(row)

    return to_promote, already, errors


def describe_row(row: dict) -> None:
    print(f"  id      : {row['id']}")
    print(f"  título  : {row['title']}")
    print(f"  período : {fmt_ms(int(row['start']))} → {fmt_ms(int(row['end']))}")
    print(
        f"  escopo  : {row.get('scope')} | observações: "
        f"{row.get('notes') or '(vazias)'}"
    )
    print(f"  kind    : {row['kind']}  →  event")


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--apply", action="store_true", help="executa a escrita")
    parser.add_argument("--db", type=Path, default=DEFAULT_DB)
    args = parser.parse_args()

    if not args.db.exists():
        print(f"ERRO: banco não existe: {args.db}", file=sys.stderr)
        return 2

    conn = open_ro(args.db)
    try:
        to_promote, already, errors = validate(conn)
        before = snapshot(conn)
        quotes_before = quotes_fingerprint(conn)
    finally:
        conn.close()

    print("BANCO :", str(args.db).replace(str(HOME), "~"))
    print()

    if errors:
        print("BLOQUEADO — pré-condições não atendidas:")
        for err in errors:
            print(f"  * {err}")
        return 1

    for block_id in already:
        print(f"JÁ CLASSIFICADO como evento: {block_id}")
    if not to_promote:
        print("Nada a fazer — os dois registros já são eventos. Nada foi escrito.")
        return 0

    print(f"REGISTROS A CLASSIFICAR COMO EVENTO ({len(to_promote)} de "
          f"{len(EXPECTED)})")
    for row in to_promote.values():
        describe_row(row)
        print()

    print(f"agenda_blocks: {len(before)} registros no total "
          f"(nenhum será apagado ou criado)")
    print("apenas a coluna `kind` muda — datas, títulos, notas, escopo e "
          "updated_at ficam idênticos")
    print()

    if not args.apply:
        print("DRY-RUN — nada foi escrito. Rode com --apply para executar.")
        return 0

    # A trava de app aberto vale para o banco OFICIAL. Escrever em `--db` é,
    # por definição, ensaio numa cópia.
    if args.db.resolve() == DEFAULT_DB.resolve():
        running = app_running()
        if running:
            print(
                "BLOQUEADO — feche o app oficial antes de escrever:",
                file=sys.stderr,
            )
            for line in running:
                print(f"  {line}", file=sys.stderr)
            return 1

    stamp = datetime.now().strftime("%Y-%m-%d-%H%M%S")
    backup_dir = HOME / "OPPERAI-OFICIAL/BACKUPS" / f"AGENDA-EVENTOS-{stamp}"
    backup_dir.mkdir(parents=True, exist_ok=False)
    backup_db = backup_dir / "eventpro-antes.sqlite"
    shutil.copy2(args.db, backup_db)
    before_hash = sha256_file(args.db)
    backup_hash = sha256_file(backup_db)
    if before_hash != backup_hash:
        print("ERRO: backup não confere com o banco original", file=sys.stderr)
        return 1
    (backup_dir / "SHA256.txt").write_text(
        f"{before_hash}  eventpro-antes.sqlite\n", encoding="utf-8"
    )
    print(f"BACKUP: {backup_dir}\n  sha256 {before_hash}")
    print()

    conn = sqlite3.connect(args.db)
    conn.row_factory = sqlite3.Row
    conn.execute("PRAGMA foreign_keys = ON")
    try:
        conn.execute("BEGIN IMMEDIATE")
        for block_id in to_promote:
            conn.execute(
                "UPDATE agenda_blocks SET kind = 'event' WHERE id = ? "
                "AND kind = 'block'",
                (block_id,),
            )
        conn.commit()
    except Exception as exc:  # noqa: BLE001
        conn.rollback()
        print(f"ERRO na escrita — rollback completo: {exc}", file=sys.stderr)
        return 1

    # ------------------------------------------------------------ verificação
    problems: list[str] = []

    integrity = conn.execute("PRAGMA integrity_check").fetchone()[0]
    if integrity != "ok":
        problems.append(f"integrity_check = {integrity}")

    fk_violations = conn.execute("PRAGMA foreign_key_check").fetchall()
    if fk_violations:
        problems.append(f"foreign_key_check: {len(fk_violations)} violações")

    after = snapshot(conn)
    quotes_after = quotes_fingerprint(conn)
    conn.close()

    if set(after) != set(before):
        problems.append(
            "o conjunto de ids de agenda_blocks mudou "
            f"(antes {len(before)}, depois {len(after)})"
        )

    for block_id, before_row in before.items():
        after_row = after.get(block_id)
        if after_row is None:
            problems.append(f"registro desapareceu: {block_id}")
            continue
        for column, value in before_row.items():
            if column == "kind":
                continue
            if after_row[column] != value:
                problems.append(
                    f"{block_id}: coluna {column} mudou ({value!r} → "
                    f"{after_row[column]!r})"
                )

    for block_id in to_promote:
        kind = after.get(block_id, {}).get("kind")
        if kind != "event":
            problems.append(f"{block_id}: kind ficou {kind!r} (esperado 'event')")

    if quotes_after != quotes_before:
        problems.append("os orçamentos mudaram — abortar")

    print(f"ESCRITO: {len(to_promote)} registro(s) promovido(s) a evento")
    for block_id in to_promote:
        print(f"  {block_id}  kind=event  updated_at="
              f"{after[block_id]['updated_at']} (inalterado)")
    print(f"  total em agenda_blocks: {len(after)} (era {len(before)})")
    print(f"  orçamentos: impressão digital idêntica ({quotes_before[:12]}…)")

    if problems:
        print()
        print("ATENÇÃO — verificação pós-escrita encontrou problemas:")
        for problem in problems:
            print(f"  * {problem}")
        print(f"  Reverta com: cp {backup_db} {args.db}")
        return 1

    print()
    print("VERIFICADO: integridade ok, sem violação de FK, nenhum registro criado")
    print("ou removido, somente `kind` alterado nos dois eventos, orçamentos intactos.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
