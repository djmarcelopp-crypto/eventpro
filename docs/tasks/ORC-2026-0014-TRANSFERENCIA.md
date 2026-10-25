# ORC-2026-0014 — diagnóstico e transferência para o oficial

Data: 2026-10-20 · Build oficial: `0.3.8+114` (`com.example.eventpro`)

## 1. Por que o orçamento não aparecia

O app oficial lê **um único** banco:

```
~/Library/Containers/com.example.eventpro/Data/Library/Application Support/
    com.example.eventpro/eventpro/db/eventpro.sqlite
```

Esse banco tinha 6 orçamentos (`ORC-2026-0004` … `0009`). O `ORC-2026-0014`
nasceu no ambiente **`pro112`** (bundle `com.example.eventpro.pro112`, container
próprio) e nunca foi copiado para o oficial. Não houve perda: os dois ambientes
nunca compartilharam banco.

## 2. Onde o 0014 existe (somente leitura)

Registro canônico: `id = asst-quote-c285ae4069cac0d4`,
cliente **Janete Machado Moreira** (CPF 596.128.271-68),
evento *Casamento Mayara & Marcos* · 31/10/2026 · Casarão Eventos,
**16 itens**, subtotal **R$ 9.130,00**, desconto **R$ 3.130,00**, total **R$ 6.000,00**.

| Banco | Orçamentos | 0014 |
|---|---|---|
| **pro112** (origem canônica) | 11 | 16 itens · 9130/3130/6000 |
| homolog114 | 13 | idêntico ao pro112 (hash do grafo igual) |
| pro109 | 7 | idêntico, exceto o `id` da linha de histórico |
| `BACKUPS/QUOTE-RECOVERY-2026-10-20/*` | 7 e 11 | idêntico |
| `backups/clone-fix-20261020/*`, `final-114-20261020/*` | 11–13 | idêntico |
| **oficial (antes)** | 6 | **ausente** |

Falsos positivos (mesmo número, outro registro): `eventpro.sqlite.bak-lapidacao-final`
contém `demo-quote-today` / `demo-quote-week` — banco de demonstração, não é o 0014 real.

## 3. Verificações antes da escrita

* aritmética: soma das 16 linhas = R$ 9.130,00; subtotal − desconto = total;
* os 16 `catalog_item_id` existem no catálogo do oficial (63 itens) **com o mesmo nome**;
* nenhuma colisão de `number`, `id` do orçamento, snapshots, 16 linhas, componente ou histórico;
* cliente `01a15902-…b9887` inexistente no oficial (sem conflito de nome/CPF);
* sequência 2026 do oficial em `11` → elevada para `14`;
* `quote_equipment`, `quote_team_members`, `quote_vehicles`,
  `quote_event_day_times`, `quote_revision_changes`, contratos e faturas: 0 registros.

## 4. O que foi escrito

Script: `scripts/transfer_quote_0014_to_official.py` (`--apply`, transação única,
`foreign_keys = ON`). Backup verificado antes:

```
~/OPPERAI-OFICIAL/BACKUPS/QUOTE-0014-2026-10-20-135821/eventpro-antes.sqlite
sha256 81c9757a4ed8da3ed5606350fe3bf5dc83bf54a4a6d8e756960761cb87c6e9ea
```

Inserido: 1 cliente + 1 orçamento + 3 snapshots (cliente, evento, empresa) +
16 linhas + 1 componente de pacote + 1 histórico. Nenhum outro registro tocado.

## 5. Prova

* `integrity_check = ok`, `foreign_key_check` vazio;
* read-back com hash **idêntico** ao da origem (`ad4c65d2…d971d7d52`);
* os 6 orçamentos anteriores com hash idêntico ao backup; catálogo idêntico (63 itens);
* interface: `ORÇAMENTOS • 7`, `ORC-2026-0014` com 16 itens e
  R$ 9.130,00 / R$ 3.130,00 / R$ 6.000,00.
  Evidências: `docs/evidence/114/quote-0014/`.

## 6. Rollback

```bash
cp ~/OPPERAI-OFICIAL/BACKUPS/QUOTE-0014-2026-10-20-135821/eventpro-antes.sqlite \
   ~/Library/Containers/com.example.eventpro/Data/Library/Application\ Support/com.example.eventpro/eventpro/db/eventpro.sqlite
```

Restaura exatamente o estado de 6 orçamentos e 8 clientes.

## 7. Pendência

`ORC-2026-0013` (8 itens, mesmo evento, mesmo total) **continua apenas no pro112**.
Não foi trazido para não criar duplicidade do mesmo evento no oficial. Decisão de
negócio: manter um e encerrar o outro por status — nunca excluir sem autorização.
