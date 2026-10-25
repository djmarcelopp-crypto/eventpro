"""Repara a clonagem com valores zerados (`ORC-2026-0013`) no banco ativo.

O orçamento nasceu de uma reprodução do `ORC-2026-0006` em que o modelo leu os
itens mas não os preços: oito linhas com nome e quantidade corretos, preço zero,
sem vínculo ao catálogo e sem composição de pacotes — enquanto as observações do
próprio orçamento diziam "Valor total R$ 6.000,00".

A reparação é NÃO DESTRUTIVA e idempotente:
  * preenche preço unitário, total da linha, descrição, unidade e
    `catalog_item_id` de cada linha a partir do item de mesma ordem do 0006;
  * replica a composição dos pacotes;
  * recalcula subtotal/desconto/total (R$ 8.800 − R$ 2.800 = R$ 6.000).

Número, status, cliente, evento, observações e datas do 0013 são preservados.
O `ORC-2026-0006` é somente leitura.
"""

from __future__ import annotations

import hashlib
import sqlite3
import sys
import uuid

DB = sys.argv[1]
SOURCE = "ORC-2026-0006"
TARGET = "ORC-2026-0013"


def fingerprint(conn: sqlite3.Connection, number: str) -> str:
    """Hash estável do conteúdo do orçamento (cabeçalho + linhas + composição)."""
    rows = conn.execute(
        """
        SELECT q.number, q.status, q.subtotal_cents, q.discount_cents,
               q.freight_cents, q.total_cents,
               i.sort_order, i.name, i.unit, i.quantity, i.unit_price_cents,
               i.line_total_cents, i.catalog_item_id, i.description
        FROM quotes q
        JOIN quote_line_items i ON i.quote_id = q.id
        WHERE q.number = ?
        ORDER BY i.sort_order
        """,
        (number,),
    ).fetchall()
    components = conn.execute(
        """
        SELECT i.sort_order, c.sort_order, c.name, c.unit, c.type_label,
               c.category_label, c.quantity_per_package, c.catalog_item_id
        FROM quotes q
        JOIN quote_line_items i ON i.quote_id = q.id
        JOIN quote_line_package_components c ON c.line_item_id = i.id
        WHERE q.number = ?
        ORDER BY i.sort_order, c.sort_order
        """,
        (number,),
    ).fetchall()
    payload = repr((rows, components)).encode()
    return hashlib.sha256(payload).hexdigest()


def main() -> int:
    conn = sqlite3.connect(DB)
    conn.execute("PRAGMA foreign_keys = ON")

    source_id = conn.execute(
        "SELECT id FROM quotes WHERE number = ?", (SOURCE,)
    ).fetchone()
    target_id = conn.execute(
        "SELECT id FROM quotes WHERE number = ?", (TARGET,)
    ).fetchone()
    if not source_id or not target_id:
        print("ERRO: origem ou destino ausente")
        return 1
    source_id, target_id = source_id[0], target_id[0]

    source_fp_before = fingerprint(conn, SOURCE)

    source_lines = conn.execute(
        """
        SELECT id, sort_order, name, description, unit, quantity,
               unit_price_cents, line_total_cents, catalog_item_id
        FROM quote_line_items WHERE quote_id = ? ORDER BY sort_order
        """,
        (source_id,),
    ).fetchall()
    target_lines = conn.execute(
        """
        SELECT id, sort_order, name, quantity
        FROM quote_line_items WHERE quote_id = ? ORDER BY sort_order
        """,
        (target_id,),
    ).fetchall()

    if len(source_lines) != len(target_lines):
        print(
            f"ERRO: contagem divergente (origem {len(source_lines)}, "
            f"destino {len(target_lines)})"
        )
        return 1

    for src, dst in zip(source_lines, target_lines):
        if src[2].strip().upper() != dst[2].strip().upper():
            print(f"ERRO: item fora de ordem: {src[2]!r} != {dst[2]!r}")
            return 1

    subtotal = 0
    with conn:  # transação única
        for src, dst in zip(source_lines, target_lines):
            _, sort_order, name, description, unit, quantity, unit_price, _, catalog_id = src
            line_total = round(quantity * unit_price)
            subtotal += line_total
            conn.execute(
                """
                UPDATE quote_line_items
                   SET description = ?, unit = ?, unit_price_cents = ?,
                       line_total_cents = ?, catalog_item_id = ?
                 WHERE id = ?
                """,
                (description, unit, unit_price, line_total, catalog_id, dst[0]),
            )

            # composição: substitui apenas o que pertence a esta linha
            conn.execute(
                "DELETE FROM quote_line_package_components WHERE line_item_id = ?",
                (dst[0],),
            )
            components = conn.execute(
                """
                SELECT catalog_item_id, name, unit, type_label, category_label,
                       quantity_per_package
                  FROM quote_line_package_components
                 WHERE line_item_id = ?
                 ORDER BY sort_order
                """,
                (src[0],),
            ).fetchall()
            for order, component in enumerate(components):
                # A ordem das colunas do INSERT tem de espelhar exatamente a
                # ordem do SELECT acima. A primeira versão deste script
                # selecionava `name` primeiro e inseria em `catalog_item_id`:
                # a composição inteira saía deslocada (nome no id, quantidade
                # no rótulo) e nenhuma checagem olhava para isso.
                conn.execute(
                    """
                    INSERT INTO quote_line_package_components
                        (id, line_item_id, sort_order, catalog_item_id, name,
                         unit, type_label, category_label, quantity_per_package)
                    VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
                    """,
                    (str(uuid.uuid4()), dst[0], order, *component),
                )

        discount = conn.execute(
            "SELECT discount_cents FROM quotes WHERE id = ?", (source_id,)
        ).fetchone()[0]
        freight = conn.execute(
            "SELECT freight_cents FROM quotes WHERE id = ?", (source_id,)
        ).fetchone()[0]
        # O desconto acompanha a origem: as observações do 0013 já declaram
        # "Valor total R$ 6.000,00", que é exatamente 8.800 − 2.800.
        conn.execute(
            """
            UPDATE quotes
               SET subtotal_cents = ?, discount_cents = ?, freight_cents = ?,
                   total_cents = ?, updated_at = updated_at
             WHERE id = ?
            """,
            (subtotal, discount, freight, subtotal - discount + freight, target_id),
        )

    source_fp_after = fingerprint(conn, SOURCE)
    if source_fp_before != source_fp_after:
        print("ERRO: o orçamento de origem foi alterado")
        return 1

    # ------------------------------------------------ verificação pós-escrita
    header = conn.execute(
        "SELECT subtotal_cents, discount_cents, freight_cents, total_cents, notes "
        "FROM quotes WHERE id = ?",
        (target_id,),
    ).fetchone()
    items = conn.execute(
        "SELECT name, quantity, unit_price_cents, line_total_cents, catalog_item_id "
        "FROM quote_line_items WHERE quote_id = ? ORDER BY sort_order",
        (target_id,),
    ).fetchall()
    component_count = conn.execute(
        """
        SELECT COUNT(*) FROM quote_line_package_components c
        JOIN quote_line_items i ON i.id = c.line_item_id
        WHERE i.quote_id = ?
        """,
        (target_id,),
    ).fetchone()[0]
    unpriced = [row[0] for row in items if row[2] == 0]
    uncatalogued = [row[0] for row in items if not row[4]]
    sum_items = sum(row[3] for row in items)

    # Composição: compara CAMPO A CAMPO com a origem. É esta comparação que
    # pega um deslocamento de colunas — contar linhas não pega.
    composed = lambda number: conn.execute(
        """
        SELECT i.sort_order, c.sort_order, c.catalog_item_id, c.name, c.unit,
               c.type_label, c.category_label, c.quantity_per_package
        FROM quotes q
        JOIN quote_line_items i ON i.quote_id = q.id
        JOIN quote_line_package_components c ON c.line_item_id = i.id
        WHERE q.number = ?
        ORDER BY i.sort_order, c.sort_order
        """,
        (number,),
    ).fetchall()
    source_components = composed(SOURCE)
    target_components = composed(TARGET)
    components_match = source_components == target_components

    print(f"subtotal={header[0]} desconto={header[1]} frete={header[2]} total={header[3]}")
    print(f"itens={len(items)} componentes={component_count} soma_itens={sum_items}")
    print(f"sem_preco={unpriced} sem_catalogo={uncatalogued}")
    print(f"composicao_identica={components_match}")
    print(f"origem_intacta={source_fp_before == source_fp_after}")
    print(f"integrity={conn.execute('PRAGMA integrity_check').fetchone()[0]}")
    print(f"foreign_keys={conn.execute('PRAGMA foreign_key_check').fetchall()}")

    ok = (
        header[0] == sum_items
        and header[0] - header[1] + header[2] == header[3]
        and header[3] == 600000
        and not unpriced
        and not uncatalogued
        and components_match
        and source_fp_before == source_fp_after
    )
    print("RESULTADO=" + ("OK" if ok else "FALHOU"))
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
