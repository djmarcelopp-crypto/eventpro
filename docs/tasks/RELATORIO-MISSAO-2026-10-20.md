# RELATÓRIO — missão autônoma de 20/10/2026

**Escopo:** clonagem de orçamentos com valores, homologação, organização dos
ambientes e preparação da atualização oficial.
**Branch:** `recovery/eventpro-congelado-aprovado` · **sem commit, sem push**
(aguardando revisão do proprietário).
**Banco oficial:** intocado (`0.3.8+10`, container `com.example.eventpro`).

---

## 1. Correção da clonagem (causa raiz)

A cópia de um orçamento perdia **identidade comercial**, não apenas valores:

- a leitura (`list_quote_equipment`) não publicava `catalogItemId` — nem do item,
  nem dos componentes — nem os rótulos de tipo/categoria;
- a escrita (`create_quote`) não aceitava `packageComponents`.

Resultado: `ORC-2026-0013` nasceu com 8 nomes corretos, preço zero, nenhum
vínculo de catálogo e nenhum pacote, enquanto suas próprias observações diziam
"Valor total R$ 6.000,00".

**Correção (4 arquivos, sem migração de schema):**

| Arquivo | Mudança |
|---------|---------|
| `erp_module_agent_tools.dart` | leitura publica `catalogItemId`/`description` do item e `catalogItemId`/`typeLabel`/`categoryLabel` dos componentes |
| `play_tool_registry.dart` | `create_quote` aceita `catalogItemId`, `description`, `packageComponents`; `operationId` documentado para cópias |
| `quote_create_write_port.dart` | converte `packageComponents` em `QuotePackageComponentSnapshot`; lista vazia não promove item simples a pacote |
| `agent_core_engine.dart` | regra de prompt: cópia fiel de ids/composição + `operationId` novo |

## 2. Testes e homologação

- **Novo:** `test/features/quotes/assistant/quote_clone_preserves_identity_test.dart`
  (6 testes: leitura com ids, cópia fiel, item simples, origem intacta, escrita
  direta de pacote, lista vazia).
- **Novo cenário real:** `conversational_quote_scenarios_test.dart` → `F`.
  Modelo **DeepSeek real** sobre cópia do banco `pro112` criou `ORC-2026-0016`
  com 8 itens, 8 vínculos de catálogo, 2 pacotes compostos, subtotal
  R$ 8.800,00, desconto R$ 2.800,00, total R$ 6.000,00. **Passou 2×.**
- **Regressão encontrada e corrigida:** um número de orçamento usado como
  exemplo no prompt vazava para a resolução contextual ("nele") e quebrava
  `agent_core_operational_command_test`. O exemplo foi removido; os testes
  voltaram a passar.
- **Interface real:** `integration_test/quote_clone_ui_test.dart` abriu
  `ORC-2026-0013` em `pro112` e confirmou 8 itens, R$ 8.800,00 / R$ 2.800,00 /
  R$ 6.000,00. O banco permaneceu **byte-idêntico** após o teste
  (sha256 `16bedb9f…8de043`).
- `flutter analyze`: **0 erros** (9 warnings e 177 infos pré-existentes).
- `flutter test`: **6668 passing / 26 skipped / 0 failures** (execução final
  registrada em `/tmp/full_test_final_20261020.log`).

## 3. Dado real reparado

`ORC-2026-0013` (pro112), com backup prévio e transação única:

- backup: `backups/clone-fix-20261020/pro112-before-clone-fix.sqlite`
  (`80e29144…46068ea`);
- 8 itens com preço e `catalog_item_id`, 16 componentes de pacote;
- subtotal R$ 8.800,00, desconto R$ 2.800,00, total R$ 6.000,00;
- `integrity_check = ok`, `foreign_key_check` vazio;
- `ORC-2026-0006` com hash de conteúdo igual antes/depois.

## 4. Ambientes

Backups consistentes (`.backup` do SQLite) em `backups/env-20261020/`, todos com
`integrity_check = ok` e **conteúdo idêntico** ao banco vivo:

| Ambiente | Orçamentos | Digest de conteúdo |
|----------|-----------:|--------------------|
| oficial `com.example.eventpro` | 6 | `69b44609…62a11` |
| `com.example.eventpro.pro109` | 7 | `fd15bc91…32b1` |
| `com.example.eventpro.pro112` | 11 | `f9dc2475…4338` |
| `com.example.eventpro.homolog113` | 2 | `d55cc36c…e051a8` |

Manifesto: `backups/env-20261020/SHA256SUMS`.

## 5. Atualização oficial — preparada, não executada

- `scripts/package_homolog_macos.sh` — build de homologação com bundle id
  isolado, guarda de credenciais no binário e restauração verificada de
  `AppInfo.xcconfig`.
- `scripts/promote_official_macos.sh` — promoção com `--confirm`, backup
  automático de app + banco, recusa bundle id não oficial, instalação atômica e
  rollback documentado.
- Runbook: `docs/release/ATUALIZACAO-OFICIAL.md`.
- Artefato: `~/OPPERAI-OFICIAL/HOMOLOGACAO/0.3.8+114/OPPER PRO HOMOLOG 114.app`
  (`com.example.eventpro.homolog114`, versão `0.3.8+114`), recompilado com o
  código final; `kernel_blob.bin` sha256 `2675a996…30c62`; credenciais do DJ PRO
  AI confirmadas no binário; `VERSAO.txt` ao lado.
- Primeira tentativa de empacotamento revelou dois defeitos no próprio script
  (selecionava `.app` obsoleto de `Release` e procurava credencial só no binário
  `App`, não no `kernel_blob.bin` do build debug). Ambos corrigidos antes do
  artefato final.
- `AppInfo.xcconfig` restaurado ao hash original; `git diff` vazio.
- App oficial continua `0.3.8+10` em `~/OPPERAI-OFICIAL/OPPERAI.app`.

## 6. Pendências que exigem decisão humana

1. **Duplicidade de rascunhos:** `0013` (8 itens) e `0014` (16 itens) são do
   mesmo evento e ambos totalizam R$ 6.000,00. Nenhum foi apagado; recomenda-se
   excluir um após revisão.
2. **Promoção:** validar o `HOMOLOG 114` na interface e autorizar
   `scripts/promote_official_macos.sh --build 114 --confirm`.
3. **Commit:** as alterações estão no working tree, sem commit (regra do projeto).
4. **Defesa adicional sugerida:** validar que `catalogItemId` recebido do modelo
   existe no catálogo antes de persistir (hoje o id é copiado da leitura, mas um
   modelo alucinado poderia enviar id inexistente).
