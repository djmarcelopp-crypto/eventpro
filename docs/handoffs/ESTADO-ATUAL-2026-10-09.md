# OPPERAI / EventPRO — ESTADO VERIFICADO (retomada autônoma)

> **Data:** 09/10/2026
> **Modo:** execução autônoma (Product Owner ausente)
> **Natureza:** relatório de estado + evidências. **Nenhum commit, push ou gravação de negócio.**

Este documento registra o que foi **verificado** no ambiente durante a retomada autônoma,
o que foi **produzido** e o que **depende de decisão do Product Owner**. Não substitui
`PROJECT.md` / `TASKS.md` (documentos de status do PO) — complementa-os com o estado real medido.

---

## 1. Preservação — verificado (nenhuma alteração)

| Recurso | Verificação | Resultado |
|---|---|---|
| **App Official** `~/OPPERAI-OFICIAL/OPPERAI.app` | `CFBundleIdentifier` / versão | `com.example.eventpro` · `0.3.8` build **`10`** · `CFBundleName OPPERAI` — **intacto** |
| Assinatura | `codesign -dv` | `adhoc`, `Identifier=com.example.eventpro` |
| `App.framework/App` | sha256 | `fdecd92c6d0cf1e7ea4e1c0eb408605ea8630ce52c41a3439e3f689cd5c245b3` — igual ao artefato do Beta `+10` |
| **Banco real** | sha256 | `0aeecc7e88e1f15e137fa3371d6ee02b1d23242ba24731f162486ffa6d77c807` |
| Banco real | `PRAGMA integrity_check` | `ok` · `user_version=36` · 819200 B · mtime `2026-10-08 22:37:40` (**inalterado**) |
| Banco real × backup pré-promoção | sha256 | **idênticos** — nenhuma escrita desde o checkpoint |
| Checkpoint pré-promoção | `~/OPPERAI-OFICIAL/BACKUPS/PRE-PROMOCAO-0.3.8+10-2026-10-09/` | presente (`eventpro.sqlite`, `.sha256`, `OPPERAI-0.3.8+9-ANTES.app`, `EVIDENCIA-VERIFICACAO-OFICIAL/`, `IDENTIFICACAO.txt`) |
| Betas no Desktop | `~/Desktop/OPPERAI — ARQUIVOS/BETAS/` | `+5`, `+5-FIX`, `+6`, `+7`, `+8`, `+9`, `+10-QUOTE-ITEMS-FIX` — todos presentes |
| **Git** | `HEAD` / staged / upstream | `472af7b` · **0 staged** · **0 commits à frente** · tag `PPX_ONE_PRE_REBRANDING_BASELINE` não enviada a remoto |

**Conclusão:** o aplicativo Official, o banco real, os backups e os Betas permanecem
**byte a byte preservados**. Nenhuma operação de escrita foi executada.

---

## 2. Trabalho produzido nesta retomada

### 2.1 OPPER PRO — ativos visuais candidatos (área isolada)

Conforme diretriz do PO (identidade **candidata**, sem rebranding), foram examinadas as novas
referências e preparados os ativos derivados **fora do aplicativo**:

- **Área isolada criada:** `~/OPPERAI-BRANDING/OPPER_PRO-CANDIDATOS/`
  - `ORIGINAIS/` — cópias fiéis dos 2 masters + `SHA256.txt`
  - `LOGO/` — lockup em 400/800/1200/1600/2172 px
  - `ICONE/full_bleed/` — ícone 16→1024 px fiel ao master
  - `ICONE/macos_masked/` — ícone 16→1024 px + `Contents.json` (squircle macOS, canvas transparente)
  - `ICONE/web/` — favicon/web/PWA (16, 32, 180, 192, 512)
  - `PALETA/` — hex medidos
  - `PREVIEW/` — `prancha_candidatos.png` (logo + ícone fiel e mascarado + favicons numa só imagem)
  - `TOOLS/` — `gerar_candidatos.py` (script reprodutível)
  - `MANIFEST.md` + `CHECKSUMS.txt` (**33 arquivos, 33/33 OK**)
- **Documentação:** `docs/rebranding/OPPER-PRO-CANDIDATOS.md`

**Masters (não modificados):**

| Master | Dimensões | sha256 |
|---|---|---|
| `EVENTPRO_MASTER_VISUAL_REFERENCE/01_OPPER_PRO_LOGO_MASTER.png.png` | 2172×724 | `8ed45afcfe5e5894…` |
| `EVENTPRO_MASTER_VISUAL_REFERENCE/02_OPPER_PRO_ICONE_MASTER.png.png` | 1254×1254 | `ba190714edd8c56f…` |

**Paleta medida:** preto `#000000`/`#020101`, ouro `#E8D7B0`/`#EACB83`, bronze `#815624`/`#895933`, prata `#A1978D`.

**Garantias:** `assets/`, `pubspec.yaml`, `Info.plist`, `AppIcon.appiconset`, ícone instalado,
bundle ID, package Dart e Supabase — **todos intocados**. Nenhum commit/push.

### 2.2 Nenhum rebranding aplicado

A aplicação efetiva (Fase A/B) **não foi iniciada** — depende de aprovação explícita do PO e da
verificação marcária (INPI, classes 9/35/42). Ver `docs/rebranding/OPPERAI-INVESTIGACAO.md`.

---

## 3. Verificação técnica

| Verificação | Resultado |
|---|---|
| `flutter analyze --no-pub` | **0 erros** · 182 issues (todos pré-existentes; o teste novo do BUG #03 não adiciona nenhum) |
| `flutter test` (suíte completa, pós-correções) | **6356 passando · 14 skipped · 0 falhas** — `All tests passed!` · `EXIT=0` |

---

## 4. Suíte de testes (evidência)

Última execução (com BUG-AGENDA-MULTIDIA e BUG #03 aplicados): `flutter test --concurrency=6`.

```
12:56 +6356 ~14: All tests passed!
EXIT=0
```

Contabilidade do delta desde a medição inicial da retomada (`+6343 ~14`):

| Origem | Efeito |
|---|---|
| Controle `getEventsByDateRange` (agenda multi-dia) | +1 passando |
| 4 casos multi-dia do BUG-AGENDA-MULTIDIA (eram `skip`, agora ativos) | +4 passando · −4 skipped |
| Regressão do BUG #03 (5 comprimentos + duplicação + 2 invariantes) | +8 passando |
| **Total** | **+13 → 6356 passando · 18 → 14 skipped · 0 falhas** |

Logs preservados: `/tmp/final_tests.log` (inicial) e `/tmp/final_tests4.log` (final).

Sub-suites verificadas separadamente: `test/features/quotes/pdf` **235 passando**;
`test/features/agenda/**` + agenda tools + port **324 passando**.

---

## 5. Divergência de documentação observada — ✅ RECONCILIADA

`PROJECT.md` e `TASKS.md` declaravam como checkpoint funcional atual o **Beta 0.3.8+3**, porém o
estado real do ambiente era:

- Beta **`0.3.8+10` (QUOTE-ITEMS-FIX)** — gerado, homologado e **já promovido** a
  `~/OPPERAI-OFICIAL/OPPERAI.app`;
- `pubspec.yaml` em `version: 0.3.8+4` (os Betas são construídos com build number sobrescrito);
- alterações de código do `+10` (Agent Core / `list_quote_equipment`) **não commitadas** na
  `working tree` — conforme a regra de não commitar sem aprovação.

**Resolvido em 09/10/2026 (sessão de continuidade):** `PROJECT.md` e `TASKS.md` receberam uma
seção **"CHECKPOINT ATUAL — Beta 0.3.8+10"**, os campos de checkpoint/estado local foram
atualizados e as seções anteriores foram **marcadas como histórico** (conteúdo preservado, nada
apagado).

---

## 5.1 BUG-AGENDA-MULTIDIA — ✅ CORRIGIDO (aprovado e aplicado)

`docs/tasks/BUG-AGENDA-MULTIDIA.md`. Resumo:

- **Sintoma:** perguntas de disponibilidade/conflito sobre semana/mês recebiam resposta calculada
  apenas com o **primeiro dia civil** do intervalo.
- **Causa-raiz (2 defeitos que se somam):**
  1. `PlayAgendaToolRequest.resolveInterval()` **ignorava `windowTo`** — um intervalo
     `windowFrom..windowTo` colapsava em um único dia.
  2. `LocalAgendaTools._analyze` consultava `queryWindow(from: day, to: day)` (só o 1º dia) e
     entregava ao analisador o **período inteiro** — os demais dias não existiam para ele.
- **Evidência:** teste `local_agenda_tools_multi_day_test.dart` executado sem `skip` →
  **4 falhas reais** (ex.: `Expected: not 'free'  Actual: 'free'`); o controle
  (`getEventsByDateRange`) passava, isolando o defeito.
- **Correção:** aprovada pelo proprietário e **aplicada** em 2 arquivos; o `skip` foi removido e
  o teste de regressão agora roda na suíte normal (**6/6 passando**).

---

## 5.2 BUG #03 — ✅ CORRIGIDO (PDF travava com garantias longas)

`docs/tasks/BUG-03-GARANTIAS-PDF.md`. Resumo:

- **Sintoma:** orçamento com muitas linhas de garantias falhava a geração do PDF por completo.
- **Causa-raiz:** a seção "Garantias" é um único card dentro de `pw.Inseparable`
  (`canSpan = false`, indivisível). Quando ficava **mais alta que uma página**, o `MultiPage`
  não podia movê-la nem dividi-la → `PdfException: Widget won't fit into the page ...`.
- **Limite medido:** 20 linhas OK; **30 linhas quebra** (altura `890` > página `778`); 60 → `1740`.
- **Correção:** itens renderizados em **blocos pagináveis** de até 16 itens. Cada bloco continua
  inteiro (invariante do BUG #02 preservada) e os blocos seguintes vão para as próximas páginas.
  Até 16 itens a árvore de widgets é **idêntica** à anterior — prova: os PDFs de 6 e 12 linhas
  saem com os **mesmos bytes** de antes.
- **Regressão:** `quote_pdf_guarantees_overflow_test.dart` (20/30/40/45/60 linhas × 4 estilos +
  duplicação + invariante do BUG #02). Suíte `test/features/quotes/pdf`: **235 passando**.
- **Limitação residual documentada:** uma única linha de garantia absurdamente longa (milhares de
  caracteres sem quebra) ainda poderia exceder uma página — fora do cenário reportado.

---

## 6. Próximos passos recomendados (dependem de aprovação do PO)

Não há **fase nova aprovada** no roadmap para implementação imediata. Candidatos, em ordem:

1. **Estado do repositório** — a retomada commitou o fix `+10`, o **BUG-AGENDA-MULTIDIA** e o
   **BUG #03** (`940b19b`, `6148e10`, `cc60062`, *este commit*, **sem push**). Os checkpoints
   anteriores (**CP-5, CP-6, CP-P e BUG #01/#02**) **já estão commitados** e são **ancestrais de
   `472af7b`** — confirmado com `git merge-base --is-ancestor`: CP-5 `814096b` · CP-6 `79a6927`,
   `d795f42`, `5829ce7` · CP-P `ab67a27` · BUG #01 `b54896b`, `e7383c8` · BUG #02 `bffb70a`.
2. **BUG #03 — limitação residual** (uma linha de garantia de milhares de caracteres) — exige
   truncar/limitar texto, que é decisão de produto.
3. **PLAY Visual AI Premium** — `docs/visual-ai-premium/PLAY-VISUAL-AI-PREMIUM.md`
   ("pronto para implementação"; gate 1 = **aprovação do PO**, ainda não dada).
4. **Rebranding OPPER PRO Fase A/B** — depende de verificação marcária + aprovação.
5. **CP-7 / CP-8** — não iniciados.

---

## 6.1 Correções de baixo risco aplicadas nesta sessão

- `docs/assistant/assistant.md` — índice tinha `## FEATURE-024` apontando para o documento da
  FEATURE-025. Corrigido em duas seções próprias. Documentação apenas.
- `PROJECT.md` / `TASKS.md` — reconciliação do checkpoint (seção 5).
- **BUG-AGENDA-MULTIDIA** (aprovado) — 2 arquivos de produção + teste de regressão ativo.
- **BUG #03** — 1 arquivo de produção + teste de regressão novo.

---

## 7. Reprodução das verificações

```bash
# App Official
plutil -p ~/OPPERAI-OFICIAL/OPPERAI.app/Contents/Info.plist | grep CFBundle
codesign -dv ~/OPPERAI-OFICIAL/OPPERAI.app

# Banco real (somente leitura)
DB="$HOME/Library/Containers/com.example.eventpro/Data/Library/Application Support/com.example.eventpro/eventpro/db/eventpro.sqlite"
shasum -a 256 "$DB"
sqlite3 "file:$DB?mode=ro&immutable=1" "PRAGMA integrity_check;"

# Git (leitura; commits desta retomada já criados, sem push)
git rev-parse HEAD && git status --porcelain | wc -l

# Ativos candidatos OPPER PRO
ls -R ~/OPPERAI-BRANDING/OPPER_PRO-CANDIDATOS
shasum -a 256 -c ~/OPPERAI-BRANDING/OPPER_PRO-CANDIDATOS/CHECKSUMS.txt
```

---

## 8. LOTE BETA +11 — build isolado + homologação dirigida (nesta sessão)

> **Origem:** branch `recovery/eventpro-congelado-aprovado`, HEAD `32cf3a8`.
> **Natureza:** empacotamento + homologação + documentação. **Nenhum commit, push, merge,
> reset ou rebase.** Nada do Official, do banco real ou dos Betas anteriores foi tocado.

### 8.1 Artefato

| Item | Valor |
|---|---|
| Pasta | `~/Desktop/OPPERAI — ARQUIVOS/BETAS/OPPERAI-Beta-0.3.8+11-MULTI-DAY-AGENDA-PDF-FIX/` |
| App | `OPPERAI.app` (universal x86_64 + arm64, adhoc) |
| Bundle ID | `com.example.eventpro.beta11` — **isolado de propósito** |
| Versão | `CFBundleShortVersionString 0.3.8` / `CFBundleVersion 11` |
| Backend IA | COM `env.beta.json` (DeepSeek real via `djproai-model`) |
| Zip | `OPPERAI-Beta-0.3.8+11-multi-day-agenda-pdf-fix-macos.zip` |
| Evidência | `EVIDENCIA-HOMOLOGACAO/` (`parte_a_payload.json`, `parte_b_resposta_agenda_itens.txt`, `RESUMO-TESTES.txt`) |

Isolamento confirmado no smoke launch: o app abriu em
`~/Library/Containers/com.example.eventpro.beta11/` e **não** tocou o container oficial.
Assinado com `--entitlements`, preservando o App Sandbox (regra aprendida no +5).

### 8.2 Homologação dirigida — resultados reais

| Frente | Teste | Resultado |
|---|---|---|
| Agenda multi-dia | `test/features/assistant/domain/play_agenda_tools/local_agenda_tools_multi_day_test.dart` | **5/5 PASSED** |
| PDF 20/30/40 linhas de garantias | `test/features/quotes/pdf/quote_pdf_guarantees_overflow_test.dart` (canônico: 20/30/40/45/60) | **8/8 PASSED** |
| PDF 20/30/40 linhas de garantias | `test/homologation/quote_pdf_guarantees_20_30_40_test.dart` (dirigido) | **13/13 PASSED** |
| Itens do orçamento (determinístico) | `test/features/assistant/agent_core/list_quote_items_package_hierarchy_test.dart` | **3/3 PASSED** |
| Itens do orçamento (modelo real) | `test/homologation/dj_pro_ai_quote_items_homolog_test.dart` | **3/3 PASSED** |
| WhatsApp resolver | `test/features/whatsapp/services/whatsapp_client_resolver_test.dart` | **9/9 PASSED** |
| WhatsApp bridge (rede, leitura) | `GET /inbox` | **200** (válido) / **401** (inválido) |
| Regressão | `flutter analyze` / `flutter test` | **0 erros** / **6369 PASSED, 14 skipped, 0 falhas** |

- **PDF:** os 12 casos (20, 30, 40 linhas × 4 estilos `white`/`darkPremium`/`letterhead`/`executive`)
  geram sem exceção, sem perder nenhuma das N linhas, com a seção "Garantias" presente e paginação
  limitada. É a prova de que a paginação em blocos de 16 resolveu o estouro de página.
- **Itens do orçamento:** o DJ PRO AI respondeu, com modelo real, os **8 itens** do `ORC-2026-0006`
  e a hierarquia dos pacotes (`KIT ILUMINAÇÃO CÊNICA`, `RIDER BANDA SIMPLIFICADO`). Antes devolvia 0.
- **WhatsApp:** nenhuma operação na Meta, nenhum registro/desregistro de número. O bridge só expõe
  `/inbox`, `/reply` e `/processed`.

### 8.3 Preservação — verificado

- Banco oficial: sha256 **inalterado** antes e depois (`0aeecc7e88e1f15e137fa3371d6ee02b1d23242ba24731f162486ffa6d77c807`);
  a homologação de modelo real usou uma **cópia** em `/tmp/op11_homolog/`.
- Official `~/OPPERAI-OFICIAL/OPPERAI.app`: não tocado.
- Betas anteriores: preservados.
- Rebranding OPPER PRO: apenas checklist documental (Fase A) — ver
  `docs/rebranding/FASE-A-CHECKLIST.md`. **Nada aplicado.**

### 8.4 Pendências

1. Verificação marcária formal no INPI (classes 9/35/42) — **bloqueia** a Fase A/B do rebranding.
2. BUG #03 residual: uma única linha de garantia gigantesca (>1 página) exigiria truncar —
   decisão de produto.
3. PLAY Visual AI Premium — aguarda aprovação do PO.
4. Promoção/merge do `32cf3a8` para oficial — decisão do PO.

---

## 9. IDENTIDADE DE ORÇAMENTOS — HOMOLOG 102/103 (nesta sessão)

> **Origem:** branch `recovery/eventpro-congelado-aprovado`, HEAD `32cf3a8`.
> **Natureza:** build isolado + homologação ao vivo + correção aprovada + documentação.
> **Nenhum commit, push, merge, reset ou rebase.** Official, banco oficial e Beta 100
> **byte a byte inalterados** (hashes comparados antes/depois).

### 9.1 Diagnóstico inicial — o app entregue estava desatualizado

O `OPPER PRO (BETA 100).app` (`0.3.8+101`) foi compilado em 14/10 às 09:54, **antes** do
`quote_proposal_identity.dart` ser escrito às 13:13. O binário entregue **não continha** a
correção de identidade. Prova por inspeção do AOT snapshot:

| Marcador | BETA 100 (entregue) | HOMOLOG 102 |
|---|---|---|
| `asst-op-` | **0** | 2 |
| `operationId` | **0** | 2 |
| `proposta combinada` | **0** | 2 |

### 9.2 Artefatos gerados (nenhum substitui o que existia)

| Item | HOMOLOG 102 | HOMOLOG 103 |
|---|---|---|
| Caminho | `~/OPPERAI-OFICIAL/ATUALIZACOES/0.3.8+102/OPPER PRO HOMOLOG 102.app` | `~/OPPERAI-OFICIAL/ATUALIZACOES/0.3.8+103/OPPER PRO HOMOLOG 103.app` |
| Bundle ID | `com.example.eventpro.homolog102` | `com.example.eventpro.homolog103` |
| Versão | `0.3.8` / build `102` | `0.3.8` / build `103` |
| AOT sha256 | `0ec855ae064087f353d12e6e701e53f10f5e2e0c3edcc1b64c39e185bd45f317` | `0c7add0bc7f6019891ea8765fc73b3328ff8b4ba375593b8d6c3ae6535c27dae` |
| Banco isolado | container `...homolog102` (cópia verificada do Beta 100) | container `...homolog103` (cópia verificada do Beta 100) |

Assinatura ad-hoc com `--entitlements` preservados (idênticos ao Beta 100). Fonte do
procedimento: `docs/` não tinha script de empacotamento — o fluxo foi reconstruído a partir
da inspeção do bundle do Beta 100.

### 9.3 Homologação ao vivo no HOMOLOG 102 — identidade e write guard

| Cenário | Resultado |
|---|---|
| Proposta inicial + confirmação explícita | ✅ `prepare` → "Confirma?" → banco **8** → confirma → **9** (`ORC-2026-0013`) |
| Write Guard | ✅ nada gravado antes da confirmação, medido no banco a cada passo |
| Cliente provisório (sem CPF/CNPJ) | ✅ `document_digits` vazio, `legal_name` vazio |
| Identidade 64 bits ativa | ✅ id `asst-quote-12eca8dd9e96a311` (**16 hex**) vs. legado `asst-quote-333e116c` (**8 hex**) |
| Repetição idêntica sem duplicação | ✅ 10 → **10** |
| Salvar / reabrir / recalcular | ✅ `ORC-2026-0014` reabriu com item, unitário, subtotal/desconto/total corretos |
| PDF | ✅ `~/Documents/Festa de Aniversário - ORC-2026-0014.pdf` (38.978 B) — emissor, cliente, item, **INVESTIMENTO TOTAL R$ 900,00** conferidos por OCR |
| Leitura de confirmação | ✅ "Orçamento criado e **verificado**" |

### 9.4 Achado: número fantasma na narrativa

No 102 o assistente afirmou **"ORC-2026-0015"** enquanto **esse orçamento não existia**
(0 ocorrências). O write port estava correto — o `_verify` devolve `quoteNumber` real —, mas a
resposta final era **prosa livre do modelo, sem confronto com o resultado verificado**.
Nenhuma reconciliação existia entre o fato verificado e o texto exibido.

### 9.5 Correção 4E aprovada e implementada

**Novo** `lib/features/assistant/domain/agent_core/verified_write_reconciliation.dart` — ancora o
número verificado. **A**: injeta `RESULTADO VERIFICADO: o registro gravado é <número>` no turno
de continuação. **B**: reconciliação determinística do texto final — citação divergente do
**mesmo tipo** (`ORC-`) é corrigida e vira diagnóstico auditável `replyNumberDivergence:<citado>-><real>`.

Arquivos tocados (todos **sem commit**):
- **novo** `lib/features/assistant/domain/agent_core/verified_write_reconciliation.dart`
- `lib/features/assistant/domain/agent_core/agent_core_engine.dart` (`_commit`)
- `lib/features/assistant/domain/agent_core/agent_core.dart` (export)
- **novo** `test/features/assistant/agent_core/verified_write_reconciliation_test.dart` (14 testes)

Não-reescrita garantida para: número de outro tipo (contrato/fatura), texto sem citação,
texto vazio e turnos **sem** escrita verificada (turno de leitura pode citar vários registros).

### 9.6 Homologação ao vivo no HOMOLOG 103

| Verificação | Resultado |
|---|---|
| Bundle ID / banco | `com.example.eventpro.homolog103` / isolado só (`lsof`), 8 orçamentos, 14 agenda |
| Criação 1 (R$ 4.500) | texto `ORC-2026-0013` = banco `ORC-2026-0013` ✅ |
| Criação 2 (R$ 7.000) | texto `ORC-2026-0014` = banco `ORC-2026-0014` ✅ |
| Criação 3 (R$ 2.800) | texto `ORC-2026-0015` = banco `ORC-2026-0015` ✅ |
| Turno de escrita de **agenda** citando nº de orçamento | texto `ORC-2026-0015` = banco ✅ |
| UI | `ORÇAMENTOS • 11` com 0015/0014/0013; detalhe do 0015 correto |
| Duplicação | nenhuma (`group by number having count(*)>1` vazio) |
| Contratos/faturas | 5 contratos, 6 faturas, 75 cláusulas, 8 clientes — **idênticos ao Beta 100** |
| Marcadores 4E no AOT | `RESULTADO VERIFICADO` / `replyNumberDivergence` / `É proibido citar` = **2 cada** (0 no 102) |

### 9.7 ⚠️ Cenário NÃO reproduzido + lacuna conhecida

- A **divergência não se reproduziu** em 4 tentativas ao vivo (duas com os números já no
  contexto). Logo, a reconciliação **nunca disparou ao vivo** e nenhum diagnóstico
  `replyNumberDivergence` foi gerado. Ela está coberta por **14 testes determinísticos** e
  comprovadamente **presente no binário**.
- **Lacuna estrutural:** a divergência histórica ocorreu num turno cuja escrita verificada era de
  **agenda**. Nesse caminho `record.quoteNumber` **não existe** → `verifiedNumber()` retorna `null`
  → **nem A nem B agem**. A correção 4E cobre turnos de escrita de **orçamento**, não o cenário
  histórico exato. **Requer decisão de produto** antes de considerar a identidade 100% fechada.
- Fricção de UX (não bloqueio): em 2 de 3 criações o assistente **reemitiu o `prepare`** e exigiu
  uma segunda confirmação.

### 9.8 Preservação — verificado (baseline → final)

| Artefato | Hash | Estado |
|---|---|---|
| App oficial (executável) | `62f3ac96c54b119f5ff6f242cab0dc284efca255ab80dfe799045d15ff384014` | inalterado |
| App oficial (AOT) | `fdecd92c6d0cf1e7ea4e1c0eb408605ea8630ce52c41a3439e3f689cd5c245b3` | inalterado |
| **Banco oficial** | `6ee4ca7f17ae67545a35611cdf96b2d8351582a576db9247c3c0825512793c9e` | inalterado |
| Beta 100 app (AOT) | `84b9267faab8f52032d508c8fd4bfcf4dd5ebbaafae546d0d13787e93b6ae716` | inalterado |
| **Beta 100 banco** | `a25a4b19727d89dcd2779cc98fdc2b8096a753db17e6462e45bfe301cc965790` | inalterado — **8 orçamentos** |
| HOMOLOG 102 AOT | `0ec855ae064087f353d12e6e701e53f10f5e2e0c3edcc1b64c39e185bd45f317` | inalterado |
| HOMOLOG 103 isolado (app aberto) | `77d7fc3113dfa709dce17e0010cedf27f00c5a606d923184f730a6550fb5bf1b` | único alterado (8 → 11) |
| HOMOLOG 103 isolado (após encerrar) | `ed69eeea5666eb474679284b989f8b190f1c564c1a2eda415730c76ff6ebb23d` | **definitivo** (checkpoint do SQLite ao fechar) |

Verificação: **296 testes** de regressão (agent core + orçamentos + identidade) passaram;
`flutter analyze` com **0 erros**; **0 commits**, 0 push, 0 merge.

Evidências: `build/homolog102/{hashes-antes,hashes-depois,testes-identidade,build.log,build-103.log,
validacao103-baseline,validacao103-depois}.txt`, `build/homolog102/evidence/` (capturas + PDF) e
`build/homolog102/evidencia-103-banco-isolado.sqlite`.

### 9.9 Pendências abertas

1. **Lacuna do turno de agenda** (seção 9.7) — ancorar também escritas que não são de orçamento.
   Exige plano + aprovação.
2. **Identidade canônica × `notes`**: `ORC-2026-0014` e `ORC-2026-0009` são idênticos **exceto
   `notes`** — por isso não são tratados como a mesma proposta. Decisão de produto sobre incluir
   ou não `notes` na identidade canônica. **Não alterado.**
3. **Data do evento não gravada pelo assistente**: em nenhuma das criações o `event_date` foi
   persistido; o modelo entra em preenchimento de slots (horário de início/fim) e não conclui o
   orçamento com data. Coberto por teste determinístico, não pela UI. **Não alterado.**
4. Re-teste da reconciliação ao vivo, se o PO quiser a prova end-to-end.
5. Alibaba continua **placeholder** (`COLE_SUA_CHAVE…`) — integração opcional, não bloqueia.
6. Promoção/merge dos checkpoints para oficial — decisão do PO.

---

## 10. OPERAÇÃO DESTRAVAR — HOMOLOG 104/105 (nesta sessão)

> **Natureza:** correção dos defeitos comprovados + build isolado + homologação ao vivo.
> **Nenhum commit, push, merge, reset ou rebase.** Official, banco oficial, Beta 100,
> HOMOLOG 102 e HOMOLOG 103 **byte a byte inalterados** (hashes comparados antes/depois).

### 10.1 Defeitos comprovados e corrigidos

| # | Defeito | Evidência | Correção |
|---|---|---|---|
| **D1** | Turno de escrita de **agenda** não tinha ancoragem: `record.quoteNumber` não existe → nem A nem B da FASE 4E agiam (lacuna 9.7) | Inspeção + teste que falhava | Identidade **tipada** por entidade: `VerifiedWriteIdentity.publicNumber` (orçamento/contrato/fatura) e `eventRecord` (agenda). A instrução do evento **proíbe** atribuir número de orçamento; número sem respaldo no turno vira diagnóstico `replyUnbackedRecordNumber` **sem reescrever** o texto |
| **D2** | `QuoteCreateWritePort._parseDate` só aceitava ISO: `20/12/2026` era **descartado em silêncio** (orçamento nascia sem data) | Teste determinístico | Passa a usar também `BrazilianDateFormat.tryParse` (o parser canônico dos campos de data). Data irreconhecível continua **nula**, sem chute |
| **D3** | O agente devia preencher `create_event.start` / `create_quote.eventDate` em ISO **sem receber a data de hoje** → data inventada | **Ao vivo:** criou evento em `11/06/2025` com o relógio em `14/10/2026` | `AgentCoreEngine._todayLine()` injeta `DATA ATUAL: hoje é <dia-da-semana>, <ISO>` e proíbe data fora dela |
| **D4** | Pedido explícito de **orçamento** roteado para `create_event` logo após um turno de escrita de agenda (pediu horário de início/fim) | **Ao vivo:** pedido com "1 item ... 1000 reais" virou compromisso de agenda | Regra de prompt `ESCOLHA DA ESCRITA`: a ferramenta é escolhida pelo artefato do pedido atual; é proibido herdar a operação do turno anterior |

### 10.2 Artefatos gerados (nenhum substitui o que existia)

| Item | HOMOLOG 104 (intermediário) | **HOMOLOG 105 (final)** |
|---|---|---|
| Caminho | `~/OPPERAI-OFICIAL/ATUALIZACOES/0.3.8+104/OPPER PRO HOMOLOG 104.app` | `~/OPPERAI-OFICIAL/ATUALIZACOES/0.3.8+105/OPPER PRO HOMOLOG 105.app` |
| Bundle ID | `com.example.eventpro.homolog104` | `com.example.eventpro.homolog105` |
| Versão | `0.3.8` / build `104` | `0.3.8` / build `105` |
| AOT sha256 | `5ad26dc4570077cac2410eab38d1abd4b2228cb7e221c59c9c63a7f9894e0687` (D1+D2+D3) | `34399c14ea8b612dfadaa8eade2b68bd7a0b7057947d8f2f158dfbd4c6c3279a` (D1+D2+D3+D4) |
| Banco isolado | container `...homolog104` (cópia verificada do Beta 100) | container `...homolog105` (cópia verificada do Beta 100) |
| Modelo real | sim (`--dart-define-from-file=env.beta.json`) | sim (idêntico) |

Assinatura ad-hoc com `--entitlements` preservados.

### 10.3 Homologação ao vivo (interface) — HOMOLOG 105, banco isolado

Leitura da tela por OCR nativo (Vision) e interação por eventos nativos (CGEvent);
cada resultado conferido no **banco isolado**, não no texto da tela.

| Cenário | Resultado |
|---|---|
| Agenda com "amanhã" + confirmação | ✅ proposta `15/10/2026, 10:00–11:00`; banco gravou `2026-10-15 10:00` (14 → 15) |
| Data relativa correta | ✅ antes do D3 o mesmo pedido gravava `2025-06-11` |
| Ancoragem da agenda | ✅ "Compromisso gravado e verificado na agenda: Título: …" e "É um evento de agenda — não possui número de orçamento, contrato ou fatura" |
| Orçamento com data `DD/MM/AAAA` | ✅ `ORC-2026-0013`, `event_date = 2026-12-20` persistido (8 → 9) |
| Resposta ancorada no read-back | ✅ texto `ORC-2026-0013` = banco `ORC-2026-0013` |
| Roteamento após escrita de agenda (D4) | ✅ o mesmo pedido que antes virava compromisso agora prepara **orçamento** |
| Idempotência | ✅ repetir o mesmo pedido retornou o MESMO `ORC-2026-0013`; nenhuma duplicata (`group by number having count(*)>1` vazio) |
| Turno de leitura | ✅ listou 9 orçamentos com números reais, iguais ao banco; "Total de 9 orçamentos" |
| Contaminação entre módulos | ✅ agenda ficou em 15 enquanto o orçamento ia de 8 → 9 |

Fricção de UX observada (não bloqueio): em 2 de 3 confirmações o assistente **reemitiu o
`prepare`** e exigiu uma segunda confirmação. Nenhuma gravação indevida ocorreu.

### 10.4 Testes automatizados (determinísticos)

- `test/features/assistant/agent_core/verified_write_reconciliation_test.dart` — **25 testes**
  (identidade tipada, agenda sem número, não-reescrita, `replyUnbackedRecordNumber`, data atual,
  contrato do prompt de escolha da escrita).
- `test/features/quotes/assistant/quote_create_write_port_integration_test.dart` — **33 testes**
  (inclui a nova seção "data do evento": ISO, `DD/MM/AAAA`, mesma proposta pelas duas grafias,
  data irreconhecível → nula).
- **Regressão completa: `flutter test` → 6488 passando, 20 pulados, 0 falhas.
  `flutter analyze` → 0 erros** (183 avisos/infos pré-existentes, inalterados).

### 10.5 Preservação — verificado (baseline → final)

| Artefato | Hash (antes = depois) | Estado |
|---|---|---|
| App oficial (executável) | `62f3ac96…38014` | inalterado |
| App oficial (AOT) | `fdecd92c…245b3` | inalterado |
| **Banco oficial** | `6ee4ca7f…2793c9e` | inalterado |
| Beta 100 app (AOT) | `84b9267f…ae716` | inalterado |
| **Beta 100 banco** | `a25a4b19…965790` | inalterado |
| HOMOLOG 102 app (AOT) | `0ec855ae…5f317` | inalterado |
| HOMOLOG 102 banco | `16fa3a54…0386bf` | inalterado |
| HOMOLOG 103 app (AOT) | `0c7add0b…5c27dae` | inalterado |
| HOMOLOG 103 banco | `ed69eeea…6ebb23d` | inalterado |

Banco isolado do 105: `a25a4b19…965790` **na origem** (cópia idêntica do Beta 100) e
`da16aef0…947b2e8` após os testes (9 orçamentos, 15 compromissos) — só o container isolado.

Evidências: `build/homolog104/{build-104.log,build-105.log,hashes-antes.txt}` e
`build/homolog105-hashes-depois.txt`; capturas e ferramentas em
`build/homolog104/evidence/`.

### 10.6 Pendências (separando bloqueador de melhoria)

**Bloqueadores:** nenhum nos fluxos essenciais testados.

**Melhorias futuras (não bloqueiam):**
1. **Dupla confirmação** do `prepare` em parte das escritas — atrito de UX.
2. **Identidade canônica × `notes`** (item 9.9-2) — decisão de produto.
3. `notes`/`venueName` na identidade da proposta, se o PO quiser.
4. Alibaba continua **placeholder** — integração opcional.
5. Promoção/merge dos checkpoints para oficial — decisão do PO.

---

## 11. GERAÇÃO DE IMAGENS — investigação + correção do pipeline

> Autorizado pelo PO nesta sessão. **Nenhuma chamada de geração de imagem foi
> executada** (a verificação é determinística; o toque em "Gerar Imagem Premium"
> ficou fora por ser, na sua origem, uma chamada ao provedor pago).

### 11.1 O que já existia (e o que não existia)

**Existe e é sólido:** o pipeline completo em `lib/features/visual_preview/` —
`VisualSceneBuilder` → `VisualBriefBuilder` → `VisualRenderProvider.render` →
`VisualRenderResult` — com o adapter real Alibaba Cloud Model Studio
(`wan2.7-image-pro`), mock conceitual, estados de UI (`idle → preparing →
generating → ready/failed` com `retryable`) e exportação de imagem.

**Não existe:** qualquer forma de o **DJ PRO AI (chat) gerar imagem**. Não há
ferramenta de imagem no `PlayToolRegistry`, e o documento de referência
(`docs/visual-ai-premium/PLAY-VISUAL-AI-PREMIUM.md`) declara explicitamente que
**não altera** DJ PRO AI/PLAY. Ou seja, a integração no chat é uma
**funcionalidade nova, sem especificação** — não um ajuste.

### 11.2 Defeito D5 (comprovado e corrigido) — o pipeline estava inutilizável no build

O `env.beta.json` que gera todos os builds traz os sentinelas de preenchimento:

```json
"ALIBABA_CLOUD_API_KEY": "COLE_SUA_CHAVE_AQUI",
"ALIBABA_CLOUD_WORKSPACE_ID": "COLE_SEU_WORKSPACE_ID_AQUI"
```

`AlibabaCloudCredential.isUsable` era `apiKey.trim().isNotEmpty` e
`AlibabaCloudVisualConfig.isConfigured` era `workspaceId.trim().isNotEmpty` —
os dois sentinelas **não são vazios**, logo eram aceitos como credencial real:

* `visualRenderProvider` escolhia o adapter **REAL** em vez do mock;
* o fallback documentado ("mantém o MockVisualRenderProvider para que a
  experiência continue funcional sem credenciais reais") **nunca acontecia**;
* "Gerar Imagem Premium" tentava uma requisição para
  `COLE_SEU_WORKSPACE_ID_AQUI.ap-southeast-1.maas.aliyuncs.com` (host que não
  existe) e o usuário via *"provedor indisponível"* em vez de um preview.

**Confirmação de que o problema era conhecido e não tratado:** o próprio
`test/features/visual_preview/alibaba_cloud_real_smoke_test.dart` já se
protegia com `apiKey.trim() != 'COLE_SUA_CHAVE_AQUI'` — a guarda existia **no
teste**, não no código de produção.

**Correção:** novo `AlibabaCloudPlaceholderGuard` (falha fechada) aplicado em
três pontos — `AlibabaCloudCredential.isUsable`,
`AlibabaCloudVisualConfig.isConfigured` e nos resolvers de build
(`LocalAlibabaCloudSecretProvider.resolve`,
`EnvAlibabaCloudVisualConfigResolver.resolve`). Nenhum caminho aceita sentinela:
com eles, a seleção cai no mock conceitual e o adapter real recusa **antes de
qualquer requisição** (testado com um `http.Client` que explode se for usado).

**Testes:** `test/features/visual_preview/alibaba_cloud_placeholder_guard_test.dart`
— 8 casos novos, escritos **antes** da correção (vermelhos: `isUsable=true`,
`isConfigured=true`, seleção escolhendo o provedor REAL). Cobertura por teste
existente preservada (19 testes verdes nos três arquivos de seleção/config).

### 11.3 Artefato

**HOMOLOG 106** — `~/OPPERAI-OFICIAL/ATUALIZACOES/0.3.8+106/OPPER PRO HOMOLOG 106.app`,
bundle `com.example.eventpro.homolog106`, AOT
`847c25673360014c6b163aa2f5a90b6bcf665656c52be43681e3d1727ccd568d`,
banco isolado idêntico ao Beta 100 (`a25a4b19…965790`) — sem nenhuma escrita.

### 11.4 O que falta para "geração de imagens no DJ PRO AI"

Depende de uma decisão do PO, porque há dois desenhos válidos com custos
diferentes:

| Desenho | Comportamento | Custo/risco |
|---|---|---|
| **A — geração no chat** | ferramenta de escrita no Agent Core: o usuário pede "gera a imagem do ORC-2026-0013" e o chat devolve a imagem | Chamada **paga** por imagem, 30–90 s de latência dentro de um turno de conversa; precisa de `Write Guard`/confirmação |
| **B — encaminhar para a Visualização** | o agente resolve o orçamento e leva o usuário à tela de Visualização Premium com o prompt pronto | Sem custo novo, sem alterar o contrato do chat |

Além disso, **qualquer** uso real exige a credencial de verdade
(`ALIBABA_CLOUD_API_KEY` + `ALIBABA_CLOUD_WORKSPACE_ID`), que segue ausente —
com a correção D5 o app agora falha **fechado** (mock) em vez de tentar a rede.

---

## 12. INTEGRAÇÃO REAL DE IMAGEM — arquivo de ambiente separado (preparada e validada)

> **Decisão do PO:** geração **no chat** (opção A) e credencial em **arquivo
> próprio**, separado do `env.beta.json`.
> **Nenhuma chamada paga foi executada e nenhuma credencial real existe ainda.**
> Nada foi inventado: os únicos valores usados em teste são fictícios
> (`sk-wiring-probe` / `ws-wiring-probe`) e provam **enlace**, não geração.

### 12.1 Arquivo de ambiente dedicado (fora do controle de versão)

| Arquivo | Estado | Papel |
|---|---|---|
| `env.alibaba.json` | **não versionado**, local, valores vazios | única fonte da credencial real |
| `env.alibaba.json.example` | versionado, sem segredo | modelo com os 4 campos |

O `.gitignore` **não cobria** o nome novo (`env.alibaba.json` era rejeitado por
`.env.*` e `*.env`, que só pegam prefixo com ponto) — confirmado com
`git check-ignore` antes de corrigir. Agora há três regras:

```
env.alibaba.json      # a chave real vive só aqui
env.*.json            # rede de segurança: novo env local já nasce ignorado
!env.*.json.example   # os modelos continuam versionados
```

As chaves Alibaba foram **removidas** de `env.beta.json` e
`env.beta.json.example` (eram sentinelas) para não existirem dois lugares para a
mesma chave. Coberto por teste: `env.beta.json` não pode voltar a contê-las.

Os scripts `scripts/build_beta_macos.sh` e `scripts/run_beta_macos.sh` passam os
dois arquivos quando existem (verificado com um `flutter` dublê):

```
flutter build macos --debug \
  --dart-define-from-file=env.beta.json \
  --dart-define-from-file=env.alibaba.json
```

### 12.2 Autorização explícita de custo (nova)

Ter a chave configurada **não** é autorização de gasto: um toque acidental na
interface dispararia cobrança. Foi criada `AlibabaCloudCostAuthorization`, que
lê `ALIBABA_CLOUD_PAID_GENERATION` (padrão **`false`**). A seleção do provedor
agora exige **três** condições: workspace válido **e** chave utilizável **e**
custo autorizado. Sem a flag, usa o preview conceitual — mesmo com a chave real
presente. Só o valor exato `true` autoriza; `1`, `yes`, `sim`, `enabled` e
sentinela continuam negados.

O smoke test real (`alibaba_cloud_real_smoke_test.dart`) passou a exigir a mesma
autorização: um teste que gasta dinheiro não roda por descuido.

### 12.3 Higiene de segredo

- Removidos os dois `debugPrint` marcados como "diagnóstico temporário (FASE 2)"
  do adapter: um deles imprimia o **endpoint com o workspace id** e o **corpo de
  erro do provedor**. Em release o `debugPrint` também emite.
- O diagnóstico da seleção agora imprime **apenas booleanos**
  (`api_key=SIM/NAO`, `workspace=SIM/NAO`, `custo_autorizado=SIM/NAO`) — nunca a
  chave nem o identificador do workspace. Confirmado:
  `rg "print.*apiKey" lib/` → nenhum resultado.
- `_safeErrorPreview` / `_safeUrlHost` ficaram sem uso e foram removidos.

### 12.4 Testes seguros (sem rede, sem geração)

| Arquivo | Cobre |
|---|---|
| `alibaba_cloud_cost_authorization_test.dart` | regra da flag (`true` estrito), padrão negado na suíte, `.gitignore` cobre o arquivo, `.example` sem segredo, **nomes das chaves batem com os defines que o código lê** (pega renomeação silenciosa), Alibaba não volta ao `env.beta.json` |
| `alibaba_cloud_env_wiring_test.dart` | **sonda de enlace**: metade 1 sem defines → falha fechada; metade 2 com defines fictícios → credencial, workspace, endpoint derivado e seleção do provedor real. **Nunca chama `render()`** |
| `alibaba_cloud_placeholder_guard_test.dart` | sentinela não é credencial; o adapter recusa antes de qualquer requisição (testado com cliente HTTP que explode se for usado) |
| `visual_render_provider_selection_test.dart` | as três condições, incluindo "chave real + custo negado → mock" |

Para tornar o enlace testável, os nomes dos defines viraram constantes
(`LocalAlibabaCloudSecretProvider.apiKeyDefineName`,
`EnvAlibabaCloudVisualConfigResolver.workspaceDefineName/regionDefineName`).

**Regressão:** `flutter analyze` 0 erros · `flutter test` **6508 passando**
(12 novos), 0 falhas.

### 12.5 O QUE FALTA EXATAMENTE (bloqueio da geração real)

Nada disto pode ser suprido por mim — exige credencial do PO:

| Campo em `env.alibaba.json` | Estado | O que falta |
|---|---|---|
| `ALIBABA_CLOUD_API_KEY` | `""` **vazio** | a API key real do Model Studio |
| `ALIBABA_CLOUD_WORKSPACE_ID` | `""` **vazio** | o id do workspace do Model Studio |
| `ALIBABA_CLOUD_REGION` | `ap-southeast-1` | **já preenchido** (default) |
| `ALIBABA_CLOUD_PAID_GENERATION` | `false` | vira `true` **somente** quando o PO autorizar o gasto |

De onde vêm os dois valores vazios: console do **Alibaba Cloud Model Studio**
(região Singapore), na conta que tem acesso ao modelo `wan2.7-image-pro`. O
endpoint é derivado automaticamente no formato
`https://{workspaceId}.{region}.maas.aliyuncs.com/api/v1/services/aigc/multimodal-generation/generation`
— não precisa ser configurado.

**Não pedi a chave no chat** e não vou pedir: o arquivo local é o único lugar.
Sequência para habilitar a geração real, quando o PO quiser:

1. preencher os dois campos vazios em `env.alibaba.json`;
2. manter `ALIBABA_CLOUD_PAID_GENERATION=false` até autorizar o custo;
3. com o custo autorizado, rodar **uma** geração controlada para provar o
   caminho real (é a única prova válida de geração — o enlace já está provado,
   a geração real não);
4. só então implementar a ferramenta de chat da opção A.

### 12.6 Pendência da opção A (ainda não implementada)

A ferramenta de geração **dentro do chat** do DJ PRO AI **não foi implementada**.
Ponto de enlace já mapeado (arquivos a tocar, quando autorizado):

| # | Arquivo | Mudança necessária |
|---|---|---|
| 1 | `lib/features/assistant/domain/tool_registry/play_tool_definition.dart` | novo `PlayToolCapability` (ex.: `generateEventVisual`) |
| 2 | `lib/features/assistant/domain/tool_registry/play_tool_registry.dart` | novo `PlayToolDefinition` com `kind: write` (entra no Write Guard) |
| 3 | `lib/features/assistant/services/assistant_capabilities.dart` | switch `canExecuteGenerateVisual` |
| 4 | `lib/features/assistant/services/agent_core/…` | handler da ferramenta + **porta** (o `visual_preview` não pode ser importado pelo assistant — mesma separação usada em `quote_create_write_port.dart`) |
| 5 | `lib/features/visual_preview/…` | implementação da porta sobre o `VisualRenderProvider` já validado |
| 6 | `lib/app/providers/agent_core_provider.dart` | registrar handler + switch (o rounting `tool→module` sai do catálogo sozinho) |

**Por que não implementei agora:** o rounting, o catálogo de ferramentas e o
Write Guard são o contrato que a correção D1–D4 acabou de estabilizar e que foi
validado ao vivo. Mexer neles no fim desta rodada, **sem credencial real**, só
seria verificável por mock — e mock **não** é prova de geração real. A base está
pronta (provedor, configuração, autorização de custo e seleção validados); falta
apenas a credencial para que a implementação seja verificável de ponta a ponta.

**Bônus do portão de custo já entregue:** a ferramenta, quando existir, nasce
incapaz de gastar sem a flag explícita — a proteção não depende de a ferramenta
estar certa.



