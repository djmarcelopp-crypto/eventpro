# FASE FINAL — HOMOLOGAÇÃO 114 E PROTEÇÃO DA CLONAGEM

**Data:** 20/10/2026 (execução final)
**Branch:** `recovery/eventpro-congelado-aprovado` — working tree, **sem commit/push/deploy**
**Artefato:** `~/OPPERAI-OFICIAL/HOMOLOGACAO/0.3.8+114/OPPER PRO HOMOLOG 114.app`
**Bundle:** `com.example.eventpro.homolog114` · `0.3.8+114`
`kernel_blob.bin` sha256 `84c7d610531a59f42ebaecf96098f41bc7dff956c9d88979fe0a2534fa0bf8d6`

---

## 1. Correções aplicadas nesta rodada

### 1.1 Laço de reenvio — eliminado

`lib/features/quotes/assistant/quote_create_write_port.dart`

O modelo reusa `operationId` (`copy-<número>`) e **reescreve a observação** a cada
tentativa. Quando o rascunho já existia, a conferência estrita comparava um texto
que o registro não tem, recusava e pedia "reenvio" — indefinidamente, porque esse
caminho não altera o rascunho existente.

Agora um `operationId` **nomeado** que já produziu rascunho resolve em
`_replay`: a operação termina, devolvendo o que está gravado (`created: false`,
`alreadyExisted: true`). Se houver divergência, ela vem em `divergedFields` e num
`notice` que nomeia o orçamento — nunca um pedido de reenvio.

Sem `operationId`, o id é derivado da proposta e uma divergência continua sendo
recusa (colisão, não replay): fundir duas propostas em silêncio seria pior.

### 1.2 Observações desatualizadas — eliminadas na origem

`lib/features/quotes/utils/quote_clone_note.dart` (novo)

A cópia nascia com "desconto de R$ 2.800,00" nas observações. Depois da edição o
número deixava de ser verdade — e é esse texto que vai no PDF. A observação de
uma cópia agora registra só o fato permanente:

> Cópia do orçamento ORC-2026-0006. Itens, quantidades, preços e pacotes iguais
> aos da origem; desconto e total conforme este orçamento.

Frase alguma com valor monetário é persistida nesse caminho, então nenhuma
edição posterior torna o texto falso. A mesma normalização roda em `prepare` e
`execute`, o que também estabiliza a identidade da proposta — os dois defeitos
tinham a mesma raiz.

## 2. ORC-2026-0011 — resolvido

Rascunho de teste no banco oficial (`Teste Clonagem UI`, `asst-op-4ed666be990efe8a`).

| Etapa | Evidência |
|-------|-----------|
| Backup verificado antes | `backups/official-0011-removal-20261020/official-before-0011-removal-20261020-124856.sqlite` — `integrity_check = ok`, 7 orçamentos |
| Identidade conferida | cliente `Teste Clonagem UI` + id `asst-op-…` (não era dado real) |
| Auditoria do removido | `removed-ORC-2026-0011.json` (8 itens, 16 componentes, snapshots) |
| Remoção | transação única, `foreign_keys = ON` |
| Depois | 6 orçamentos (0004–0009), `integrity_check = ok`, `foreign_key_check` vazio, 0 órfãos em itens/componentes/snapshots |
| Dados reais | os 6 orçamentos são **idênticos** ao backup, campo a campo, com hash por orçamento |
| Numeração | sequência preservada (`2026 | 11`): o número 0011 não é reutilizado |

Nenhum backup antigo foi restaurado e nenhum orçamento real foi tocado.

## 3. Testes

| Verificação | Resultado |
|-------------|-----------|
| `flutter analyze` | 0 erro; issues pré-existentes (infos/warnings), **nenhuma** nos arquivos desta fase |
| Suíte completa | **6704 passing / 26 skipped / 0 failures** |
| `quote_clone_replay_test.dart` (novo) | 10/10 — observações, idempotência, replay terminal, divergência, aprovado, parsing |
| `test/features/quotes/assistant/` | 159/159 |
| Modelo real (DeepSeek), cenários B–F | 5/5 — clone revalidado: 8 itens + 16 componentes contra o catálogo |
| PDF do clone | 4/4 — geração, total novo, nenhum envio, emissor ausente bloqueia |

Logs em `docs/evidence/114/` (`full-suite-final.log`, `unit-and-homolog-tests.log`,
`conversational-real-model.log`, `ui-clone-final.log`).

## 4. Homologação da interface (build 114, app real)

`integration_test/quote_clone_play_ui_test.dart`, container
`com.example.eventpro.homolog114`, guarda que recusa rodar fora de `.homolog`.

| | `0006` (origem) | `0016` (clone) | `0017` (clone editado) |
|---|---|---|---|
| Itens / componentes | 8 / 16 | 8 / 16 idênticos | 8 / 16 idênticos |
| Subtotal | R$ 8.800,00 | R$ 8.800,00 | R$ 8.800,00 |
| Desconto | R$ 2.800,00 | R$ 2.800,00 | R$ 0,00 |
| Total | R$ 6.000,00 | R$ 6.000,00 | **R$ 8.800,00** |
| Status | `approved` | `draft` | `draft` |
| Observações | — | sem valores | sem valores |

**Isolamento da origem:** hash de conteúdo (orçamento + linhas + componentes +
snapshots) do `0006` no container **igual** ao da semente
`28460643360834de95b444b62e748f05`. Editar o clone não altera a origem.

## 5. PDF

`.homolog_evidence/clone-114/` — 3 páginas cada, gerados localmente:

- `0006` e `0016`: `Subtotal R$ 8.800,00 Desconto R$ 2.800,00 Total R$ 6.000,00`.
- `0017`: `Subtotal R$ 8.800,00 Total R$ 8.800,00` — e **nenhuma** ocorrência de
  `2.800,00` no documento (antes aparecia nas observações).
- Nenhum orçamento virou `sent`; nenhum documento saiu da máquina.

## 6. Preservação

| Ambiente | Estado |
|----------|--------|
| Oficial `com.example.eventpro` | 6 orçamentos (0004–0009), íntegro, idêntico ao backup |
| `com.example.eventpro.pro109` | 7 orçamentos, íntegro — **intocado** |
| `com.example.eventpro.pro112` | 11 orçamentos, íntegro — **intocado** |
| `com.example.eventpro.homolog113` | 2 orçamentos, íntegro |
| `com.example.eventpro.homolog114` | 13 orçamentos (cópia), íntegro |
| App oficial `OPPERAI.app` | build 10, **não promovido** |
| Backups | 13 arquivos, todos `integrity_check = ok` |

Novo conjunto de restauração do estado liberado:
`backups/final-114-20261020/` (`official-clean-final.sqlite`,
`homolog114-final.sqlite`, `pro112-final.sqlite` + `SHA256SUMS`).

## 7. Pendências reais

1. **Promoção** — não executada (exige autorização do proprietário).
2. **Commit** — working tree, sem commit (regra do projeto).
3. `ORC-2026-0013` × `ORC-2026-0014` seguem intactos no `pro112` (mesmo evento,
   composições diferentes). Decisão de negócio: encerrar por status, nunca excluir.

## 8. Promoção oficial — comando

```bash
scripts/promote_official_macos.sh --build 114 --confirm
```

O script compila em release, recusa bundle id não oficial, faz backup automático
de app e banco, instala de forma atômica e documenta o rollback.
