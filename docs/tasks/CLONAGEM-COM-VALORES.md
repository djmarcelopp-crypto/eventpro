# CLONAGEM-COM-VALORES — cópia de orçamento preserva valores e identidade

**Data:** 2026-10-20
**Branch:** `recovery/eventpro-congelado-aprovado`
**Status:** implementado, testado e homologado com modelo real; **sem commit** (aguardando revisão do proprietário).

---

## 1. Sintoma

Reproduzir um orçamento existente pelo DJ PRO AI gerava uma cópia que **parecia**
o original por fora e não era o mesmo objeto comercial por dentro:

| Registro | Itens | Preço | Catálogo | Pacotes | Total |
|----------|-------|-------|----------|---------|-------|
| `ORC-2026-0006` (origem) | 8 | corretos | vinculados | 2 (16 componentes) | R$ 6.000,00 |
| `ORC-2026-0013` (cópia) | 8 nomes corretos | **0** | **nenhum** | **0** | **R$ 0,00** |
| `ORC-2026-0014` (cópia) | 16 | recuperados em 20/10 | recuperados | 1 | R$ 6.000,00 |

As observações do próprio `0013` diziam *"Valor total R$ 6.000,00"* enquanto o
registro gravado valia zero.

## 2. Causa raiz (duas metades)

1. **Leitura incompleta.** `list_quote_equipment` devolvia nome, quantidade e
   preço — mas **não** `catalogItemId` (nem dos itens, nem dos componentes) e
   **não** os rótulos de tipo/categoria. O modelo não tinha como copiar a
   identidade comercial; só o nome.
2. **Escrita incompleta.** `create_quote` não aceitava `packageComponents`.
   Mesmo que a leitura tivesse a composição, ela não sobrevivia à gravação: o
   item virava um item simples de nome livre.

O guard de preço ausente (`_itemsMissingPrice`) já impedia o total zero; o que
faltava era a **identidade** — e é isso que fazia a cópia ser um sósia, não uma
cópia.

## 3. Correção

| Arquivo | Mudança |
|---------|---------|
| `lib/features/assistant/services/agent_core/erp_module_agent_tools.dart` | `_lineItemData` publica `catalogItemId` e `description` do item, e `catalogItemId`/`typeLabel`/`categoryLabel` de cada componente |
| `lib/features/assistant/domain/tool_registry/play_tool_registry.dart` | `create_quote` aceita `catalogItemId`, `description` e `packageComponents`; descrição e `operationId` explicam a clonagem |
| `lib/features/quotes/assistant/quote_create_write_port.dart` | `_packageComponentsFrom` converte a composição recebida em `QuotePackageComponentSnapshot`; lista vazia **não** promove item simples a pacote |
| `lib/features/assistant/domain/agent_core/agent_core_engine.dart` | regra de prompt: copiar é ler e repassar `catalogItemId` + `packageComponents`, com `operationId` novo |

Nada de schema de banco mudou (continua v36). Nenhum caminho de escrita novo:
a cópia continua usando `QuoteDraftCreationService`, o mesmo da tela.

## 4. Testes

| Arquivo | Cobertura |
|---------|-----------|
| `test/features/quotes/assistant/quote_clone_preserves_identity_test.dart` (novo, 6 testes) | leitura publica ids; cópia preserva itens, preços, catálogo e composição; item simples não vira pacote; origem intacta; escrita direta com `packageComponents` |
| `test/homologation/conversational_quote_scenarios_test.dart` (cenário F, novo) | **modelo real (DeepSeek)** sobre cópia do banco `pro112`: criou `ORC-2026-0016` com 8 itens, 8 ids de catálogo, 2 pacotes com composição, subtotal R$ 8.800, desconto R$ 2.800, total R$ 6.000 |

Resultados:

- `flutter analyze`: **0 erros** (9 warnings e 177 infos pré-existentes, nenhum nos arquivos alterados).
- `flutter test`: **6668 passing / 26 skipped / 0 failures**.
- Homologação real: `F — clonagem do ORC-2026-0006 preserva valores e identidade` **passou** (evidência nos logs).

## 5. Reparação do dado real (`pro112`)

`ORC-2026-0013` foi reparado **sem apagar nada**, com backup prévio:

- Backup: `backups/clone-fix-20261020/pro112-before-clone-fix.sqlite`
  (sha256 `80e29144cc3b097c12ee22b1c37ee04daabfa30aeae1b4d6d3078c29146068ea`).
- Script: `scripts/repair_cloned_quote_0013.py` (idempotente, transação única,
  confere hash da origem antes/depois).
- Resultado: 8 itens com preço, 8 vínculos de catálogo, 16 componentes,
  subtotal R$ 8.800,00, desconto R$ 2.800,00, total R$ 6.000,00;
  `integrity_check = ok`, `foreign_key_check` vazio.
- `ORC-2026-0006` intocado (hash de conteúdo igual antes/depois).

## 6. Pendência real (decisão do proprietário)

`ORC-2026-0013` e `ORC-2026-0014` são **dois rascunhos do mesmo evento**
(Casamento Mayara e Marcos, 31/10/2026), com 8 e 16 itens, ambos totalizando
R$ 6.000,00. Nenhum foi apagado. Recomenda-se manter um e excluir o outro após
revisão — operação destrutiva que exige autorização explícita.
