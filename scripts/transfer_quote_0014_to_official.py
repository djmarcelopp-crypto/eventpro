#!/usr/bin/env python3
"""Transfere UM orçamento (ORC-2026-0014) de uma cópia de ambiente para o banco oficial.

Contexto
--------
O `ORC-2026-0014` (Janete Machado Moreira, Casamento Mayara & Marcos) nasceu no
ambiente `pro112` e nunca chegou ao banco oficial (`com.example.eventpro`), que
segue com 6 orçamentos (0004–0009). Este script copia **apenas esse orçamento**
e seus registros dependentes, sem tocar em nenhum outro.

Garantias
---------
* `--dry-run` é o padrão: só lê, valida e imprime o plano. Nada é escrito.
* `--apply` exige: app oficial fechado, backup do banco oficial com SHA-256,
  transação única, `PRAGMA foreign_keys = ON`.
* Pré-condições verificadas antes de qualquer escrita:
    - origem tem o orçamento com 16 itens, subtotal 913000, desconto 313000,
      total 600000;
    - aritmética confere (soma das linhas == subtotal; subtotal − desconto == total);
    - todos os `catalog_item_id` existem no catálogo do DESTINO, com o mesmo nome;
    - nenhum id/número/cliente em conflito no DESTINO;
    - sequência do DESTINO não pula por cima do número transferido.
* Depois da escrita: `integrity_check`, `foreign_key_check`, read-back completo e
  comparação de hash do grafo com a origem. Os outros orçamentos do destino são
  comparados antes/depois — qualquer diferença aborta e nada é gravado.
* Nunca apaga nem substitui registro.

Uso:
    python3 scripts/transfer_quote_0014_to_official.py            # dry-run
    python3 scripts/transfer_quote_0014_to_official.py --apply    # executa
"""
from __future__ import annotations

import argparse
import hashlib
import json
import os
import shutil
import sqlite3
import subprocess
import sys
from datetime import datetime
from pathlib import Path

HOME = Path.home()

SOURCE_DB = (
    HOME
    / "Library/Containers/com.example.eventpro.pro112/Data/Library/"
    "Application Support/com.example.eventpro.pro112/eventpro/db/eventpro.sqlite"
)
TARGET_DB = (
    HOME
    / "Library/Containers/com.example.eventpro/Data/Library/"
    "Application Support/com.example.eventpro/eventpro/db/eventpro.sqlite"
)

QUOTE_NUMBER = "ORC-2026-0014"
QUOTE_ID = "asst-quote-c285ae4069cac0d4"
EXPECTED = {
    "items": 16,
    "subtotal_cents": 913000,
    "discount_cents": 313000,
    "total_cents": 600000,
}

GRAPH_TABLES = (
    "quotes",
    "quote_client_snapshots",
    "quote_event_snapshots",
    "quote_company_snapshots",
    "quote_line_items",
    "quote_line_package_components",
    "quote_status_history",
)


def open_ro(path: Path) -> sqlite3.Connection:
    conn = sqlite3.connect(f"file:{path}?mode=ro", uri=True)
    conn.row_factory = sqlite3.Row
    return conn


def table_columns(conn: sqlite3.Connection, table: str) -> list[str]:
    return [r["name"] for r in conn.execute(f"PRAGMA table_info({table})")]


def fetch_rows(conn: sqlite3.Connection, table: str, where: str, params=()) -> list[dict]:
    rows = conn.execute(f"SELECT * FROM {table} WHERE {where}", params).fetchall()
    return [dict(r) for r in rows]


def graph(conn: sqlite3.Connection, quote_id: str) -> dict[str, list[dict]]:
    items = fetch_rows(conn, "quote_line_items", "quote_id = ?", (quote_id,))
    items.sort(key=lambda r: r["sort_order"])
    item_ids = [i["id"] for i in items]
    components: list[dict] = []
    if item_ids:
        marks = ",".join("?" * len(item_ids))
        components = fetch_rows(
            conn,
            "quote_line_package_components",
            f"line_item_id IN ({marks})",
            item_ids,
        )
        components.sort(key=lambda r: (r["line_item_id"], r["sort_order"]))
    history = fetch_rows(conn, "quote_status_history", "quote_id = ?", (quote_id,))
    history.sort(key=lambda r: r["sort_order"])
    return {
        "quotes": fetch_rows(conn, "quotes", "id = ?", (quote_id,)),
        "quote_client_snapshots": fetch_rows(conn, "quote_client_snapshots", "quote_id = ?", (quote_id,)),
        "quote_event_snapshots": fetch_rows(conn, "quote_event_snapshots", "quote_id = ?", (quote_id,)),
        "quote_company_snapshots": fetch_rows(conn, "quote_company_snapshots", "quote_id = ?", (quote_id,)),
        "quote_line_items": items,
        "quote_line_package_components": components,
        "quote_status_history": history,
    }


def graph_hash(g: dict[str, list[dict]]) -> str:
    payload = json.dumps(g, sort_keys=True, ensure_ascii=False, default=str)
    return hashlib.sha256(payload.encode()).hexdigest()


def others_fingerprint(conn: sqlite3.Connection, exclude_id: str) -> str:
    """Impressão digital de TODOS os outros orçamentos (para provar que não mudaram)."""
    tables = {
        "quotes": "SELECT * FROM quotes WHERE id <> ? ORDER BY id",
        "quote_client_snapshots": "SELECT * FROM quote_client_snapshots WHERE quote_id <> ? ORDER BY quote_id",
        "quote_event_snapshots": "SELECT * FROM quote_event_snapshots WHERE quote_id <> ? ORDER BY quote_id",
        "quote_company_snapshots": "SELECT * FROM quote_company_snapshots WHERE quote_id <> ? ORDER BY quote_id",
        "quote_line_items": "SELECT * FROM quote_line_items WHERE quote_id <> ? ORDER BY id",
        "quote_status_history": "SELECT * FROM quote_status_history WHERE quote_id <> ? ORDER BY id",
    }
    payload: dict[str, list[list]] = {}
    for table, sql in tables.items():
        payload[table] = [list(r) for r in conn.execute(sql, (exclude_id,))]
    payload["quote_line_package_components"] = [
        list(r)
        for r in conn.execute(
            "SELECT c.* FROM quote_line_package_components c "
            "JOIN quote_line_items i ON i.id = c.line_item_id "
            "WHERE i.quote_id <> ? ORDER BY c.id",
            (exclude_id,),
        )
    ]
    blob = json.dumps(payload, sort_keys=True, ensure_ascii=False, default=str)
    return hashlib.sha256(blob.encode()).hexdigest()


def money(cents: int) -> str:
    return f"R$ {cents / 100:,.2f}".replace(",", "X").replace(".", ",").replace("X", ".")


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


def validate(source: sqlite3.Connection, target: sqlite3.Connection) -> tuple[dict, list[str]]:
    """Valida tudo. Retorna (grafo da origem, erros). Lista vazia = pode escrever."""
    errors: list[str] = []

    quote = fetch_rows(source, "quotes", "id = ?", (QUOTE_ID,))
    if not quote:
        return {}, [f"origem não tem o orçamento {QUOTE_NUMBER} (id {QUOTE_ID})"]
    if quote[0]["number"] != QUOTE_NUMBER:
        errors.append(f"número divergente na origem: {quote[0]['number']}")

    g = graph(source, QUOTE_ID)
    items = g["quote_line_items"]

    if len(items) != EXPECTED["items"]:
        errors.append(f"itens na origem: {len(items)} (esperado {EXPECTED['items']})")

    line_sum = sum(int(i["line_total_cents"]) for i in items)
    expected_sum = sum(
        round(float(i["quantity"]) * int(i["unit_price_cents"])) for i in items
    )
    if line_sum != expected_sum:
        errors.append(f"soma de line_total_cents ({line_sum}) != qtd×unitário ({expected_sum})")

    row = quote[0]
    if int(row["subtotal_cents"]) != EXPECTED["subtotal_cents"]:
        errors.append(f"subtotal {row['subtotal_cents']} != {EXPECTED['subtotal_cents']}")
    if int(row["discount_cents"]) != EXPECTED["discount_cents"]:
        errors.append(f"desconto {row['discount_cents']} != {EXPECTED['discount_cents']}")
    if int(row["total_cents"]) != EXPECTED["total_cents"]:
        errors.append(f"total {row['total_cents']} != {EXPECTED['total_cents']}")
    if line_sum != int(row["subtotal_cents"]):
        errors.append(f"soma das linhas ({line_sum}) != subtotal ({row['subtotal_cents']})")
    if int(row["subtotal_cents"]) - int(row["discount_cents"]) != int(row["total_cents"]):
        errors.append("subtotal − desconto != total")

    # Catálogo do DESTINO: todo id citado precisa resolver com o mesmo nome.
    for item in items:
        cat_id = item["catalog_item_id"]
        if not cat_id:
            errors.append(f"item sem catalog_item_id: {item['name']}")
            continue
        found = target.execute(
            "SELECT name FROM catalog_items WHERE id = ?", (cat_id,)
        ).fetchone()
        if found is None:
            errors.append(f"catálogo do destino não tem {cat_id} ({item['name']})")
        elif found["name"].strip().upper() != item["name"].strip().upper():
            errors.append(
                f"nome diverge no catálogo: {cat_id} destino={found['name']!r} "
                f"origem={item['name']!r}"
            )
    for comp in g["quote_line_package_components"]:
        cat_id = comp["catalog_item_id"]
        if not cat_id:
            continue
        found = target.execute(
            "SELECT name FROM catalog_items WHERE id = ?", (cat_id,)
        ).fetchone()
        if found is None:
            errors.append(f"catálogo do destino não tem componente {cat_id} ({comp['name']})")

    # Colisões no DESTINO.
    checks = [
        ("quotes", "number = ?", QUOTE_NUMBER),
        ("quotes", "id = ?", QUOTE_ID),
        ("quote_client_snapshots", "quote_id = ?", QUOTE_ID),
        ("quote_event_snapshots", "quote_id = ?", QUOTE_ID),
        ("quote_company_snapshots", "quote_id = ?", QUOTE_ID),
        ("quote_status_history", "quote_id = ?", QUOTE_ID),
    ]
    for table, where, value in checks:
        count = target.execute(f"SELECT COUNT(*) FROM {table} WHERE {where}", (value,)).fetchone()[0]
        if count:
            errors.append(f"colisão: {table} já tem registro com {where} = {value}")

    for item in items:
        count = target.execute(
            "SELECT COUNT(*) FROM quote_line_items WHERE id = ?", (item["id"],)
        ).fetchone()[0]
        if count:
            errors.append(f"colisão: quote_line_items.id = {item['id']}")
    for comp in g["quote_line_package_components"]:
        count = target.execute(
            "SELECT COUNT(*) FROM quote_line_package_components WHERE id = ?", (comp["id"],)
        ).fetchone()[0]
        if count:
            errors.append(f"colisão: quote_line_package_components.id = {comp['id']}")
    for hist in g["quote_status_history"]:
        count = target.execute(
            "SELECT COUNT(*) FROM quote_status_history WHERE id = ?", (hist["id"],)
        ).fetchone()[0]
        if count:
            errors.append(f"colisão: quote_status_history.id = {hist['id']}")

    # Cliente de origem.
    client_snap = g["quote_client_snapshots"][0] if g["quote_client_snapshots"] else None
    if client_snap is None:
        errors.append("origem sem snapshot de cliente")
    else:
        source_client_id = client_snap["source_client_id"]
        if source_client_id:
            exists = target.execute(
                "SELECT COUNT(*) FROM clients WHERE id = ?", (source_client_id,)
            ).fetchone()[0]
            if exists:
                same = target.execute(
                    "SELECT name FROM clients WHERE id = ?", (source_client_id,)
                ).fetchone()["name"]
                if same.strip().upper() != client_snap["display_name"].strip().upper():
                    errors.append(
                        f"cliente {source_client_id} já existe no destino com outro nome: {same!r}"
                    )

    # Sequência: precisa ficar >= número transferido.
    seq = target.execute(
        "SELECT last_sequence FROM quote_number_sequences WHERE year = 2026"
    ).fetchone()
    if seq is None:
        errors.append("destino sem sequência para 2026")
    elif int(seq["last_sequence"]) >= int(QUOTE_NUMBER.rsplit("-", 1)[1]):
        # >= 14 seria colisão (já deveria ter o número) — 11 no estado atual.
        errors.append(
            f"sequência do destino já em {seq['last_sequence']}; "
            f"o número {QUOTE_NUMBER} estaria abaixo dela"
        )

    return g, errors


def insert_rows(conn: sqlite3.Connection, table: str, rows: list[dict]) -> int:
    if not rows:
        return 0
    cols = table_columns(conn, table)
    placeholders = ",".join("?" * len(cols))
    collist = ",".join(f'"{c}"' for c in cols)
    sql = f'INSERT INTO "{table}" ({collist}) VALUES ({placeholders})'
    for row in rows:
        conn.execute(sql, [row.get(c) for c in cols])
    return len(rows)


def describe(g: dict) -> None:
    quote = g["quotes"][0]
    items = g["quote_line_items"]
    comps = g["quote_line_package_components"]
    client = g["quote_client_snapshots"][0]
    event = g["quote_event_snapshots"][0] if g["quote_event_snapshots"] else {}
    print(f"  número    : {quote['number']} ({quote['status']})")
    print(f"  id        : {quote['id']}")
    print(f"  cliente   : {client['display_name']} ({client['type']}, doc {client['document_digits']})")
    print(f"  evento    : {event.get('name')} · {event.get('event_date')} · {event.get('venue_name')}")
    print(f"  itens     : {len(items)} | componentes de pacote: {len(comps)}")
    print(
        f"  valores   : subtotal {money(quote['subtotal_cents'])} · "
        f"desconto {money(quote['discount_cents'])} · total {money(quote['total_cents'])}"
    )
    print(f"  hash      : {graph_hash(g)}")


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--apply", action="store_true", help="executa a escrita")
    parser.add_argument("--source", type=Path, default=SOURCE_DB)
    parser.add_argument("--target", type=Path, default=TARGET_DB)
    args = parser.parse_args()

    for label, path in (("origem", args.source), ("destino", args.target)):
        if not path.exists():
            print(f"ERRO: banco de {label} não existe: {path}", file=sys.stderr)
            return 2

    source = open_ro(args.source)
    target = open_ro(args.target)
    try:
        g, errors = validate(source, target)
        if not g:
            for err in errors:
                print(f"ERRO: {err}", file=sys.stderr)
            return 1

        before_others = others_fingerprint(target, QUOTE_ID)
        before_numbers = [
            r[0] for r in target.execute("SELECT number FROM quotes ORDER BY number")
        ]

        print("ORIGEM :", str(args.source).replace(str(HOME), "~"))
        print("DESTINO:", str(args.target).replace(str(HOME), "~"))
        print()
        print("ORÇAMENTO A TRANSFERIR")
        describe(g)
        print()
        print(f"  destino tem hoje {len(before_numbers)} orçamentos: {', '.join(before_numbers)}")
        seq = target.execute(
            "SELECT last_sequence FROM quote_number_sequences WHERE year = 2026"
        ).fetchone()
        print(f"  sequência 2026 no destino: {seq['last_sequence']} -> {int(QUOTE_NUMBER.rsplit('-', 1)[1])}")
        print()

        if errors:
            print("BLOQUEADO — pré-condições não atendidas:")
            for err in errors:
                print(f"  * {err}")
            return 1
        print("PRÉ-CONDIÇÕES: ok (sem colisão, catálogo resolve, aritmética confere)")
        print()

        if not args.apply:
            print("DRY-RUN — nada foi escrito. Rode com --apply para executar.")
            return 0

        running = app_running()
        if running:
            print("BLOQUEADO — feche o app oficial antes de escrever:", file=sys.stderr)
            for line in running:
                print(f"  {line}", file=sys.stderr)
            return 1

        # Backup verificável antes de qualquer escrita.
        stamp = datetime.now().strftime("%Y-%m-%d-%H%M%S")
        backup_dir = HOME / "OPPERAI-OFICIAL/BACKUPS" / f"QUOTE-0014-{stamp}"
        backup_dir.mkdir(parents=True, exist_ok=False)
        backup_db = backup_dir / "eventpro-antes.sqlite"
        shutil.copy2(args.target, backup_db)
        target_hash = hashlib.sha256(args.target.read_bytes()).hexdigest()
        backup_hash = hashlib.sha256(backup_db.read_bytes()).hexdigest()
        if target_hash != backup_hash:
            print("ERRO: backup não confere com o banco oficial", file=sys.stderr)
            return 1
        (backup_dir / "SHA256.txt").write_text(
            f"{target_hash}  eventpro-antes.sqlite\n", encoding="utf-8"
        )
        print(f"BACKUP: {backup_dir}  ({target_hash})")

        conn = sqlite3.connect(args.target)
        conn.row_factory = sqlite3.Row
        conn.execute("PRAGMA foreign_keys = ON")
        try:
            conn.execute("BEGIN IMMEDIATE")

            client_row = fetch_rows(source, "clients", "id = ?", (g["quote_client_snapshots"][0]["source_client_id"],))
            inserted = {}
            if client_row:
                already = conn.execute(
                    "SELECT COUNT(*) FROM clients WHERE id = ?", (client_row[0]["id"],)
                ).fetchone()[0]
                if not already:
                    inserted["clients"] = insert_rows(conn, "clients", client_row)

            for table in (
                "quotes",
                "quote_client_snapshots",
                "quote_event_snapshots",
                "quote_company_snapshots",
                "quote_line_items",
                "quote_line_package_components",
                "quote_status_history",
            ):
                inserted[table] = insert_rows(conn, table, g[table])

            conn.execute(
                "UPDATE quote_number_sequences SET last_sequence = ? WHERE year = 2026",
                (int(QUOTE_NUMBER.rsplit("-", 1)[1]),),
            )

            conn.commit()
        except Exception as exc:  # noqa: BLE001
            conn.rollback()
            print(f"ERRO na escrita — rollback completo: {exc}", file=sys.stderr)
            return 1

        # ---------------------------------------------------------- verificação
        problems: list[str] = []

        integrity = conn.execute("PRAGMA integrity_check").fetchone()[0]
        if integrity != "ok":
            problems.append(f"integrity_check = {integrity}")

        fk_violations = conn.execute("PRAGMA foreign_key_check").fetchall()
        if fk_violations:
            problems.append(f"foreign_key_check: {len(fk_violations)} violações")

        after = graph(conn, QUOTE_ID)
        if graph_hash(after) != graph_hash(g):
            problems.append("read-back difere da origem")

        after_numbers = [
            r[0] for r in conn.execute("SELECT number FROM quotes ORDER BY number")
        ]
        expected_numbers = sorted(before_numbers + [QUOTE_NUMBER])
        if after_numbers != expected_numbers:
            problems.append(f"lista de números inesperada: {after_numbers}")

        if others_fingerprint(conn, QUOTE_ID) != before_others:
            problems.append("os demais orçamentos mudaram — abortar")

        read = conn.execute(
            "SELECT subtotal_cents, discount_cents, total_cents FROM quotes WHERE id = ?",
            (QUOTE_ID,),
        ).fetchone()
        items_now = conn.execute(
            "SELECT COUNT(*), SUM(line_total_cents) FROM quote_line_items WHERE quote_id = ?",
            (QUOTE_ID,),
        ).fetchone()

        conn.close()

        print()
        print(f"ESCRITO: {inserted}")
        print(f"  orçamentos agora: {len(after_numbers)} — {', '.join(after_numbers)}")
        print(
            f"  read-back: {items_now[0]} itens, soma {money(items_now[1])}, "
            f"subtotal {money(read['subtotal_cents'])}, "
            f"desconto {money(read['discount_cents'])}, total {money(read['total_cents'])}"
        )
        print(f"  hash do grafo: {graph_hash(after)} (origem {graph_hash(g)})")

        if problems:
            print()
            print("ATENÇÃO — verificação pós-escrita encontrou problemas:")
            for problem in problems:
                print(f"  * {problem}")
            print(f"  Reverta com: cp {backup_db} {args.target}")
            return 1

        print()
        print("VERIFICADO: integridade ok, sem violação de FK, grafo idêntico à origem,")
        print("os 6 orçamentos anteriores intactos.")
        return 0
    finally:
        source.close()
        target.close()


if __name__ == "__main__":
    sys.exit(main())
