#!/usr/bin/env python3
"""Diagnóstico SOMENTE LEITURA do ORC-2026-0014 em todos os bancos do OPPER.

Abre cada arquivo em modo `ro` (URI `mode=ro`) e nunca escreve. Reporta, para
os números procurados, cliente, contagem de itens, componentes de pacote,
subtotal, desconto e total — além da situação geral do banco (integridade,
sequência, quantos orçamentos).

Uso:
    python3 scripts/diagnose_orc_0014_readonly.py
"""
from __future__ import annotations

import os
import sqlite3
import sys
from pathlib import Path

HOME = Path.home()
NUMBERS = ("ORC-2026-0013", "ORC-2026-0014", "ORC-2026-0016", "ORC-2026-0017")


def candidate_dbs() -> list[Path]:
    """Só bancos do OPPER: containers com.example.eventpro* e pastas do projeto."""
    found: list[Path] = []

    containers = HOME / "Library/Containers"
    if containers.exists():
        for container in containers.glob("com.example.eventpro*"):
            if not container.is_dir():
                continue
            for path in container.rglob("eventpro.sqlite*"):
                if path.is_file():
                    found.append(path)

    for root in [
        HOME / "OPPERAI-OFICIAL",
        HOME / "OPPERAI-QUARENTENA",
        HOME / "eventpro/backups",
        HOME / "eventpro/.backups_eventpro",
    ]:
        if not root.exists():
            continue
        for path in root.rglob("*"):
            if not path.is_file():
                continue
            name = path.name
            if not (
                name.endswith(".sqlite")
                or ".sqlite." in name
                or name.endswith(".db")
            ):
                continue
            found.append(path)

    return sorted(set(found))


def money(cents: int | None) -> str:
    if cents is None:
        return "n/d"
    return f"R$ {cents / 100:,.2f}".replace(",", "X").replace(".", ",").replace("X", ".")


def inspect(path: Path) -> dict | None:
    uri = f"file:{path}?mode=ro"
    try:
        conn = sqlite3.connect(uri, uri=True, timeout=3)
    except sqlite3.Error as exc:
        return {"path": path, "error": str(exc)}
    try:
        conn.row_factory = sqlite3.Row
        cur = conn.cursor()
        cur.execute("PRAGMA integrity_check")
        integrity = cur.fetchone()[0]

        cur.execute("SELECT COUNT(*) FROM quotes")
        total_quotes = cur.fetchone()[0]

        cur.execute("SELECT number FROM quotes ORDER BY number")
        numbers = [r[0] for r in cur.fetchall()]

        cur.execute("SELECT year, last_sequence FROM quote_number_sequences")
        sequences = [tuple(r) for r in cur.fetchall()]

        hits = {}
        for number in NUMBERS:
            cur.execute(
                "SELECT id, number, status, subtotal_cents, discount_cents, "
                "total_cents, notes, created_at FROM quotes WHERE number = ?",
                (number,),
            )
            row = cur.fetchone()
            if row is None:
                continue
            quote_id = row["id"]
            cur.execute(
                "SELECT COUNT(*), COALESCE(SUM(quantity), 0) "
                "FROM quote_line_items WHERE quote_id = ?",
                (quote_id,),
            )
            item_count, qty_sum = cur.fetchone()
            cur.execute(
                "SELECT COUNT(*) FROM quote_line_package_components c "
                "JOIN quote_line_items i ON i.id = c.line_item_id "
                "WHERE i.quote_id = ?",
                (quote_id,),
            )
            components = cur.fetchone()[0]
            cur.execute(
                "SELECT display_name FROM quote_client_snapshots WHERE quote_id = ?",
                (quote_id,),
            )
            client_row = cur.fetchone()
            client = client_row["display_name"] if client_row else "(sem snapshot)"
            hits[number] = {
                "id": quote_id,
                "client": client,
                "status": row["status"],
                "subtotal": row["subtotal_cents"],
                "discount": row["discount_cents"],
                "total": row["total_cents"],
                "items": item_count,
                "qty_sum": qty_sum,
                "components": components,
                "notes": (row["notes"] or "")[:120],
                "created_at": row["created_at"],
            }
        return {
            "path": path,
            "integrity": integrity,
            "total_quotes": total_quotes,
            "numbers": numbers,
            "sequences": sequences,
            "hits": hits,
        }
    except sqlite3.Error as exc:
        return {"path": path, "error": str(exc)}
    finally:
        conn.close()


def main() -> int:
    dbs = candidate_dbs()
    print(f"bancos encontrados: {len(dbs)}\n")
    relevant = []
    for path in dbs:
        info = inspect(path)
        if info is None:
            continue
        if "error" in info:
            continue
        if info["hits"]:
            relevant.append(info)

    for info in relevant:
        try:
            shown = str(info["path"]).replace(str(HOME), "~")
        except Exception:
            shown = str(info["path"])
        size = info["path"].stat().st_size
        mtime = info["path"].stat().st_mtime
        print("=" * 100)
        print(shown)
        print(
            f"  {size} bytes | integridade={info['integrity']} | "
            f"orçamentos={info['total_quotes']} | números={','.join(info['numbers'])}"
        )
        print(f"  sequência: {info['sequences']}")
        for number, hit in info["hits"].items():
            print(
                f"  -> {number}: id={hit['id']}\n"
                f"     cliente={hit['client']!r} status={hit['status']}\n"
                f"     itens={hit['items']} qtd_total={hit['qty_sum']} "
                f"componentes_pacote={hit['components']}\n"
                f"     subtotal={money(hit['subtotal'])} "
                f"desconto={money(hit['discount'])} total={money(hit['total'])}\n"
                f"     notes={hit['notes']!r}"
            )
    print()
    print(f"bancos com algum dos números procurados: {len(relevant)}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
