# TASKS — EventPro ERP

Registro da task ativa. Tasks concluídas permanecem documentadas em `docs/tasks/`.

---

## CHECKPOINT ATUAL — Homologação `0.3.8+114` (CLONAGEM PROTEGIDA) — PRONTA PARA PROMOÇÃO

**Branch:** `recovery/eventpro-congelado-aprovado` — working tree, **sem commit**

| Item | Valor |
|------|-------|
| Relatório | `docs/tasks/FASE-FINAL-HOMOLOGACAO-114.md` |
| Artefato | `~/OPPERAI-OFICIAL/HOMOLOGACAO/0.3.8+114/OPPER PRO HOMOLOG 114.app` |
| Bundle | `com.example.eventpro.homolog114` (isolado) · `0.3.8+114` |
| `kernel_blob.bin` sha256 | `84c7d610531a59f42ebaecf96098f41bc7dff956c9d88979fe0a2534fa0bf8d6` |
| Suíte | `6704 passing / 26 skipped / 0 failures` · `flutter analyze` 0 erro |
| Evidências | `docs/evidence/114/` · `backups/final-114-20261020/` |
| Promoção | `scripts/promote_official_macos.sh --build 114 --confirm` (não executada) |

**Entregue:** validação de `catalogItemId` (linhas e componentes de pacote) antes
da persistência; vínculo automático do cliente por nome exato para o clone ser
editável; laço de reenvio eliminado (`_replay` terminal); observações de cópia
sem valores voláteis (`QuoteCloneNote`); `ORC-2026-0011` removido do banco
oficial com backup verificado, auditoria em JSON e 0 órfãos; clonagem e edição
validadas pela interface na build 114 (isolamento da origem provado por hash);
PDF sem envio real; build 109, pro112, oficial e todos os backups preservados.

---

## CHECKPOINT ANTERIOR — Beta `0.3.8+10` (QUOTE ITEMS FIX) — promovido ao Official

**Branch:** `recovery/eventpro-congelado-aprovado`

**Status:** **HOMOLOGADO e PROMOVIDO ao Official ✅ — commitado localmente, sem push** — 09/10/2026.

> Seção **reconciliada** com o estado real do ambiente em 09/10/2026. Todo o histórico
> abaixo foi preservado; este passa a ser o checkpoint corrente.

| Item | Valor |
|------|-------|
| Artefato Beta | `~/Desktop/OPPERAI — ARQUIVOS/BETAS/OPPERAI-Beta-0.3.8+10-QUOTE-ITEMS-FIX/` |
| Bundle ID do Beta | `com.example.eventpro.quoteitemsfix` (**isolado** — não alcança o container oficial) |
| Official promovido | `~/OPPERAI-OFICIAL/OPPERAI.app` — `0.3.8` / build `10` / `com.example.eventpro` |
| `App.framework/App` sha256 | `fdecd92c6d0cf1e7ea4e1c0eb408605ea8630ce52c41a3439e3f689cd5c245b3` |
| Checkpoint pré-promoção | `~/OPPERAI-OFICIAL/BACKUPS/PRE-PROMOCAO-0.3.8+10-2026-10-09/` |
| Banco real | `0aeecc7e88e1f15e137fa3371d6ee02b1d23242ba24731f162486ffa6d77c807` · íntegro · **preservado** |
| Suíte (na promoção do `+10`) | **6343 passing / 14 skipped / 0 failures** · `flutter analyze` **0 erro** — atual em 09/10/2026 após BUG-AGENDA-MULTIDIA + BUG #03: **6356 / 14 / 0** |
| Commit | `940b19b` (fix `+10`) · `6148e10` (agenda multi-dia) · `cc60062` (BUG #03) · *este commit* (docs) — **sem push** |

**Bug corrigido (leitura do DJ PRO AI):** a tool `list_quote_equipment` lia a tabela **física**
`quote_equipment` (vazia: 0 linhas) em vez dos itens comerciais do orçamento
(`quote_line_items` + `quote_line_package_components`), respondendo *"nenhum (total: 0)"*
enquanto a tela mostrava 8 itens. Passou a ler `quote.items` (hierarquia item → pacote →
componentes preservada), com `quote_equipment` apenas como **fallback** legado.

**Homologação:** modelo **real (DeepSeek)** sobre cópia do banco respondeu o `ORC-2026-0006`
corretamente (8 itens + composição dos 2 pacotes).

**Arquivos alterados (commitados em `940b19b`):** `erp_module_agent_tools.dart`,
`deterministic_agent_reasoner.dart`, `agent_mission_fact_consolidator.dart`,
`play_tool_registry.dart` (ajuste do campo canônico `name`), +
`list_quote_items_package_hierarchy_test.dart` e `dj_pro_ai_quote_items_homolog_test.dart` (novos)
e 3 testes existentes ajustados.

**Correções aplicadas na retomada de 09/10/2026 (commitadas localmente, sem push):**

1. **BUG-AGENDA-MULTIDIA** — DJ PRO AI respondia disponibilidade/conflito de semana/mês com base
   **apenas no primeiro dia**. Corrigido (2 arquivos) + teste de regressão ativo.
   Ver `docs/tasks/BUG-AGENDA-MULTIDIA.md`.
2. **BUG #03** — 40+ linhas de garantias derrubavam a geração do PDF. Corrigido (1 arquivo) +
   teste de regressão. Ver `docs/tasks/BUG-03-GARANTIAS-PDF.md`.

---

## BUG #01 + BUG #02 — Garantias do Orçamento: preservação e paginação no PDF

**Branch:** `recovery/eventpro-congelado-aprovado`

**Status:** **HOMOLOGADO MANUALMENTE ✅ — sem push** — 02/10/2026.

> **Histórico preservado — checkpoint anterior.** O checkpoint corrente passou a ser o
> **Beta `0.3.8+10`** (seção no topo deste documento), homologado e promovido ao Official.

Este foi o **checkpoint funcional homologado anterior**: o Beta `0.3.8+3` foi
instalado e testado manualmente em uso real no Mac pelo Product Owner, com
resultado **APROVADO**.

| Item | Valor |
|------|-------|
| Beta homologado | `0.3.8+3` (`CFBundleShortVersionString 0.3.8` / `CFBundleVersion 3`) |
| HEAD | `bfb146b` |
| BUG #01 — Garantias preservadas | `b54896b` (correção) + `e7383c8` (persistência real) — **HOMOLOGADO** ✅ |
| BUG #02 — Paginação das Garantias no PDF | `bffb70a` — **HOMOLOGADO** ✅ |
| Suíte | **6141 passing / 7 skipped / 0 failures** |
| `flutter analyze` | **0 erro** (181 warnings/infos, todos pré-existentes) |
| `schemaVersion` | **36** (inalterado — nenhuma migration) |
| Artefato | `~/Desktop/OPPERAI-Beta-0.3.8+3/` (`eventpro.app` + zip + `VERSAO.txt`) |
| Push | **não realizado** — branch sem upstream configurado |

### BUG #01 — Garantias do orçamento preservadas

As garantias do orçamento não apareciam no preview/PDF quando o campo estava
vazio, e o texto digitado não era preservado ao salvar. Causa raiz: o campo
`guarantees` (v34) era **descartado nas duas reconstruções do orçamento** — na
criação do rascunho (`QuoteDraftCreationService`) e ao salvar a edição
(`QuotesNotifier.updateQuote`); além disso a visualização só mostrava a seção
quando havia texto próprio, ignorando o fallback de cards padrão que o PDF já
aplicava.

Correção em `b54896b`: repassa `guarantees` nos dois pontos de reconstrução e
extrai a lista padrão e a precedência (**o texto do orçamento substitui o padrão;
nunca soma a ele**) para `QuoteGuarantees`, fonte única lida pelo PDF e pela
visualização. PDF sem mudança visual (mesmos cards, mesma ordem). Cobertura de
persistência real (SQLite via Drift, incluindo o fallback dos 5 itens padrão) em
`e7383c8`.

> No BUG #02 essa fonte **não foi alterada** — `QuoteGuarantees` permaneceu
> intacto.

### BUG #02 — Paginação das Garantias no PDF

A seção "Garantias" podia ser **partida pela quebra de página**. Nos estilos
claros (Básico, Timbrado e Executive) o título "Garantias" cabia no rodapé de uma
página e os 5 cards iam para a seguinte, deixando a seção com cara de vazia; no
Premium isso não ocorria porque o hero já empurrava a seção inteira para a página
seguinte — por isso só ele parecia correto.

A causa não era dado, nem regra de negócio, nem contraste: o card é um
`Container > Column[título, wrap de cards]`, que o `MultiPage` pode dividir.
Correção em `bffb70a`: a seção passa a ser envolta em `pw.Inseparable`, o mesmo
tratamento já dado a Pagamento, Observações e Aceite. Nenhuma regra de garantias
mudou — mesmos textos, ícones, cores e layout por estilo.

O limite de "40+ linhas de garantias" que derruba a geração do PDF foi
verificado como **pré-existente** (mesma exceção antes e depois da correção)
e ficou registrado como **BUG #03**. **Corrigido em 09/10/2026** — ver
`docs/tasks/BUG-03-GARANTIAS-PDF.md` (blocos pagináveis; até 16 itens a saída
é idêntica à de antes).

### Validação manual (Product Owner)

- Orçamento de referência: **ORÇAMENTO 008 / ORC-2026-0008**, no estado de dados
  real.
- Estilos verificados: **Básico, Premium, Timbrado e Executive**.
- Preview e PDF final verificados.
- Fluxo de abrir / editar / gerar PDF validado.
- Resultado: **APROVADO** ✅.

Fora de escopo e **não iniciados**: CP-7 e CP-8. (BUG #03 **corrigido em 09/10/2026** — ver
`docs/tasks/BUG-03-GARANTIAS-PDF.md`.)

---

## CP-6 — DJ PRO AI: raciocínio multi-módulo (planos compostos + faturamento previsto)

**Branch:** `recovery/eventpro-congelado-aprovado`

**Status:** **IMPLEMENTADO, REVISADO e COMMITADO ✅ — sem push** — 01/10/2026.

Commits locais: `79a6927` (consolidação) e `d795f42` (correções da revisão do
Product Owner). A revisão do `79a6927` levantou 9 pontos; os 3 de risco real
foram corrigidos e estão detalhados em "Revisão do CP-6" abaixo. Aguardando
aprovação do Product Owner para push.

**Objetivo do checkpoint:** o planner C3 compõe planos com vários módulos e a
síntese consolida o resultado. Exemplo-alvo do roadmap: *"quanto vou faturar com
os eventos do mês que vem?"* → consolidado.

**Decisão de produto (faturamento previsto):** soma dos **contratos assinados**
vinculados aos eventos do período consultado. Orçamentos aprovados **não**
entram (futuro indicador "pipeline comercial"); notas/invoices emitidas **não**
entram; **Financeiro permanece fora do escopo de leitura** neste ciclo.

### Entregue — Parte A: vocabulário de status em planos compostos

O planner já compunha planos multi-módulo (o executor roda os passos na ordem de
`priority`, e a ordem coincide com a dependência `quote`→`agenda`), mas o
vocabulário de status **não era consistente entre módulos**: numa pergunta
composta um módulo filtrava e o outro devolvia a lista inteira.

- Orçamentos: `recusados`→`rejected`, `cancelados`→`cancelled`,
  `rascunho`→`draft`, `em aberto`→`draft,sent`. Antes, *"quais orçamentos foram
  recusados?"* devolvia **a lista completa, aprovados incluídos**.
- Frota: `disponiveis` **não** contém `disponivel` — *"quais veículos estão
  disponíveis?"* saía sem filtro e listava a frota inteira, manutenção incluída.
- Lotes: `inativo` contém `ativo` — *"quais lotes estão inativos?"* devolvia os
  lotes **ativos**. O ramo terminal passou a vir antes e retorna o complemento
  do conjunto ativo (`finalized,cancelled`).
- Nenhum valor de domínio atravessa módulos num plano composto.

### Entregue — Parte B: consolidação "faturamento previsto"

Resposta **determinística** (o número não passa pelo modelo) resolvida no
pipeline antes do planner/modelo/síntese, como uma mutação de Agenda:

- `PlayRevenueForecastPort` (+ `_result`, `_projection`, `_contract`) no domínio
  do assistente; adapter no módulo de Contratos.
- `ContractRevenueForecastService` **reusa o `ContractQueryService`** para a
  listagem de assinados e faz o *join* que a conversa precisa:
  `ContractEventSnapshot` (data do evento, multi-dia por sobreposição) e
  `Quote.totalCents` (valor do orçamento de origem).
- `PlayRevenueForecastPhraser` monta a resposta PT-BR com o valor formatado.
- Sem período resolvido, o assistente pergunta — nunca soma janela inventada.
- **Nunca inventa**: contrato sem snapshot/orçamento vira `unpricedContractCount`
  (total parcial é rotulado), varredura no limite vira piso declarado, e falha de
  leitura é admitida em vez de virar "R$ 0,00".
- Wording de invoice/financeiro (`nota fiscal`, `NF`, `faturei`, `faturamento do
  mês`, `a receber`, `fluxo de caixa`) não é capturado.

**Arquivos criados:**

| Arquivo | Papel |
|---|---|
| `lib/features/assistant/domain/play_revenue_forecast/*` (6) | Porta, resultado, projeção, contrato, resolvedor e fraseado |
| `lib/features/contracts/utils/contract_revenue_forecast_service.dart` | Consolidação read-only sobre contratos assinados |
| `lib/features/contracts/assistant/contracts_play_revenue_forecast_adapter.dart` | Implementação do port |
| `lib/app/providers/play_revenue_forecast_provider.dart` | Composição raiz |

**Arquivos alterados:** `play_query_planner_engine.dart` (vocabulário de status),
`play_local_pipeline.dart` (gate determinístico + param + helper),
`play_page.dart` / `play_widgets.dart` / `play_conversation_controller.dart`
(fiação do port), `app_router.dart` (injeção),
`docs/assistant/structured-reads.md`.

**Testes (24 novos + 5 de planner):**

| Arquivo | Casos |
|---|---|
| `.../play_revenue_forecast_resolver_test.dart` | 8 — o que é e o que **não** é previsão |
| `.../play_revenue_forecast_phraser_test.dart` | 8 — fraseado, parcial, zero real, formatBrl |
| `.../contract_revenue_forecast_service_test.dart` | 9 — só assinados, multi-dia, honestidade, ordem |
| `.../contracts_play_revenue_forecast_adapter_test.dart` | 8 — capability, falha, somente leitura |
| `.../play_revenue_forecast_pipeline_test.dart` | 5 — fim a fim no pipeline |
| `.../play_query_planner_test.dart` | grupo CP-6 (43–47) |

**Verificação:** `flutter analyze` sem issues nos arquivos tocados; assistant +
contracts + quotes **3922 testes passando**; suíte completa **6123 testes**.

### Revisão do CP-6 — correções aplicadas (commit de revisão)

Auditoria do `79a6927` encontrou 9 pontos; os três de risco real foram corrigidos
sem alterar a definição de produto:

1. **Falso negativo de leitura.** Sem nada somável, mas com algum assinado
   não-precificável, a resposta era *"Não consegui consultar os contratos agora.
   Tenta de novo"* — um retry impossível — quando a verdade podia ser `R$ 0,00`.
   Causa: o código não distinguia *"não consegui ler o ERP"* (transitório) de
   *"não consigo fechar um total"* (dado incompleto). Nova variante
   `PlayRevenueForecastIncomplete` nomeia o que travou e não convida a retentar;
   `InternalFallback` volta a significar **apenas** falha real de leitura.
2. **Aviso de parcial fora da janela.** O contador subia **antes** do teste de
   período, então um assinado antigo sem valor contaminava qualquer consulta
   futura. Agora há dois contadores de semântica distinta
   (`unpricedInPeriodCount` × `undatedContractCount`), ambos contados **depois**
   da sobreposição.
3. **Latência.** Cada assinado exige snapshot + orçamento: até ~1000 leituras
   sequenciais por turno. O serviço passou a ler em **lotes concorrentes**
   limitados (`readBatchSize = 25`), com a ordenação final ainda global e
   determinística (teste com 60 contratos em 3 lotes).
4. **Endurecimento.** O gate passou a ler `turnText` em vez de `effectiveText`:
   o texto enriquecido pela *context memory* não pode transformar um follow-up
   em pergunta de previsão.

Não corrigidos, com justificativa registrada: `scanCapped` (rótulo "piso" é
honesto — a varredura pode de fato ter perdido assinados), *"faturamento do
mês"* continuar em `pendingTopics` (decisão de produto), deduplicação (já
impedida por `duplicateActiveContract`), pós-processador e duplicação da
gramática `CTR-` (cosméticos).

**Escopo excluído:** Financeiro (CP-3) e Faturamento/invoice continuam **não
conectados** (`pendingTopics`); proativas (CP-7); escrita/edição (CP-8);
homologação (CP-9). Nenhuma alteração de schema, `schemaVersion`, DAOs,
migrations, regras de negócio de Contrato/Orçamento/Financeiro ou segundo
pipeline.

---

## CP-P — DJ PRO AI: extração estrutural do pipeline (PlayLocalPipeline)

**Branch:** `recovery/eventpro-congelado-aprovado`

**Status:** **COMPLETO E VALIDADO ✅** — 28/09/2026. *(Trilha executada e
commitada naquela data, mas não registrada aqui até 01/10/2026.)*

**Objetivo:** reduzir `PlayLocalPipeline` extraindo responsabilidades coesas para
unidades testáveis isoladamente, **sem mudança de comportamento**. Cada extração
tem uma suíte própria e é fechada por testes de **equivalência pela ponta**, que
rodam o `PlayLocalPipeline` real e afirmam que as respostas continuam as mesmas.

| Checkpoint | Entrega | Commit | Testes |
|---|---|---|---|
| CP-P1 | `PlayTurnState` — estado do turno (contadores, janela, follow-up) | `a39c14b` | 8 |
| CP-P2 | `PlayTurnGateway` — normalização, classificação e gates de segurança | `c984e6c` | 16 |
| CP-P3 | `PlayToolSelector` + `PlayFieldExtractor` | `0cb7442` | 19 + 20 |
| CP-P4 | `PlayReplySelector` — precedência da fala (absorve o CP-2) | `433df3e` | 21 |

**Total:** 4 commits, **+2193 / −695 linhas líquidas** (`a39c14b^` → `433df3e`,
11 arquivos), **84 testes**. O churn bruto somando os quatro commits é
+2203 / −705; a diferença de 10/10 é reescrita interna do
`play_local_pipeline.dart` (linha adicionada num checkpoint e removida em
outro), não trabalho entregue.

**CP-P4 — precedência da fala.** A cadeia CP-2
(`modelo → social → síntese → casual → estruturado`) saiu do pipeline levando
junto os auxiliares que ela consome: o cálculo do `socialReply`, a resposta
casual (`_composeCasualReply`), o contexto de posicionamento
(`_positioningContext`, `_relativeWindowLabel`) e o reconhecimento de cortesia
(`_isCourtesyReply`, `_greetingFor`). A suíte cobre a ordem da cadeia, a
**preguiça** dela (o composer estruturado só roda quando a cadeia chega nele,
via callback) e a voz conversacional em si.

**Ficou deliberadamente no pipeline** — não faz parte da decisão de precedência:

- `_composeReply` — o composer estruturado legado, alcançado **lazily** pelo
  callback `composeStructured`;
- `_executionIsClear` e `_hasOperationalContextSignal` — lidos durante o
  roteamento e o registro do turno, não durante a escolha da resposta.

**Escopo excluído:** nenhuma funcionalidade nova, nenhuma alteração de
comportamento, schema, regras de negócio ou capabilities. É refatoração pura.

---

## CP-2 — DJ PRO AI: conversa social e turnos casuais ("fim do beco sem saída")

**Branch:** `recovery/eventpro-congelado-aprovado`

**Status:** **IMPLEMENTADO e VALIDADO ✅ — aguardando aprovação de commit** — 28/09/2026.

**Objetivo:** um turno casual pós-apresentação **sempre** responde como conversa — nunca com o chavão — e `que legal` deixa de ser tratado como `wellbeing`.

**Diagnóstico (evidência no código):** `kkk`/`rs`/`rsrs`/`show`/`entendi`/`combinado` viviam **apenas** em `_filler`; `kkkk`/`haha`/`top` não existiam na lista. Nos dois casos o resolver devolvia `none`, o turno caía em `_composeCasualReply` e, após a introdução, terminava no `PlayConversationalFallback` — o chavão. `legal` estava em `_families` como `wellbeing`.

**Entregue:**

- `PlayConversationalIntentKind` ganhou **`casual`** (risada/reconhecimento) e **`positioning`** (decisão sobre o que foi mostrado); `legal` saiu de `wellbeing` para `casual`; `kkk`/`rs`/`rsrs`/`show`/`entendi`/`combinado` saíram de `_filler` para `casual`.
- `_kindFor` corrige dois casos: decisão (`então vou tirar o dia de folga`, `então tá tranquilo`) vira **positioning**; `bom`/`boa` isolados (ou `que bom`) viram **casual** — só `bom dia`/`boa noite` seguem greeting.
- `PlaySocialReplyComposer` responde `casual` e `positioning` com redação que **alterna** por número de turnos (dois `kkkk` seguidos não repetem a frase).
- Novo `PlayPositioningContext`: o posicionamento cita a janela **somente** quando o turno anterior consultou a Agenda e ela veio vazia; sem contexto confirmado, reconhece sem afirmar disponibilidade. A pipeline guarda a janela e o estado, e prefere o termo relativo (`hoje`/`amanhã`) ao rótulo com data.
- **Precedência:** um turno que o vocabulário social explica **por inteiro** agora vence a síntese determinística (necessário para `show`, que também é palavra-chave operacional de evento). Modelo real continua na frente.

**Guardas (testadas):** `bom dia, como está minha agenda hoje?` segue no pipeline; `show do Rancho amanhã`, `tem show amanhã?` e `kkkk, o que tenho hoje?` continuam operacionais — a sobra de tokens é o que torna a prioridade segura.

**Verificação:** `flutter analyze` sem issues nos arquivos tocados; suíte do assistente **2500 testes passando**; `play_conversational_behavior_test.dart` com o grupo CP-2 (7 cenários) verde.

**Docs:** `docs/assistant/play_conversational_layer.md` (camada, regras 6 e 7, testes).

**Escopo excluído:** tool calling real no planner, Financeiro (CP-3), Contratos/Faturamento (CP-4), Operações/Logística (CP-5), multi-módulo (CP-6), proativas (CP-7), escrita/edição (CP-8), homologação (CP-9). Nenhuma alteração de schema, catálogo de tools, `schemaVersion`, DAOs, providers ou segundo pipeline. Confirmação e gravação intocadas.

---

## FASE CONVERSACIONAL — DJ PRO AI ("Uma IA. Um cérebro. A empresa inteira.")

**Branch:** `recovery/eventpro-congelado-aprovado`

**Status:** **IMPLEMENTADO e VALIDADO ✅ — aguardando aprovação de commit** — 28/09/2026.

**Objetivo:** tirar o vocabulário interno do caminho do usuário. O DJ PRO AI conversa em PT-BR — cumprimenta, continua o assunto, responde follow-ups curtos (`onde?`, `que horas?`, `e amanhã?`) e responde "sua agenda está livre" em vez de "não encontrei resultados" — sem perder determinismo, confirmação obrigatória e verificação de gravação.

**Checkpoints:**

- **CP-A — núcleo conversacional:** `PlayConversationalIntentResolver` (turnos sociais, nunca sobre dado de ERP), `PlaySocialReplyComposer` (saudação canônica por hora, identidade única, respostas de identidade/capacidade) e abertura com tom de conversa.
- **CP-B — resposta natural:** `PlayTechnicalCopyPhraser` traduz códigos do motor/prefixos de módulo/atribuições; `PlayLimitationPhraser` silencia limitações internas; `PlayNaturalReplyComposer` passa toda seção por esse fraseado e deduplica.
- **CP-C — fio da conversa:** `PlayFollowUpResolver` ganhou `que horas?` (além de `onde?`, `que horas termina?`, ordinal, próximo); consulta sem resultado virou resposta natural (`Sua agenda está livre para o dia…` / `… amanhã (24/07/2026)`), preservando o termo relativo que o usuário usou.
- **CP-D — suíte de comportamento:** `play_conversational_behavior_test.dart` com os 20 cenários (conversa social, memória, follow-ups, consulta com/sem resultado, troca de assunto, apresentação única, ausência de jargão, `CREATE_EVENT` com confirmação/recusa/falha de gravação, dia preservado) + `play_reply_expectations.dart` com asserções compartilhadas.
- **CP-E — verificação:** `flutter analyze` sem erros e suíte completa verde (as 20 falhas restantes são de `test/.tmp_ref/`, scratch gitignored que depende de banco/dados reais e datas fixas).

**Correção de regressão encontrada na verificação:** a abertura ("Posso consultar sua agenda, orçamentos, clientes, estoque e contratos") era lida como pedido de autorização e definia `currentModule = equipment` para o turno social; no turno seguinte, `E a equipe?` era reescrito como pergunta de estoque e a Context Memory (FEATURE-011) deixava de resolver a equipe. Correções: `detectAuthorizationRequest` ignora abertura/apresentação (`Sou o DJ PRO AI`), `recordTurn` recebe `isSocialTurn` e um turno social não define módulo/tópico nem cria pendência — resolve os testes 11 e 12 de `play_context_memory_widget_test.dart`.

**Verificação:** `flutter analyze` sem erros (apenas info/warnings pré-existentes fora do escopo); `flutter test` com 5419 testes passando; `play_conversational_behavior_test.dart` 22/22; nenhuma alteração de schema, tools, DAOs ou providers.

**Docs:** `docs/assistant/play_conversational_layer.md` (novo) + registro em `docs/assistant/assistant.md`; esta seção.

**Escopo excluído:** nada de voz/avatar novo, nenhum provider/SDK/HTTP, nenhum segundo pipeline, nenhuma migration.

---

## AJUSTE FINAL DA AGENDA — pesquisa rápida no lugar do card do DJ PRO AI

**Branch:** `recovery/eventpro-congelado-aprovado`

**Status:** **IMPLEMENTADO, VALIDADO e COMMITADO ✅** — 27/09/2026 (commit `5a1e996`).

**Objetivo:** manter a Agenda visualmente idêntica e reduzir o card grande "DJ PRO AI" do rodapé da coluna direita a uma **faixa compacta de pesquisa rápida** ("Pergunte sobre sua agenda..."), sem criar segunda IA nem segundo pipeline: a consulta reutiliza a trilha de leitura do DJ PRO AI.

**Decisões do PO:** motor = reuso do DJ PRO AI (`djpro`); sem avatar 3D/voz/notas na Agenda (`sominimo`); calendário absorve a sobra vertical (`calendario`); card antigo removido (`remover`); visual aprovado (`aprovado`); testes migrados + golden re-baselinado (`tudo`); stack legado `agenda_availability_*` removido; documentação atualizada.

**Entregue:**

- `AgendaQuickAskBar` (56px) no lugar de `AgendaAvailabilityQueryCard` (arquivo removido, 1480 linhas) — marca discreta do DJ, campo, envio, resposta em até 3 linhas dispensável, guarda de duplo disparo, resposta limpa ao alterar a pergunta.
- `LocalPlayQuickAskService` + `PlayQuickAskOutcome`: decide entre responder inline e encaminhar para `/assistant` (dentro da Agenda, leitura de um dia; fora dela — outro módulo, escrita, datas conflitantes, período multi-dia, plano não executável, leitura falha — o turno vai para a tela completa).
- Calendário absorve a sobra vertical da coluna; nenhum vazio no rodapé; colunas na mesma linha de base.
- Remoção do stack legado sem uso (`agenda_availability_request_parser`, `_assistant_service`, `_response_formatter`, `_query_service`, `agenda_query_result` + models e 5 arquivos de teste). Backup em `.backups_eventpro/agenda_availability_stack_20260927-204728/`. **Mantidos** `agenda_availability_analyzer.dart` e `agenda_availability_result.dart` (usados por `LocalAgendaTools`).
- Removido também `lib/features/agenda/models/agenda_query.dart` (`AgendaQuery`/`AgendaQueryKind`), que ficou **sem nenhum importador** após a saída do stack legado — remoção autorizada pelo PO, backup em `.backups_eventpro/agenda_query_orphan_20260927-1718/`.
- Banco/schema e ferramentas de criação de eventos **intocados**.

**Verificação:** `flutter analyze` sem issues nos arquivos tocados; **265 testes** em `test/features/agenda/` passando (revalidado após a remoção do órfão); golden da Agenda re-baselinado (backup do anterior em `.backups_eventpro/`).

**Pendência registrada (task separada, com plano e aprovação antes):** `LocalAgendaTools._analyze` consulta a Agenda **apenas no primeiro dia civil** de um intervalo — uma pergunta de semana/mês devolve status baseado só no dia inicial. A faixa contorna encaminhando períodos multi-dia, mas o caminho do DJ PRO AI continua incorreto e precisa de correção própria.

**Docs atualizados:** `docs/business-rules/agenda-inteligente.md` (reescrito para o novo ponto de entrada), `ARCHITECTURE.md` (seção da pesquisa rápida + tabela de módulos), `TASKS.md` (esta seção). `docs/tasks/TASK-026.md` permanece como registro histórico do que foi entregue na época.

---

## D1 — WhatsApp Bridge (relé Cloud API ↔ OPPERAI)

**Branch:** `recovery/eventpro-congelado-aprovado`

**Status:** **IMPLEMENTADO, DEPLOYADO e HOMOLOGADO em runtime ✅ — BLOQUEADO NA META ⏳** — 10/09/2026 (commit `dea88cf`).

**Objetivo:** canal WhatsApp oficial (Meta Cloud API) mantendo o OPPERAI **local-first** — o Supabase guarda apenas a caixa de entrada do relé; nenhum dado de ERP é migrado.

**Arquitetura:** Edge Function `whatsapp-bridge` (Deno) recebe o webhook assinado da Meta, persiste o inbox no Supabase e encaminha respostas à Graph API. O app consome `/inbox`, `/reply` e `/processed` via `Bearer BRIDGE_API_KEY`.

**Rotas:** `GET /` (verificação do webhook) · `POST /` (entrega do webhook) · `GET /inbox` · `POST /reply` · `POST /processed`.

**Autenticação:** HMAC-SHA256 (`X-Hub-Signature-256` com `WHATSAPP_APP_SECRET`) no webhook; verify token no `GET /`; `Bearer BRIDGE_API_KEY` nas rotas do app — tudo **fail-closed** e com comparação em **tempo constante**. `verify_jwt = false` é intencional.

**Persistência:** tabelas de relé `whatsapp_conversations` e `whatsapp_messages`, com **RLS habilitado e zero policies** (só a função acessa, via service-role). O app nunca fala com o Supabase direto e nunca recebe a `service_role`.

**Idempotência:** `wamid` único no banco + checagem `findMessageByWamid` na ingestão (protege contra redelivery da Meta); eventos não-mensagem são reconhecidos sem persistir.

**Configuração do app:** `WHATSAPP_BRIDGE_ENDPOINT` + `WHATSAPP_BRIDGE_KEY` via `--dart-define-from-file=env.beta.json` (`WhatsAppBridgeConfig.isConfigured`).

**Bloqueio na Meta (estado ATUAL — leitura de 16/10/2026):** o número `+55 67 9257-2033` (Phone Number ID `1287165577816965`) retorna `is_on_biz_app = false`, `platform_type = NOT_APPLICABLE` e `code_verification_status = EXPIRED`. Ou seja: **não está provisionado** para a Cloud API e a **Coexistence não está habilitada**. Não há caminho self-serve oficial e não destrutivo para mover este número — depende de **Provedor de Tecnologia** ou **Parceiro de Soluções** (Meta). *(Histórico da divergência: até 15/10 a leitura indicava `is_on_biz_app = true` + `platform_type = ON_PREMISE`, e era isso que fazia `POST /register` responder "Register endpoint is not available for SMB businesses". Esse estado **não se confirma mais** na consulta de 16/10 — porém o PO relata que o número **segue em uso no WhatsApp Business App do celular**, o que é incompatível com `is_on_biz_app = false`. A contradição está registrada e **não resolvida** em `docs/tasks/D1-WHATSAPP-BRIDGE.md` §23.4, e é justamente o que a decisão de rota precisa endereçar. Os IDs antigos `1037221512554919` / `1360672767125860` não existem mais.)*

**Homologado:** `db push` aplicado · função deployada (`ACTIVE`) · 5 secrets configurados · **44/44** testes em `test/features/whatsapp/` · Beta abriu e a tela WhatsApp reconheceu a configuração **sem** o erro "WhatsApp não configurado neste build" · `isConfigured == true` confirmado na instância viva · `GET /inbox` do app → **HTTP 200** com `lastErrorMessage = null` · bearer inválido → **401**.

**Ainda depende da Meta:** webhook real, `/reply` real, Callback URL e verificação do número.

**Re-verificação em 15/10/2026 (somente leitura):** App, WABA e número estão em **Eventpro** (`2272243830260561`) — o portfólio *Dj Marcelo Pp* (`3486531448192340`) **não possui** ativo de WhatsApp. Os IDs mudaram: WABA **`1804723044302346`** e Phone Number ID **`1287165577816965`** — os valores `1037221512554919` / `1360672767125860` citados acima **não existem mais** na Meta. A **Callback URL já está configurada** apontando para o bridge (verify token definido, campos em v26.0). O número segue **não verificado e não registrado**; o bloqueio SMB/`ON_PREMISE` provavelmente persiste. Nada foi alterado. Detalhes e material para a decisão de rota em `docs/tasks/D1-WHATSAPP-BRIDGE.md` §18.

**Correções aplicadas em 16/10/2026:**

- **Assinatura da WABA** (§20) — a consulta `GET /1804723044302346/subscribed_apps` retornava `{"data":[]}`: o app **não estava inscrito** na WABA atual. Causa raiz do silêncio do webhook. Corrigida com `POST` autorizado pelo PO → resposta `{"success":true}`; o `GET` de verificação passou a retornar o app `1061129130067263` (*EventPRO*). Callback URL e verify token **preservados** (sem parâmetros de override).
- **Secret `WHATSAPP_PHONE_NUMBER_ID`** (§21) — continha `1360672767125860` (ID morto). Corrigido para **`1287165577816965`**, confirmado por digest SHA-256. **Sem deploy** (a Supabase aplica secrets na hora; o bridge lê o env a cada requisição).

**Preparação de Coexistence no bridge (16/10/2026, §22):** o bridge **não digeria** os campos de Coexistence — `history`, `smb_message_echoes`, `smb_app_state_sync` e `account_update` eram respondidos com `accepted: 0`, sem persistir. Pior: uma implementação ingênua classificaria o **eco** (`from` = nosso próprio número) como mensagem recebida e faria o OPPER PRO **responder a si mesmo**, em laço, com mensagens reais. Implementada a invariante **"somente o campo `messages` gera linha `pending`/respondível"**: eco vira `outbound`, histórico entra como `processed`/`sent` (nunca é respondido), contatos vão para a nova tabela `whatsapp_contacts` (migration **criada e não aplicada**) e `account_update` só gera log mascarado. Também corrigidos no caminho: 2 erros TS2580 que quebravam o `deno check`, 4 testes de integração falhando por vazamento de corpo e o corpo da resposta de sucesso da Meta nunca liberado no `/reply`. Testes: **55 passed / 0 failed** (era 40/4) e `deno check` **0 erros** (era 2). Coexistência segue **impossível** com o app atual: faltam Tech Provider e Embedded Signup, e os 3 campos **não estão assinados** na WABA. Nada foi implantado; o número segue o bloqueio de §21.

5. **`/reply` honesto e caminho oficial de Coexistence (16/10/2026).** §24: o `2xx` da Meta deixou de ser tratado como prova de envio — sem `wamid` utilizável a tentativa é gravada como `failed` e a resposta é `sent:false` / `unconfirmed` (antes: `sent` mesmo com corpo vazio). O `wamid` real passou a substituir o placeholder local, habilitando o casamento com webhooks de status. Também corrigidos na revisão: corpo de resposta não liberado nas chamadas falhas ao Supabase e ordem `503 not_configured` antes da checagem de assinatura (revelava a configuração a um chamador não autenticado). Testes: **61 passed / 0 failed** (deno) e **46/46** (node), `deno check` **0 erros**. §25: doc oficial de Coexistence confirma o critério `is_on_biz_app: true` + `platform_type: CLOUD_API` — hoje `false`/`NOT_APPLICABLE`, logo **não habilitado**. O bloqueio real é ser **Provedor de Tecnologia ou Parceiro de Soluções** (dois caminhos, ambos preservando o app no celular); no fluxo, **o registro do número é pulado** ("o número já está registrado") e o código de verificação é gerado pelo próprio Embedded Signup — o `EXPIRED` atual será substituído.

6. **Fechamento de L2/L3 + testes realmente executáveis (16/10/2026).** §26: a suíte de integração **não era inexecutável** — faltava apenas o binário do Deno (a revisão anterior errou o diagnóstico). Roda com `npx --yes deno test --allow-env --allow-net` sobre os dois arquivos, **sem alterar nenhum arquivo** para isso. **L2:** falha de envio de `/reply` (`!upstream.ok` e exceção de `fetch`) deixou de existir só em `console.log` e passa a gravar linha outbound `failed` — o 502 e o `error.code` não mudaram. **L3:** os inserts passaram a usar `resolution=ignore-duplicates` e `createConversationIfMissing` re-lê o `id` do vencedor, de modo que redelivery concorrente do mesmo `wamid` **não vira mais HTTP 500** (era 409 → exceção → Meta reenviava). Erro real de escrita **continua lançando** de propósito (5xx faz a Meta reenviar; engolir perderia mensagem de cliente). Testes: **66 passed / 0 failed** (deno, era 61) e **50/50** (node, era 46), `deno check` **0 erros**; 3 asserções existentes foram ajustadas (declaradas e aprovadas antes da implementação) e 5 testes novos adicionados.

**Estado após as correções:** as duas camadas de configuração (app + WABA) e o secret estão corretos. O **único bloqueio funcional restante** é o **registro do número**, que depende da Meta (chamado SMB pelo celular) ou de um Tech Provider — rota ainda **não decidida**. `POST /reply` só funcionará depois disso. **D1 continua NÃO concluído.** Pendente também: revogar o token de usuário exposto pelo snapshot do Explorer (§20.5, §23.5), decisões abertas de §22.7 (privacidade dos contatos, política de ingestão do histórico, fila para lotes grandes de `history`) e autorização para deploy + aplicação da migration.

**Operações proibidas:** `/register` · `/deregister` · exclusão de número/WABA/conta · "Apagar minha conta" no Business App — todas destrutivas ou bloqueadas; exigem aprovação explícita do PO.

**Histórico completo:** `docs/tasks/D1-WHATSAPP-BRIDGE.md`.

**Commit:** `dea88cf` — `feat(whatsapp): persistir bridge e integração WhatsApp D1`.

---

## FATURAMENTO → FINANCEIRO — Receita automática ao pagar Invoice

**Branch:** `recovery/eventpro-congelado-aprovado`

**Status:** **APROVADO e HOMOLOGADO no Beta pelo PO ✅** — 03/09/2026 (commit `16103bb`, schema v31).

**Objetivo:** integrar automaticamente Billing/Faturamento ao Financeiro: quando uma Invoice é marcada como `paid`, uma receita (income) é criada automaticamente no Financeiro, de forma **atômica e não-duplicável**.

**Regras registradas:**

- A partir do **schema v31**, marcar uma Invoice como `paid` gera automaticamente uma receita no Financeiro.
- A receita fica vinculada diretamente à **`invoiceId`** e também ao **`quoteId`** (agregação por orçamento preservada).
- **1 Invoice paga = 1 receita financeira** (índice único `idx_financial_entries_invoice_id` + guarda de idempotência + matriz de status).
- **Não existe backfill** para invoices/pagamentos históricos — a integração vale daqui para frente; histórico intocado.
- A categoria automática segue a regra aprovada **`single_active`**: exatamente 1 categoria de receita ativa; caso contrário o pagamento é **bloqueado** com mensagem para configurar.
- A operação é **atômica** (transação única) para evitar Invoice paga sem receita ou receita sem pagamento correspondente.

**Implementação:** `InvoicePaidRevenueService` (transação + idempotência + categoria), vínculo `FinancialEntry.invoiceId` (coluna + índice único, migration v30→v31), wiring no `InvoiceWorkflowService`/`InvoiceNotifier` com invalidação do Financeiro.

**Verificação:** `flutter analyze` (0 erros), suíte de produto **5.015 testes passando** (17 falhas apenas em probes `test/.tmp_ref`, ignorados), `flutter build macos --debug` ✅.

**Histórico completo:** `docs/tasks/FATURAMENTO-FINANCEIRO-RECEITA-AUTOMATICA.md`.

**Commit:** `FATURAMENTO → FINANCEIRO — receita automática ao pagar Invoice` — *este commit*.

---

## CORREÇÃO CRÍTICA — PDFs OPPERAI sem marca "RASCUNHO"

**Branch:** `recovery/eventpro-congelado-aprovado`

**Status:** **APROVADO pelo PO ✅** — 28/08/2026.

**Problema:** o PDF do orçamento em rascunho (`draft`) era gerado com marca d'água gigante de desenvolvimento ("RASCUNHO") sobre todas as páginas, além da coluna "Status: Rascunho" no cabeçalho — resultado inaceitável para envio ao cliente.

**Correção (na origem compartilhada):**

- `quote_pdf_status_policy.dart`: `overlayFor(QuoteStatus.draft)` agora devolve overlay **vazio** (sem marca d'água, sem badge); novo `documentStatusLabel(draft)` devolve rótulo vazio; novo `shouldShowStatusColumn()` omite a coluna de status no draft.
- `quote_pdf_document_builder.dart`: usa `QuotePdfStatusPolicy.documentStatusLabel(...)`.
- `quote_pdf_generator_service.dart`: coluna "Status" do cabeçalho só é renderizada quando há estado comercial a comunicar.
- Estados comerciais **preservados**: `ENVIADO`/`APROVADO` (badge), `RECUSADO`/`CANCELADO` (marca + badge).
- Auditoria: Contrato e Checklist Operacional já estavam limpos; Faturamento não gera PDF.

**Testes:**

- `quote_pdf_no_dev_mark_test.dart` (novo): proteção via `extractPdfText` — nenhum PDF de produção contém `RASCUNHO`/`DRAFT`/`DEMO`/`PREVIEW`/`TESTE`, em todos os templates e statuses.
- `generate_clean_draft_evidence_test.dart` + `generate_contract_clean_evidence_test.dart` (novos): geram PDFs reais de evidência e validam o texto extraído.
- Testes existentes atualizados para o novo comportamento do draft (sem marca).

**Verificação:** `flutter analyze` (0 erros), `flutter test` (suíte de produto **4.826** passando), `flutter build macos --debug` ✅. Evidências visuais em `build/evidence_pdfs/`.

**Histórico completo:** `docs/tasks/CORRECAO-PDF-RASCUNHO.md`.

**Commit:** `CORREÇÃO_PDF` — *este commit*.

---

## FASE MASTER — Contratos & Assinaturas (PDF Premium + cláusulas + modelos)

**Branch:** `recovery/eventpro-congelado-aprovado`

**Status:** módulo **fechado pelo PO** — PDF Premium de 4 páginas **APROVADO ✅**.

**Objetivo:** consolidar a fase MASTER do módulo Contratos — Biblioteca de Cláusulas (16), Modelos Premium (6), cópia automática de cláusulas ao contrato, editor, pré-visualização e **PDF Premium de 4 páginas** com numeração dinâmica — mantendo `ContractClauses` como fonte única de verdade.

### Etapas

| Etapa | Descrição | Status |
|-------|-----------|--------|
| Cláusulas do contrato + Biblioteca | Schema v16→v17 (`contract_clause_library` + `contract_clauses`) | ✅ Concluído |
| Biblioteca enriquecida | Schema v17→v18 (`applicability` + `summary`) | ✅ Concluído |
| Modelos Premium | Schema v18→v19 (`category`/`sortOrder` + `contract_template_clauses`) | ✅ Concluído |
| Fluxo Master | Cópia automática sem duplicação; resolver como fonte única | ✅ Concluído |
| Editor + Detalhe inteligente | Edição/reordenação de cláusulas; ações por estado | ✅ Concluído |
| PDF Premium | 4 páginas; numeração dinâmica; QR de validação | ✅ Concluído |
| Correção de numeração | Remoção da cláusula fixa; `_clauseOrdinal` | ✅ Concluído |
| Refinamento visual pág. 4 | Disposições → Observações → Assinaturas → Validação → QR | ✅ Concluído |
| Review Pack final | Documentação + evidências + verificação completa | ✅ Concluído |

**Histórico completo:** `docs/tasks/TASK-031-MASTER.md`. Regras: `docs/business-rules/contracts.md`.

**Verificação final:** `flutter analyze` (0 erros; warnings/infos pré-existentes), `flutter test` (**4010** testes passando), `flutter build macos --release` ✅.

---

## TASK-033 — Dados do Evento: `honoreeName` no orçamento e snapshot congelado no contrato

**Branch:** `recovery/eventpro-congelado-aprovado`

**Objetivo:** persistir o **nome do homenageado** (`honoreeName`) no orçamento e **congelá-lo no contrato** via `ContractEventSnapshot`, de modo que o PDF de um contrato já criado **nunca** mude por causa de uma correção posterior no orçamento — e permitir que orçamentos **aprovados** corrijam dados cadastrais do evento sem perder a aprovação comercial.

**Regras:** `docs/business-rules/quotes.md` (Revisão de dados do evento) · `docs/business-rules/contracts.md` (snapshot congelado).

### Checkpoints

| CP | Descrição | Commit | Status |
|----|-----------|--------|--------|
| A | Schema: `honoreeName` em `QuoteEventSnapshots` + tabela `ContractEventSnapshots` + migração v32→v33 com backfill | *(pendente)* | ✅ Concluído |
| B | Camada Dart do snapshot: modelo, mapper, DAO/repositório, providers, hidratação no formulário | *(pendente)* | ✅ Concluído |
| C | Congelamento: `ContractEventSnapshot` criado atomicamente com o contrato | *(pendente)* | ✅ Concluído |
| D1 | Domínio da revisão pós-aprovação: `eventDataChanged`, allowlist, before/after | *(pendente)* | ✅ Concluído |
| D2 | UI do modo revisão em `/quotes/:id/edit` | *(pendente)* | ✅ Concluído |
| E | PDF do contrato lendo o `ContractEventSnapshot` + `ANIVERSARIANTE` + `{{aniversariante}}` | *(pendente)* | ✅ Concluído |
| F | Testes completos e homologação (este registro) | *(pendente)* | ✅ Concluído |
| G | Validação final e Review Pack | *(pendente)* | ⏳ Pendente |

**TASK-033 implementada até CP-F.** Commits aguardam aprovação do PO/CTO.

**Estado do banco real (Beta) — verificado em 23/09/2026:** migração **v32→v33 já aplicada**, precedida do backup `eventpro_beta_v32_pre_v33_event_snapshot_20260923_085421.sqlite`. Backfill confirmado nos 3 contratos existentes (`CTR-2026-0001/0002/0003`): `contract_event_snapshots` criado com `frozen_at` = `generated_at`, e `honoree_name` `NULL` (esperado — os orçamentos de origem nunca tiveram o campo).

### Decisões arquiteturais

- **Escopo do snapshot:** apenas **dados do evento** (nome, tipo, data, horários, local, endereço, convidados, `honoreeName`). Itens, valores e demais dados comerciais permanecem fora — não houve `ContractSnapshot` integral.
- **Cardinalidade:** `ContractEventSnapshot` é **1:1** com o contrato.
- **Momento do congelamento:** na **criação do contrato** — não na geração do PDF nem no envio. A criação é **atômica**: falha ao gravar o snapshot não deixa contrato parcialmente criado.
- **Consequência intencional:** correção posterior de dados do evento no orçamento **não** acompanha o contrato. Nenhum mecanismo de sincronização foi implementado.
- **`frozenAt`:** `contracts.generatedAt`, com fallback para `createdAt`.
- **`honoreeName` é genérico:** a seção continua sendo "Dados do Evento" para acomodar debutante, formando, noivos, empresa, turma etc. sem remodelagem. Nenhum campo específico adicional foi criado.
- **Data e horário permanecem bloqueados** na revisão: são dados temporais (agenda, disponibilidade, lotes), não cadastrais.
- **`revision` não incrementa** na correção cadastral — não é nova versão comercial.
- **Placeholder `{{aniversariante}}` é aditivo:** resolve apenas quando a cláusula o utiliza explicitamente; nenhuma cláusula existente foi alterada.

### CP-F — concluído (testes completos)

**Escopo entregue:** auditoria dos 12 casos obrigatórios do plano, fechamento das lacunas de cobertura e homologação da suíte.

| Caso do plano | Situação |
|---|---|
| 1. `honoreeName` em orçamento **RASCUNHO** | **Adicionado** — `quote_event_revision_mode_test.dart` (grupo "rascunho — edição normal do homenageado") |
| 2. Persistência e hidratação do campo | Coberto |
| 3. Edição de `honoreeName` em orçamento **APROVADO** | Coberto |
| 4. Registro de `eventDataChanged` | Coberto |
| 5. `revision` **NÃO** incrementa | Coberto |
| 6. `approved` permanece aprovado | Coberto |
| 7. Campos comerciais continuam bloqueados | Coberto — `quotes_notifier_test.dart` (não alterado de propósito) |
| 8. Criação de `ContractEventSnapshot` | Coberto |
| 9. Backfill dos contratos existentes | Coberto |
| 10. PDF lê o snapshot, não o orçamento vivo | Coberto |
| 11. Placeholder `{{aniversariante}}` | **Adicionado** — `contract_pdf_placeholder_resolver_test.dart` |
| 12. Contrato existente continua gerando PDF | Coberto |

**Nota sobre o caso 1:** o caso de rascunho foi adicionado em `quote_event_revision_mode_test.dart` — o mesmo harness que já sobe a rota e prova o gate do modo revisão — em vez de criar um `new_quote_screen_test.dart`. Reaproveitar o harness mantém os dois modos de edição medidos contra a mesma massa de teste, o que é justamente o que valida o gate.

**Nota sobre o caso 11:** os testes foram adicionados em `contract_pdf_placeholder_resolver_test.dart` (arquivo previsto no plano); a cobertura de integração snapshot→PDF em `contract_pdf_event_snapshot_test.dart` foi mantida.

**Nota sobre o caso 7:** `quotes_notifier_test.dart` **não** foi alterado. O teste existente já prova o bloqueio comercial no domínio, e a cobertura de UI (`blocos comerciais não são renderizados como campos`) já vive em `quote_event_revision_mode_test.dart`.

**Doc atualizada:** `docs/business-rules/quotes.md` — seção *Revisão de dados do evento (TASK-033)*, allowlist, bloqueios, imutabilidade comercial e o isolamento do contrato.

### CP-G — pendente

Validação final e Review Pack da task.

**Estado do banco real já observado (23/09/2026):** migração v33 e backfill dos 3 contratos existentes **aplicados** (backup prévio registrado). O que resta para o CP-G é a validação formal e a decisão de `db push` / Review Pack — **requer aprovação explícita do PO/CTO**.

### Não implementado (fora de escopo)

- Sincronização de contrato existente após revisão do orçamento.
- Revisão de data/horário do evento.
- `ContractSnapshot` integral (dados comerciais congelados).
- Renomeação de campos específicos por tipo de evento.

---

## TASK-032 — Faturamento & Documentos Fiscais

**Branch:** `cursor/task-032-faturamento`

**Objetivo:** Criar o módulo Faturamento & Documentos Fiscais — faturas (`Invoice`) e itens (`InvoiceItem`) vinculados a orçamentos, UI de gestão, integração com dashboard/orçamento, resumo financeiro derivado e fluxo interno de status — sem PDF, NF-e/NFS-e, boleto, PIX, bancos ou conciliação.

### Checkpoints

| CP | Descrição | Commit | Status |
|----|-----------|--------|--------|
| A | Fundação do domínio (entidades, enums, validadores, contratos) | *(pendente)* | ✅ Concluído |
| B | Persistência Drift — invoices/items, migração v11→v12 | *(pendente)* | ✅ Concluído |
| C | Casos de uso — InvoiceService | *(pendente)* | ✅ Concluído |
| D | QuoteInvoiceSummary + QuoteInvoiceService | *(pendente)* | ✅ Concluído |
| Gate | Numeração, totais, matriz única, finance desacoplado | *(pendente)* | ✅ Concluído |
| E | UI, providers, dashboard e seção em orçamentos | *(pendente)* | ✅ Concluído |
| F | Fluxo de faturamento (workflow + summary + providers) | *(pendente)* | ✅ Concluído |
| G | Documentação final — `docs/tasks/TASK-032.md`, `docs/business-rules/billing.md`, revisão de `ARCHITECTURE.md` | *(pendente)* | ✅ Concluído |

**TASK-032 implementada.** Histórico completo consolidado em `docs/tasks/TASK-032.md`. Commits aguardam aprovação do PO/CTO.

### CP-A — concluído

**Escopo entregue:** domínio `Invoice` / `InvoiceItem` / status / type, validators, contratos de repositório — sem Drift/UI.

**Verificação:** testes do Bloco 1 acumulados até o gate (ver CP-G/docs).

### CP-B — concluído

**Escopo entregue:** tabelas `invoices` / `invoice_items`; schema **11→12**; FK quote RESTRICT; items CASCADE; legacy v11.

### CP-C — concluído

**Escopo entregue:** `InvoiceService` (numeração `INV-YYYY-####`, totais, transições via `InvoiceStatusTransitions`).

### CP-D — concluído

**Escopo entregue:** `QuoteInvoiceSummary` / `QuoteInvoiceService` (gerar/status/pagar/cancelar) — sem UI.

### Gate arquitetural — concluído

**Escopo entregue:** numeração omitível; totais no serviço + rollback; matriz única; `InvoiceFinancialSummary` desacoplado do Financeiro.

**Verificação:** `flutter test` com **1577** testes passando.

### CP-E — concluído

**Escopo entregue:**

- Providers Riverpod, telas de faturamento, associação a orçamentos
- Módulo e resumo no Dashboard; filtros por status/tipo/número
- Schema inalterado (permanece v12); UI sem cálculo/transição local

**Verificação:** `flutter test` com **1592** testes passando.

**Fora de escopo do CP-E (mantido):** PDF, NF-e, workflow dedicado (CP-F).

### CP-F — concluído

**Escopo entregue:**

- `InvoiceWorkflowService` / `InvoiceWorkflowSummary` + providers
- Consulta `InvoiceStatusTransitions` (sem segunda matriz)
- Happy path e bloqueios (cancelar/pagar/regressão/repetição)
- Sem PDF, NF-e, boleto, PIX, banco; sem schema novo

**Verificação:** `flutter test` com **1601** testes passando.

**Fora de escopo do CP-F (mantido):** emissão fiscal real, PDF, meios de pagamento externos.

### CP-G — concluído

**Escopo entregue:**

- `docs/tasks/TASK-032.md` e `docs/business-rules/billing.md` criados
- `ARCHITECTURE.md`, `PROJECT.md`, este documento e `docs/roadmap.md` atualizados
- Nenhuma alteração em `lib/`, `test/`, schema, providers ou UI — checkpoint exclusivamente documental

**Verificação:** `flutter analyze` e `flutter test` com **1601** testes passando (suíte inalterada).

**Commit:** *(pendente de aprovação/commit)*

---

## TASK-031 — Contratos & Assinaturas

**Branch:** `cursor/task-031-contratos`

**Status:** implementada (MVP) + **fase MASTER concluída** (PDF Premium aprovado pelo PO).

- MVP: histórico completo em `docs/tasks/TASK-031.md`.
- **Fase MASTER** (biblioteca de cláusulas, modelos Premium, cópia automática, editor, pré-visualização, PDF Premium de 4 páginas): `docs/tasks/TASK-031-MASTER.md`.
- Regras: `docs/business-rules/contracts.md`.

---

## TASK-030 — Logística & Transporte

**Branch:** `cursor/task-030-logistica`

**Objetivo:** Criar o módulo Logística & Transporte — frota (tipos e veículos), vínculo planejado com orçamentos (`quote_vehicles`), UI de gestão e disponibilidade logística calculada dinamicamente — sem GPS/rotas, sem alterar `VehicleStatus` automaticamente e sem persistir disponibilidade.

### Checkpoints

| CP | Descrição | Commit | Status |
|----|-----------|--------|--------|
| A | Fundação do domínio (entidades, enums, validadores, contratos) | *(pendente)* | ✅ Concluído |
| B | Persistência Drift — tipos/veículos, migração v8→v9 | *(pendente)* | ✅ Concluído |
| C | Casos de uso — VehicleService / VehicleTypeService | *(pendente)* | ✅ Concluído |
| D | QuoteVehicle + serviço + migração v9→v10 | *(pendente)* | ✅ Concluído |
| E | UI, providers, dashboard e seção em orçamentos | *(pendente)* | ✅ Concluído |
| F | Disponibilidade logística dinâmica (calculator + service + providers) | *(pendente)* | ✅ Concluído |
| G | Documentação final — `docs/tasks/TASK-030.md`, `docs/business-rules/logistics.md`, revisão de `ARCHITECTURE.md` | *(pendente)* | ✅ Concluído |

**TASK-030 implementada.** Histórico completo consolidado em `docs/tasks/TASK-030.md`. Commits aguardam aprovação do PO/CTO.

### CP-A — concluído

**Escopo entregue:**

- `Vehicle`, `VehicleType`, `VehicleStatus`, validators, contratos de repositório
- Sem Drift, providers ou UI

**Verificação:** `flutter analyze` (infos pré-existentes); `flutter test` com 1412 testes passando.

**Fora de escopo do CP-A (mantido):** persistência, providers, telas, QuoteVehicle, disponibilidade.

### CP-B — concluído

**Escopo entregue:**

- Tabelas `vehicle_types` e `vehicles`; DAOs; mappers; `Drift*Repository`
- `schemaVersion` 8→9; migração real testada

**Verificação:** `flutter test` com 1418 testes passando.

**Fora de escopo do CP-B (mantido):** providers, telas, QuoteVehicle, disponibilidade.

### CP-C — concluído

**Escopo entregue:**

- `VehicleService` / `VehicleTypeService` com result objects
- Placa normalizada e única; tipo ativo; exclusão de tipo bloqueada se em uso
- Schema, providers e UI inalterados

**Verificação:** `flutter test` com 1433 testes passando.

**Fora de escopo do CP-C (mantido):** providers, telas, schema, QuoteVehicle, disponibilidade.

### CP-D — concluído

**Escopo entregue:**

- `QuoteVehicle` / `QuoteVehicleSummary` / `QuoteVehicleService`
- Tabela `quote_vehicles` (schema 9→10); FKs CASCADE/RESTRICT
- Sem disponibilidade, sem GPS, sem alteração de `VehicleStatus`

**Verificação:** `flutter test` com 1439 testes passando.

**Fora de escopo do CP-D (mantido):** providers, UI, cálculo de disponibilidade.

### CP-E — concluído

**Escopo entregue:**

- Providers Riverpod, telas Logística/tipos/formulário/detalhe, associação a orçamentos
- Módulo e resumo no Dashboard; filtros por tipo/status/placa
- Schema inalterado (permanece v10)

**Verificação:** `flutter test` com 1450 testes passando.

**Fora de escopo do CP-E (mantido):** disponibilidade temporal, GPS, rotas.

### CP-F — concluído

**Escopo entregue:**

- `VehicleAvailabilityCalculator` / `VehicleAvailabilityService` + modelos de conflito/resumo/plano
- Providers de disponibilidade; sem persistir estado derivado; sem UI dedicada de conflitos neste CP

**Verificação:** `flutter test` com 1468 testes passando.

**Fora de escopo do CP-F (mantido):** UI de conflitos, GPS, schema.

### CP-G — concluído

**Escopo entregue:**

- `docs/tasks/TASK-030.md` e `docs/business-rules/logistics.md` criados
- `ARCHITECTURE.md`, `PROJECT.md`, este documento e `docs/roadmap.md` atualizados
- Nenhuma alteração em `lib/`, `test/`, schema, providers ou UI — checkpoint exclusivamente documental

**Verificação:** `flutter analyze` e `flutter test` com 1468 testes passando (suíte inalterada).

**Commit:** *(pendente de aprovação/commit)*

---

## TASK-029 — Equipe & Escalas

**Branch:** `cursor/task-029-equipe`

**Objetivo:** Criar o módulo Equipe & Escalas — roster operacional (funções e colaboradores), vínculo planejado com orçamentos (`quote_team_members`), UI de gestão e disponibilidade calculada dinamicamente — sem check-in/out, sem folha, sem alterar `TeamMemberStatus` automaticamente e sem agenda visual.

### Checkpoints

| CP | Descrição | Commit | Status |
|----|-----------|--------|--------|
| A | Fundação do domínio (entidades, enums, validadores, contratos) | `d3af1ba` | ✅ Concluído |
| B | Persistência Drift — roles/membros, migração v6→v7 | `28dccef` | ✅ Concluído |
| C | Casos de uso — TeamMemberService / TeamRoleService | `b7cee40` | ✅ Concluído |
| D | QuoteTeamMember + serviço + migração v7→v8 | `a1e16fd` | ✅ Concluído |
| E | UI, providers, dashboard e seção em orçamentos | `c80349c` | ✅ Concluído |
| F | Disponibilidade dinâmica (calculator + service + providers) | `564d196` | ✅ Concluído |
| G | Documentação final — `docs/tasks/TASK-029.md`, `docs/business-rules/team.md`, revisão de `ARCHITECTURE.md` | *(pendente de commit)* | ✅ Concluído |

**TASK-029 encerrada.** Histórico completo consolidado em `docs/tasks/TASK-029.md`.

### CP-A — concluído

**Escopo entregue:**

- `TeamMember`, `TeamRole`, `TeamMemberStatus`, validadores, contratos de repositório
- Sem Drift, providers ou UI

**Verificação:** `flutter analyze` sem apontamentos; `flutter test` com 1298 testes passando.

**Fora de escopo do CP-A (mantido):** persistência, providers, telas, QuoteTeam, disponibilidade.

**Commit:** `d3af1ba` — `feat(team): create team members and roles domain foundation`

### CP-B — concluído

**Escopo entregue:**

- Tabelas `team_roles` e `team_members`; DAOs; mappers; `Drift*Repository`
- `schemaVersion` 6→7; migração real testada

**Verificação:** `flutter analyze` sem apontamentos; `flutter test` com 1309 testes passando.

**Fora de escopo do CP-B (mantido):** providers, telas, QuoteTeam, disponibilidade.

**Commit:** `28dccef` — `feat(team): persist team roles and members with Drift schema v7`

### CP-C — concluído

**Escopo entregue:**

- `TeamMemberService` / `TeamRoleService` com result objects
- Regras de função (existe/ativa; nome único; exclusão bloqueada se em uso)
- Schema, providers e UI inalterados

**Verificação:** `flutter analyze` sem erros/warnings; `flutter test` com 1333 testes passando.

**Fora de escopo do CP-C (mantido):** providers, telas, schema, QuoteTeam, disponibilidade.

**Commit:** `b7cee40` — `feat(team): implement team member and role use cases`

### CP-D — concluído

**Escopo entregue:**

- `QuoteTeamMember` / `QuoteTeamSummary` / `QuoteTeamService`
- Tabela `quote_team_members` (schema 7→8); FKs CASCADE/RESTRICT
- Sem disponibilidade, sem check-in, sem alteração de `TeamMemberStatus`

**Verificação:** `flutter analyze` sem erros/warnings; `flutter test` com 1351 testes passando.

**Fora de escopo do CP-D (mantido):** providers, UI, Agenda visual, cálculo de disponibilidade.

**Commit:** `a1e16fd` — `feat(team): link team members to quotes with Drift schema v8`

### CP-E — concluído

**Escopo entregue:**

- Providers Riverpod, telas Equipe/funções/formulário/detalhe, associação a orçamentos
- Módulo no Dashboard; filtros por função/status/nome
- Schema inalterado (permanece v8)

**Verificação:** `flutter analyze` sem erros/warnings; `flutter test` com 1367 testes passando.

**Fora de escopo do CP-E (mantido):** disponibilidade, check-in, Agenda visual, folha.

**Commit:** `c80349c` — `feat(team): add team UI with providers, dashboard and quote section`

### CP-F — concluído

**Escopo entregue:**

- `TeamAvailabilityCalculator` / `TeamAvailabilityService` + modelos de conflito/resumo
- Providers de disponibilidade; sem persistir estado derivado; sem mutar `TeamMemberStatus`

**Verificação:** `flutter analyze` sem erros/warnings; `flutter test` com 1386 testes passando.

**Fora de escopo do CP-F (mantido):** UI dedicada de disponibilidade, check-in, Agenda visual, schema.

**Commit:** `564d196` — `feat(team): compute dynamic team availability from quote schedules`

### CP-G — concluído

**Escopo entregue:**

- `docs/tasks/TASK-029.md` e `docs/business-rules/team.md` criados
- `ARCHITECTURE.md`, `PROJECT.md`, este documento e `docs/roadmap.md` atualizados
- Nenhuma alteração em `lib/`, `test/`, schema, providers ou UI — checkpoint exclusivamente documental

**Verificação:** `flutter analyze` e `flutter test` com 1386 testes passando (suíte inalterada).

**Commit:** *(pendente de commit)*

### TASK-029 — encerrada

Todos os checkpoints (A–G) concluídos. Documento final: `docs/tasks/TASK-029.md`. Encerramento aguardando aprovação do PO/CTO para commit e push; merge na `main` permanece de responsabilidade externa (fluxo de PR), conforme `CLAUDE.md`.

**Último commit de código:** `564d196`

---

## TASK-028 — Estoque & Equipamentos

**Branch:** `cursor/task-028-estoque`

**Objetivo:** Criar o módulo Estoque & Equipamentos — inventário operacional (categorias e equipamentos), vínculo planejado com orçamentos (`quote_equipment`), UI de gestão e disponibilidade calculada dinamicamente — sem reservas efetivas, sem alterar `EquipmentStatus` automaticamente e sem integrar Agenda.

### Checkpoints

| CP | Descrição | Commit | Status |
|----|-----------|--------|--------|
| A | Fundação do domínio (entidades, enums, validadores, contratos) | `0efc7b1` | ✅ Concluído |
| B | Persistência Drift — categorias/equipamentos, migração v4→v5 | `5f22264` | ✅ Concluído |
| C | Casos de uso — EquipmentService / EquipmentCategoryService | `d94aeef` | ✅ Concluído |
| D | QuoteEquipment + serviço + migração v5→v6 | `76a14ba` | ✅ Concluído |
| E | UI, providers, filtros e associação a orçamentos | `e4328f8` | ✅ Concluído |
| F | Disponibilidade dinâmica (calculator + service + providers) | `cebe010` | ✅ Concluído |
| G | Documentação final — `docs/tasks/TASK-028.md`, `docs/business-rules/equipment.md`, revisão de `ARCHITECTURE.md` | *(pendente de commit)* | ✅ Concluído |

**TASK-028 encerrada.** Histórico completo consolidado em `docs/tasks/TASK-028.md`.

### CP-A — concluído

**Escopo entregue:**

- `Equipment`, `EquipmentCategory`, `EquipmentStatus`, validadores, contratos de repositório
- Sem Drift, providers ou UI

**Verificação:** `flutter analyze` sem apontamentos; `flutter test` com 1188 testes passando.

**Fora de escopo do CP-A (mantido):** persistência, providers, telas, QuoteEquipment, disponibilidade.

**Commit:** `0efc7b1` — `feat(equipment): create inventory equipment domain foundation`

### CP-B — concluído

**Escopo entregue:**

- Tabelas `equipment_categories` e `equipment`; DAOs; mappers; `Drift*Repository`
- `schemaVersion` 4→5; migração real testada

**Verificação:** `flutter analyze` sem apontamentos; `flutter test` com 1202 testes passando.

**Fora de escopo do CP-B (mantido):** providers, telas, QuoteEquipment, disponibilidade.

**Commit:** `5f22264` — `feat(equipment): persist equipment categories and items with Drift`

### CP-C — concluído

**Escopo entregue:**

- `EquipmentService` / `EquipmentCategoryService` com result objects
- Regras de categoria (existe/ativa; exclusão bloqueada se em uso)
- Schema, providers e UI inalterados

**Verificação:** `flutter analyze` sem erros/warnings; `flutter test` com 1224 testes passando.

**Fora de escopo do CP-C (mantido):** providers, telas, schema, QuoteEquipment, disponibilidade.

**Commit:** `d94aeef` — `feat(equipment): implement equipment and category use cases`

### CP-D — concluído

**Escopo entregue:**

- `QuoteEquipment` / `QuoteEquipmentSummary` / `QuoteEquipmentService`
- Tabela `quote_equipment` (schema 5→6); FKs CASCADE/RESTRICT
- Sem disponibilidade, sem reserva, sem alteração de `EquipmentStatus`

**Verificação:** `flutter analyze` sem erros/warnings; `flutter test` com 1241 testes passando.

**Fora de escopo do CP-D (mantido):** providers, UI, Agenda, cálculo de disponibilidade.

**Commit:** `76a14ba` — `feat(equipment): link equipment quantities to quotes without stock reservation`

### CP-E — concluído

**Escopo entregue:**

- Providers Riverpod, telas Estoque/categorias/formulário/detalhe, associação a orçamentos
- Módulo no Dashboard; filtros por categoria/status/nome
- Schema inalterado (permanece v6)

**Verificação:** `flutter analyze` sem erros/warnings; `flutter test` com 1259 testes passando.

**Fora de escopo do CP-E (mantido):** disponibilidade, reservas, Agenda, gráficos.

**Commit:** `e4328f8` — `feat(equipment): add inventory UI with providers and quote association`

### CP-F — concluído

**Escopo entregue:**

- `EquipmentAvailabilityCalculator` / `EquipmentAvailabilityService` + modelos de conflito/resumo
- Providers de disponibilidade; sem persistir quantidades derivadas; sem UI neste CP

**Verificação:** `flutter analyze` sem erros/warnings; `flutter test` com 1275 testes passando.

**Fora de escopo do CP-F (mantido):** UI de disponibilidade, reservas efetivas, Agenda, schema.

**Commit:** `cebe010` — `feat(equipment): compute dynamic quote equipment availability without persistence`

### CP-G — concluído

**Escopo entregue:**

- `docs/tasks/TASK-028.md` e `docs/business-rules/equipment.md` criados
- `ARCHITECTURE.md`, `PROJECT.md`, este documento e `docs/roadmap.md` atualizados
- Nenhuma alteração em `lib/`, `test/`, schema, providers ou UI — checkpoint exclusivamente documental

**Verificação:** `flutter analyze` e `flutter test` com 1275 testes passando (suíte inalterada).

**Commit:** *(pendente de commit)*

### TASK-028 — encerrada

Todos os checkpoints (A–G) concluídos. Documento final: `docs/tasks/TASK-028.md`. Encerramento aguardando aprovação do PO/CTO para commit e push; merge na `main` permanece de responsabilidade externa (fluxo de PR), conforme `CLAUDE.md`.

**Último commit de código:** `cebe010`

---

## TASK-027 — Financeiro

**Branch:** `cursor/task-027-financeiro`

**Objetivo:** Criar o módulo Financeiro — categorias e lançamentos de receita/despesa persistidos localmente, regras de negócio testáveis, vínculo opcional com `Quote.id`, resumo global, filtros e relatórios por período — sem gráficos, sem exportações e sem alterar Agenda nem Orçamentos.

### Checkpoints

| CP | Descrição | Commit | Status |
|----|-----------|--------|--------|
| A | Fundação do domínio (entidades, enums, validadores, contratos) | `da2867f` | ✅ Concluído |
| B | Persistência Drift — tabelas, DAOs, mappers, migração v2→v3 | `0ac8239` | ✅ Concluído |
| C | Casos de uso — categorias, lançamentos, status × paidAt | `839afae` | ✅ Concluído |
| D | Vínculo `quoteId` + resumo por orçamento (schema v3→v4) | `cb72215` | ✅ Concluído |
| E | UI, providers, resumo global e filtros | `0923014` | ✅ Concluído |
| F | Relatórios por período (reuso de filtros/calculadoras) | `936e952` | ✅ Concluído |
| G | Documentação final — `docs/tasks/TASK-027.md`, `docs/business-rules/financial.md`, revisão de `ARCHITECTURE.md` | *(pendente de commit)* | ✅ Concluído |

**TASK-027 encerrada.** Histórico completo consolidado em `docs/tasks/TASK-027.md`.

### CP-A — concluído

**Escopo entregue:**

- `FinancialEntry` (entidade única) + `FinancialFlowKind` (`income`/`expense`) + `FinancialEntryStatus` (`pending`/`paid`)
- `FinancialCategory`, validadores de campos, contratos abstratos de repositório
- Sem Drift, providers ou UI

**Verificação:** `flutter analyze` sem apontamentos; `flutter test` com 1048 testes passando.

**Fora de escopo do CP-A (mantido):** persistência, providers, telas, integração Agenda/Orçamentos.

**Commit:** `da2867f` — `feat(financial): create financial domain foundation`

### CP-B — concluído

**Escopo entregue:**

- Tabelas `financial_categories` e `financial_entries`; DAOs; mappers; `Drift*Repository`
- `schemaVersion` 2→3; migração real testada (v2→v3 e salto v1→v3)

**Verificação:** `flutter analyze` sem apontamentos; `flutter test` com 1071 testes passando.

**Fora de escopo do CP-B (mantido):** providers, telas, regras de negócio além da persistência, integração com Orçamentos.

**Commit:** `0ac8239` — `feat(financial): persist financial categories and entries with Drift`

### CP-C — concluído

**Escopo entregue:**

- `FinancialEntryService` / `FinancialCategoryService` com result objects
- Regras de categoria (existe/ativa/kind) e status × `paidAt` com relógio injetável
- Schema, providers e UI inalterados

**Verificação:** `flutter analyze` sem erros/warnings; `flutter test` com 1100 testes passando.

**Fora de escopo do CP-C (mantido):** providers, telas, schema, dashboard/relatórios, integração Agenda/Orçamentos.

**Commit:** `839afae` — `feat(financial): implement financial entry and category use cases`

### CP-D — concluído

**Escopo entregue:**

- Coluna opcional `quote_id` (schema 3→4); FK `SET NULL`; `listByQuoteId`
- `FinancialEventSummaryCalculator` / `FinancialEventSummaryService` (receita, despesa, lucro)

**Verificação:** `flutter analyze` sem erros/warnings; `flutter test` com 1123 testes passando.

**Fora de escopo do CP-D (mantido):** providers, telas, alteração de regras de Agenda/Orçamentos.

**Commit:** `cb72215` — `feat(financial): link entries to quotes and compute event summaries`

### CP-E — concluído

**Escopo entregue:**

- Providers Riverpod, telas Financeiro/categorias/formulário/detalhe, módulo no Dashboard
- Resumo global (`FinancialGlobalSummaryCalculator`) e filtros de lista
- Schema inalterado (permanece v4)

**Verificação:** `flutter analyze` sem erros/warnings; `flutter test` com 1146 testes passando.

**Fora de escopo do CP-E (mantido):** gráficos, exportações, relatórios por período (CP-F), schema.

**Commit:** `0923014` — `feat(financial): add financial module UI with summary and filters`

### CP-F — concluído

**Escopo entregue:**

- Relatórios: mês atual, ano atual, período personalizado
- Indicadores, categorias ordenadas, evolução mensal tabular
- Reuso integral de `FinancialEntryFilter` + `FinancialGlobalSummaryCalculator`
- `FinancialReportPanel` na tela Financeiro

**Verificação:** `flutter analyze` sem erros/warnings; `flutter test` com 1163 testes passando.

**Fora de escopo do CP-F (mantido):** gráficos, PDF/Excel/CSV, schema/migração, Agenda/Orçamentos, documentação.

**Commit:** `936e952` — `feat(financial): add period reports reusing existing summary calculators`

### CP-G — concluído

**Escopo entregue:**

- `docs/tasks/TASK-027.md` e `docs/business-rules/financial.md` criados
- `ARCHITECTURE.md`, `PROJECT.md`, este documento e `docs/roadmap.md` atualizados
- Nenhuma alteração em `lib/`, `test/`, schema, providers ou UI — checkpoint exclusivamente documental

**Verificação:** `flutter analyze` e `flutter test` com 1163 testes passando (suíte inalterada).

**Commit:** *(pendente de commit)*

### TASK-027 — encerrada

Todos os checkpoints (A–G) concluídos. Documento final: `docs/tasks/TASK-027.md`. Encerramento aguardando aprovação do PO/CTO para commit e push; merge na `main` permanece de responsabilidade externa (fluxo de PR), conforme `CLAUDE.md`.

**Último commit de código:** `936e952`

---

## TASK-026 — Agenda Inteligente e Análise de Disponibilidade

**Branch:** `cursor/task-026-agenda-inteligente`

**Objetivo:** Permitir que o usuário pergunte, em português simples, sobre a disponibilidade da Agenda e receba uma resposta textual determinística — sem IA/LLM, sem rede, sem persistência nova. Toda a interpretação, análise e resposta são construídas por regras deterministas em Dart puro, operando exclusivamente sobre `AgendaOccupancy` (já existente, TASK-025 CP-C).

### Checkpoints

| CP | Descrição | Commit | Status |
|----|-----------|--------|--------|
| A | Motor puro de análise de disponibilidade (`AgendaAvailabilityAnalyzer`) | `f058d00` | ✅ Concluído |
| B | Serviço de consulta por dia/intervalo/semana/mês (`AgendaAvailabilityQueryService`) | `fe0129f` | ✅ Concluído |
| C | Interpretação determinística de frases em português (`AgendaAvailabilityRequestParser`) | `49b4c66` | ✅ Concluído |
| D | Resposta textual determinística (`AgendaAvailabilityResponseFormatter`/`AgendaAvailabilityAssistantService`) | `52f3a2e` | ✅ Concluído |
| E | Integração com a interface da Agenda (`AgendaAvailabilityQueryCard`) | `bffb6db` | ✅ Concluído |
| F | Hardening — testes ponta a ponta, virada de mês/ano, meia-noite, ausência de efeitos colaterais | `fd73d84` | ✅ Concluído |
| G | Documentação final — `docs/tasks/TASK-026.md`, `docs/business-rules/agenda-inteligente.md`, revisão de `ARCHITECTURE.md` | *(pendente de commit)* | ✅ Concluído |

**TASK-026 encerrada.** Histórico completo consolidado em `docs/tasks/TASK-026.md`.

### CP-A — concluído

**Escopo entregue:**

- `AgendaAvailabilityAnalyzer`: motor puro, analisa `List<AgendaOccupancy>` contra um dia/intervalo e classifica `free`/`partial`/`busy`, com intervalos livres e conflitos
- `AgendaAvailabilityResult`, `AgendaAvailabilityStatus`, `AgendaFreeInterval`, `AgendaOccupancyConflict` — novos modelos, sem persistência
- Regra de bordas (intervalos que se tocam não geram falso conflito) e recorte correto de eventos que atravessam a meia-noite

**Verificação:** `flutter analyze` sem apontamentos; `flutter test` com 924 testes passando.

**Fora de escopo do CP-A (mantido):** consultas de múltiplos dias, interpretação de linguagem natural, resposta textual, UI.

**Commit:** `f058d00` — `feat(agenda): analyze agenda availability`

### CP-B — concluído

**Escopo entregue:**

- `AgendaQuery`: consulta estruturada resolvida em intervalo de datas civis (`day`, `dateRange`, `week`, `month`)
- `AgendaAvailabilityQueryService`: itera os dias da `AgendaQuery`, chama o Analyzer por dia e agrega — nenhuma regra de disponibilidade é reimplementada
- `AgendaDailyAvailability`, `AgendaAvailabilitySummary`, `AgendaQueryResult`; conflitos agregados deduplicados por par

**Verificação:** `flutter analyze` sem apontamentos; `flutter test` com 941 testes passando.

**Fora de escopo do CP-B (mantido):** interpretação de linguagem natural, resposta textual, UI, IA/LLM.

**Commit:** `fe0129f` — `feat(agenda): query agenda availability by day, range, week and month`

### CP-C — concluído

**Escopo entregue:**

- `AgendaAvailabilityRequestParser`: interpretador baseado em regras (regex/palavras-chave), sem LLM/rede; converte frase em português em `AgendaAvailabilityRequest` ou erro estruturado
- `AgendaAvailabilityIntent`, `AgendaAvailabilityParseResult`/`AgendaAvailabilityParseError` (`ambiguous`/`unsupported`)
- Suporta hoje/amanhã/dia da semana/data explícita/intervalo de datas/semana atual-próxima/mês atual-nomeado/intervalo de horário; relógio injetável para determinismo em teste
- Decisão de design aprovada: mês nomeado sem ano resolve sempre para o ano do relógio injetado

**Verificação:** `flutter analyze` sem apontamentos; `flutter test` com 965 testes passando.

**Fora de escopo do CP-C (mantido):** resposta textual, UI, IA/LLM, voz, chat.

**Commit:** `49b4c66` — `feat(agenda): parse structured availability requests`

### CP-D — concluído

**Escopo entregue:**

- `AgendaAvailabilityResponseFormatter`: converte resultados já computados em texto PT-BR determinístico — nenhuma regra de disponibilidade recalculada
- `AgendaAvailabilityResponse`/`AgendaAvailabilityResponseKind` (`success`/`ambiguous`/`unsupported`)
- `AgendaAvailabilityAssistantService`: orquestra parser → analyzer/query service → formatter em um único método `ask({phrase, occupancies})`
- Singular/plural, datas/horários formatados, rótulos de período contextuais; erros nunca expõem dado real de disponibilidade

**Verificação:** `flutter analyze` sem apontamentos; `flutter test` com 994 testes passando.

**Fora de escopo do CP-D (mantido):** UI, IA/LLM, rede, Riverpod, SQLite, chat.

**Commit:** `52f3a2e` — `feat(agenda): generate deterministic availability responses`

### CP-E — concluído

**Escopo entregue:**

- `AgendaAvailabilityQueryCard`: campo de pergunta, botão "Consultar" e resposta textual, inserido no topo do corpo da `AgendaScreen`, acima da lista/estado vazio existente
- Reaproveita `agendaBlockClockProvider` já existente — nenhum provider novo criado; recebe `AgendaOccupancy` já computada, sem leitura/duplicação adicional
- Proteção contra duplo clique (`await Future<void>.delayed(Duration.zero)` + guard `_isQuerying`); resposta limpa ao alterar a pergunta
- Ajuste necessário em teste pré-existente (`ensureVisible` antes do tap no botão "Novo bloqueio", que ficou fora da viewport após o novo card)

**Verificação:** `flutter analyze` sem apontamentos; `flutter test` com 1002 testes passando.

**Fora de escopo do CP-E (mantido):** IA/LLM, rede, persistência nova, schema, DAO, repository, bootstrap.

**Commit:** `bffb6db` — `feat(agenda): add intelligent availability queries to agenda`

### CP-F — concluído

**Escopo entregue:**

- Revisão do fluxo completo (frase → parser → analyzer/query service → formatter → assistant service → UI) — nenhum defeito real encontrado, nenhuma alteração em `lib/`
- 11 testes de integração ponta a ponta (`agenda_availability_end_to_end_test.dart`): relógio injetável, virada de ano/mês, meia-noite, conflito singular/plural, determinismo, imutabilidade da lista de ocupações
- 3 testes de hardening de widget: sem leitura/escrita adicional no repositório, sem alteração do estado hidratado, acessibilidade básica do campo/botão/resposta

**Verificação:** `flutter analyze` sem apontamentos; `flutter test` com 1016 testes passando.

**Fora de escopo do CP-F (mantido):** schema, banco, DAO, repository, bootstrap, rotas, regras de negócio já aprovadas, documentação.

**Commit:** `fd73d84` — `test(agenda): harden intelligent availability query pipeline`

### CP-G — concluído

**Escopo entregue:**

- `docs/tasks/TASK-026.md` criado, consolidando os 7 checkpoints (A–G)
- `docs/business-rules/agenda-inteligente.md` criado, documentando o pipeline, as regras `free`/`partial`/`busy`, a interpretação de frases, o relógio injetável e os itens fora de escopo
- `ARCHITECTURE.md` atualizado: seção do pipeline determinístico da Agenda Inteligente, sem novas tabelas/providers de persistência
- `PROJECT.md` e este documento atualizados com o encerramento da TASK-026
- `docs/roadmap.md` atualizado: item promovido parcialmente, com o recorte que permanece futuro
- Nenhuma alteração em `lib/`, `test/`, schema, providers, repositories, DAOs ou UI — checkpoint exclusivamente documental

**Verificação:** `flutter analyze` sem apontamentos; `flutter test` com 1016 testes passando (suíte inalterada).

**Commit:** *(pendente de commit)*

### TASK-026 — encerrada

Todos os checkpoints (A–G) concluídos. Documento final consolidado: `docs/tasks/TASK-026.md`. Encerramento aguardando aprovação do PO/CTO para commit e push; merge na `main` permanece de responsabilidade externa (fluxo de PR), conforme `CLAUDE.md`.

**Último commit:** `fd73d84`

---

## TASK-025 — Agenda

**Branch:** `cursor/task-025-agenda`

**Objetivo:** Criar o módulo de Agenda, combinando propostas e eventos confirmados derivados dos Orçamentos existentes com bloqueios manuais persistidos localmente, sem duplicar dados, preparando a base para futura Agenda Inteligente, Financeiro, Contratos, Equipe, Fornecedores e Evento 360°.

### Checkpoints

| CP | Descrição | Commit | Status |
|----|-----------|--------|--------|
| A | Migração real de schema v1→v2 — tabela `AgendaBlocks`, snapshot do schema legado, teste de migração | `34d1ac8` | ✅ Concluído |
| B | Repository, DAO, Mapper e Notifier — bloqueios manuais persistidos | `ba7bf74` | ✅ Concluído |
| C | Ocupação computada (`AgendaOccupancy`) e detecção de conflitos (`AgendaOverlapChecker`) | `565cfdf` | ✅ Concluído |
| D | Interface e rotas — `AgendaScreen`, formulário de bloqueio, detalhes, módulo no Dashboard | `e821995` | ✅ Concluído |
| E | Bootstrap e hidratação — `AgendaBlocks` no `appBootstrapProvider` | `67583e2` | ✅ Concluído |
| F | Hardening — constraints reais, índices, ordenação, integridade | `0a56c0e` | ✅ Concluído |
| G | Documentação final — `docs/tasks/TASK-025.md`, `docs/business-rules/agenda.md`, revisão de `ARCHITECTURE.md` | *(pendente de commit)* | ✅ Concluído |

**TASK-025 encerrada.** Histórico completo dos checkpoints preservado abaixo e consolidado em `docs/tasks/TASK-025.md`.

### CP-A — concluído

**Escopo entregue:**

- Tabela `AgendaBlocks` (`id`, `title`, `notes?`, `start`, `end`, `createdAt`, `updatedAt`), índices `idx_agenda_blocks_start`/`idx_agenda_blocks_end`
- `schemaVersion` 1 → 2 — primeira migração real do projeto; `onUpgrade` explícito somente para `(from == 1, to >= 2)`, criando apenas `agendaBlocks`
- Snapshot genuíno do schema v1 (`test/core/database/legacy_schema/LegacyAppDatabaseV1`), com `tableName` sobrescrito para bater com os nomes físicos originais
- `test/core/database/agenda_migration_test.dart`: grava banco v1 completo, reabre com `AppDatabase` v2, confirma preservação total dos dados e `PRAGMA integrity_check` ok

**Verificação:** `flutter analyze` sem apontamentos; `flutter test` com 806 testes passando.

**Desvio registrado:** `dart run drift_dev schema dump` incompatível com a versão instalada de `drift_dev`; snapshot v1 construído manualmente, aprovado pelo PO/CTO.

**Fora de escopo do CP-A (mantido):** repository, DAO em uso pela UI, telas, bootstrap, documentação.

**Commit:** `34d1ac8` — `feat(agenda): add AgendaBlocks table with real v1 to v2 migration`

### CP-B — concluído

**Escopo entregue:**

- `AgendaBlocksDao`, `AgendaBlockMapper`, `AgendaBlockRepository`/`DriftAgendaBlockRepository`, `agendaBlockRepositoryProvider`
- `AgendaBlocksNotifier` (`AsyncNotifier`) com `addBlock`/`updateBlock`/`deleteBlock` assíncronos e `hydrate(...)` público
- `AgendaBlockValidator` (título, início e fim obrigatórios; fim posterior ao início)
- `FakeAgendaBlockRepository` e `agendaBlockRepositoryOverrides()`
- Correção de bug real: `AgendaBlocksDao.updateRow` mascarava o retorno booleano do Drift (`.then((_) => true)`); corrigido para propagar o resultado real de `update(...).replace(row)`

**Verificação:** `flutter analyze` sem apontamentos; `flutter test` com 841 testes passando.

**Fora de escopo do CP-B (mantido):** telas, rotas, bootstrap, `agendaOccupancyProvider`, documentação.

**Commit:** `ba7bf74` — `feat(agenda): persist manual agenda blocks`

### CP-C — concluído

**Escopo entregue:**

- `AgendaEventIntervalResolver`: converte `QuoteEventSnapshot` em intervalo `DateTime` local, preservando data civil e horário; fallback `00:00`/`23:59`; virada de dia quando `end <= start`
- `AgendaOccupancy` (nunca persistido): `fromQuote` (status → `proposal`/`confirmed`, ignora `rejected`/`cancelled`) e `fromBlock`
- `AgendaOverlapChecker`: verificador puro (sem Riverpod) de sobreposição "half-open"
- `agendaOccupancyProvider`: `Provider` computado combinando `quotesProvider` + `agendaBlocksProvider`, ordenado por `start`

**Verificação:** `flutter analyze` sem apontamentos; `flutter test` com 871 testes passando.

**Fora de escopo do CP-C (mantido):** telas, rotas, bootstrap, documentação.

**Commit:** `565cfdf` — `feat(agenda): compute agenda occupancy and conflicts`

### CP-D — concluído

**Escopo entregue:**

- `AgendaScreen` (lista, distinção visual Proposta/Confirmado/Bloqueio, loading/vazio/erro, botão "Novo bloqueio")
- `NewAgendaBlockScreen` (criação e edição, `AgendaBlockValidator`, proteção contra duplo clique)
- `AgendaBlockDetailScreen` (editar, excluir com confirmação)
- Rotas `/agenda`, `/agenda/new`, `/agenda/:id`, `/agenda/:id/edit`; módulo Agenda no Dashboard
- Ocupações de orçamento abrem `/quotes/:id` já existente — sem duplicação de dados
- 25 testes de widget novos; correção de regressão em `settings_checkpoint_b_test.dart`/`settings_checkpoint_c_test.dart`

**Verificação:** `flutter analyze` sem apontamentos; `flutter test` com 894 testes passando.

**Fora de escopo do CP-D (mantido):** bootstrap (CP-E), documentação.

**Commit:** `e821995` — `feat(agenda): add agenda user interface`

### CP-E — concluído

**Escopo entregue:**

- `appBootstrapProvider` passa a carregar `AgendaBlockRepository` em paralelo com os demais e hidratar `agendaBlocksProvider` somente após todas as leituras concluírem
- Aguarda `agendaBlocksProvider.future` antes de `hydrate()`, evitando corrida de microtasks entre o `build()` assíncrono do notifier e a hidratação
- Helpers que constroem o `EventProApp` completo atualizados com o override do repositório da Agenda
- Testes novos: bootstrap hidrata os cinco providers; falha no repository da Agenda coloca o bootstrap em erro; retry após falha na Agenda hidrata com sucesso

**Verificação:** `flutter analyze` sem apontamentos; `flutter test` com 896 testes passando.

**Fora de escopo do CP-E (mantido):** UI, rotas, schema, DAO, mapper, repository, documentação.

**Commit:** `67583e2` — `feat(agenda): hydrate agenda blocks on startup`

### CP-F — concluído

**Escopo entregue:**

- Revisão confirmando que a migração v1→v2 e a preservação de dados legados continuam íntegras
- 4 testes novos em `app_database_test.dart`: PK duplicada em `agenda_blocks`; rejeição de `NULL` em colunas obrigatórias via SQL bruto; existência e uso efetivo dos índices (`EXPLAIN QUERY PLAN`); ordenação por `start` no `AgendaBlocksDao`
- Nenhum defeito real encontrado — nenhuma alteração em `lib/`

**Verificação:** `flutter analyze` sem apontamentos; `flutter test` com 900 testes passando.

**Fora de escopo do CP-F (mantido):** UI, rotas, providers, repository, mapper, bootstrap, schema, documentação.

**Commit:** `0a56c0e` — `test(agenda): harden agenda database integrity`

### CP-G — concluído

**Escopo entregue:**

- `docs/tasks/TASK-025.md` criado, consolidando os 7 checkpoints (A–G) com commit, escopo entregue e verificação de cada um, incluindo a seção "Lições Aprendidas"
- `docs/business-rules/agenda.md` criado, documentando `AgendaBlock`, `AgendaOccupancy`, regra de status → ocupação, conversão de horários, conflitos, integração com Orçamentos e itens fora de escopo
- `ARCHITECTURE.md` atualizado: Agenda nas tabelas de Features/Providers/Repositories, `schemaVersion` 2, tabela `agenda_blocks`, Política de Migrações Futuras com a primeira migração real aplicada, fluxo de ocupação computada
- `PROJECT.md` e este documento atualizados com o encerramento da TASK-025
- Nenhuma alteração em `lib/`, `test/`, schema, providers, repositories, DAOs ou UI — checkpoint exclusivamente documental

**Verificação:** `flutter analyze` sem apontamentos; `flutter test` com 900 testes passando (suíte inalterada).

**Commit:** *(pendente de commit)*

### TASK-025 — encerrada

Todos os checkpoints (A–G) concluídos. Documento final consolidado: `docs/tasks/TASK-025.md`. Encerramento aguardando aprovação do PO/CTO para commit e push; merge na `main` permanece de responsabilidade externa (fluxo de PR), conforme `CLAUDE.md`.

**Último commit:** `0a56c0e`

---

## TASK-024 — Persistência local com Drift

**Branch:** `cursor/task-024-local-persistence`

**Objetivo:** Substituir o estado volátil em memória por persistência local SQLite via Drift, mantendo compatibilidade com o comportamento atual da UI e preparando hidratação futura no startup.

### Checkpoints

| CP | Descrição | Commit | Status |
|----|-----------|--------|--------|
| A | Infraestrutura Drift — tabelas, `AppDatabase`, schema v1, FKs, testes de lifecycle | `a5de3a0` | ✅ Concluído |
| B | Clientes — `ClientsDao`, `DriftClientRepository`, mapper, provider async | `c39e65d` | ✅ Concluído |
| C | Settings — `CompanyProfilesDao`, `DriftCompanyProfileRepository`, mapper, save async | `0fc0e89` | ✅ Concluído |
| D | Catálogo e pacotes — DAO, repository, mapper, `CatalogNotifier` async | `c0beb73` | ✅ Concluído |
| E | Orçamentos — grafo completo, sequência de números, `QuotesNotifier` async | `4e4e28a` | ✅ Concluído |
| F | Bootstrap e hidratação — `AppBootstrapProvider`, `hydrate()` nos quatro notifiers, gate na `SplashScreen` | `e424d1f` | ✅ Concluído |
| G | Hardening — política de migrações futuras, testes de integridade e compatibilidade | `c79526d` | ✅ Concluído |
| H | Documentação final — `docs/tasks/TASK-024.md`, revisão de `business-rules/` e `ARCHITECTURE.md` | *(pendente de commit)* | ✅ Concluído |

**TASK-024 encerrada.** Histórico completo dos checkpoints preservado abaixo e consolidado em `docs/tasks/TASK-024.md`.

### CP-D — concluído

**Escopo entregue:**

- `CatalogDao` com transações para itens e componentes de pacote (`insertItemWithComponents`, `updateItemWithComponents`, `deleteById`)
- `CatalogRepository` / `DriftCatalogRepository` registrados via `catalogRepositoryProvider`
- `CatalogItemMapper` (preço em centavos, enums, snapshots de componentes)
- `CatalogNotifier` refatorado para `addItem`/`updateItem`/`deleteItem` assíncronos, delegando à camada de persistência e preservando o padrão de geração de ID na UI (compatível com o fluxo de imagens)
- Telas (`new_catalog_item_screen.dart`, `catalog_item_detail_screen.dart`) e `CatalogItemDeletionCoordinator` ajustados para `await`, com feedback de erro em caso de falha de persistência
- Testes novos: `CatalogItemMapper`, `DriftCatalogRepository` (CRUD, transações, FK cascade/restrict), `CatalogNotifier` (sucesso e falha)
- `FakeCatalogRepository` e `catalogRepositoryOverrides()` propagados a todos os testes que tocam o catálogo (`widget_test.dart`, `quote_e2e_helpers.dart` e specs de catálogo)

**Verificação:** `flutter analyze` sem apontamentos; `flutter test` com 769 testes passando.

**Fora de escopo do CP-D (mantido):**

- Hidratação no startup (CP-F)
- Persistência de orçamentos (CP-E)
- Atualização de `docs/business-rules/catalog.md` (CP-H)
- Migrações de schema

**Commit:** `c0beb73` — `feat(catalog): persist catalog items locally with Drift`

### CP-E — concluído

**Escopo entregue:**

- `QuotesDao` com `insertQuoteGraph`/`updateQuoteGraph` transacionais, cobrindo quote, snapshots (cliente, evento, empresa), itens, componentes de pacote e histórico de status
- Reserva atômica do número sequencial `ORC-AAAA-NNNN` (`QuoteNumberSequences`) dentro da mesma transação de inserção — sequência não avança em caso de falha
- `QuoteMapper` (conversão domínio ↔ Drift, IDs UUID v7 para coleções filhas, datas civis e timestamps)
- `QuoteRepository` / `DriftQuoteRepository` registrados via `quoteRepositoryProvider`; `insert()` retorna `Future<Quote>` com o número definitivo gerado pelo banco
- Estratégia de apagar e reinserir para `QuoteLineItems`, `QuoteLinePackageComponents` e `QuoteStatusHistory` em updates, preservando `id`, `number`, `createdAt` e `companySnapshot` conforme a regra atual
- `QuotesNotifier` refatorado para `addQuote`/`updateQuote`/`transitionStatus` assíncronos, delegando à camada de persistência e retornando `false` para a UI em caso de falha
- Remoção do `QuoteNumberGenerator` (código morto substituído pela sequência persistida no SQLite)
- Telas (`new_quote_screen.dart`, `quote_detail_screen.dart`) ajustadas para `await`, com feedback de erro e rollback de logo copiado em caso de falha de persistência
- Testes novos: `QuoteMapper` (14 testes), `DriftQuoteRepository` (11 testes, incluindo atomicidade da sequência e do grafo)
- `FakeQuoteRepository` e `quoteRepositoryOverrides()` propagados a todos os testes que tocam orçamentos (`widget_test.dart`, `quote_e2e_helpers.dart`, specs de notifier, PDF e catálogo)

**Verificação:** `flutter analyze` sem apontamentos; `flutter test` com 790 testes passando.

**Fora de escopo do CP-E (mantido):**

- Hidratação da lista de orçamentos no startup (CP-F)
- Exclusão de orçamento
- Migrações de schema

**Commit:** `4e4e28a` — `feat(quotes): persist quotes locally with Drift`

### CP-F — concluído

**Escopo entregue:**

- Método público `hydrate(...)` em `ClientsNotifier`, `CompanyProfileNotifier`, `CatalogNotifier` e `QuotesNotifier` — substitui o `state` sem exigir escrita externa
- `AppBootstrapNotifier` / `appBootstrapProvider` (`AsyncNotifier<void>`) — carrega os quatro repositories em paralelo (`Future.wait`) e só hidrata os notifiers após todas as leituras concluírem
- Gate exclusivo na `SplashScreen` (`ConsumerWidget`): estado `loading` desabilita o botão "Entrar", `error` exibe mensagem com ação "Tentar novamente" (`ref.invalidate`), `data` libera o fluxo normal
- `main.dart` e `app_router.dart` mantidos sem alterações
- Helpers de teste (`widget_test.dart`, `settings_checkpoint_b_test.dart`, `settings_checkpoint_c_test.dart`) atualizados com os quatro overrides de repository, necessários porque a splash agora aciona todos eles
- Testes novos: `AppBootstrapProvider` (sucesso, falha, retry) e `hydrate()` unitário nos quatro notifiers
- Última escrita externa em `notifier.state` (em `quote_e2e_helpers.dart`, remanescente do CP-D/E) substituída por `hydrate(...)`

**Verificação:** `flutter analyze` sem apontamentos; `flutter test` com 798 testes passando.

**Fora de escopo do CP-F (mantido):**

- Migrações de schema (CP-G)
- Exclusão de orçamento
- Observação de lifecycle do app (`WidgetsBindingObserver`) para fechamento da conexão SQLite

**Commit:** `e424d1f` — `feat(app): hydrate persisted data on startup`

### CP-G — concluído

**Escopo entregue:**

- Auditoria do histórico real do schema (`git log` em `tables.dart`/`app_database.dart`): confirmado que todas as 12 tabelas foram criadas de uma só vez no CP-A e nunca mudaram — não existe versão de schema anterior real para migrar
- Política de Migrações Futuras documentada em `ARCHITECTURE.md` (seção 6): checklist de 7 passos para quando a primeira migração real acontecer (snapshot do schema anterior, incremento único de versão, `onUpgrade` explícito por par `from/to`, teste contra o snapshot legado, testes de compatibilidade, suíte completa, documentação)
- `onUpgrade` **não implementado** nesta task — decisão explícita e documentada, não lacuna esquecida, por não haver versão real para migrar
- 5 testes novos em `test/core/database/app_database_test.dart`: PK composta duplicada em `CatalogPackageComponents`; cascade isolado de `QuoteLineItem` para `QuoteLinePackageComponents`; reabertura do arquivo físico preservando um grafo completo de dados; `PRAGMA integrity_check` após operações complexas; auditoria dos índices declarados via `sqlite_master`
- `schemaVersion` permanece `1`; `tables.dart`, `main.dart` e `app_router.dart` sem alterações

**Verificação:** `flutter analyze` sem apontamentos; `flutter test` com 803 testes passando.

**Fora de escopo do CP-G (mantido):**

- `onUpgrade` real (sem uma versão futura concreta para migrar)
- Fechamento do banco pelo lifecycle do app (`WidgetsBindingObserver`) — `appDatabaseProvider` continua responsável via `ref.onDispose`
- Exclusão de orçamento
- Documentação final da task (CP-H)

**Commit:** *(pendente de commit)*

### CP-H — concluído

**Escopo entregue:**

- `docs/tasks/TASK-024.md` criado, consolidando os 8 checkpoints (A–H) com commit, escopo entregue e verificação de cada um, incluindo a seção "Lições Aprendidas"
- Revisão de consistência em `docs/business-rules/clients.md`, `catalog.md`, `settings.md` e `quotes.md`: remoção de afirmações obsoletas de persistência em memória (todas as quatro features já persistem em SQLite e são hidratadas no startup)
- Revisão de consistência em `ARCHITECTURE.md`: tabelas de Features, Providers e Repositories atualizadas (Catálogo e Orçamentos deixam de aparecer como "pendentes"); seção de hidratação atualizada de "CP-F — pendente" para "concluído"
- `PROJECT.md` atualizado com o encerramento da TASK-024
- Nenhuma alteração em `lib/` ou `test/` — checkpoint exclusivamente documental

**Verificação:** `flutter analyze` sem apontamentos; `flutter test` com 803 testes passando (suíte inalterada).

**Commit:** *(pendente de commit)*

### TASK-024 — encerrada

Todos os checkpoints (A–H) concluídos. Documento final consolidado: `docs/tasks/TASK-024.md`. Encerramento aguardando aprovação do PO/CTO para commit e push; merge na `main` permanece de responsabilidade externa (fluxo de PR), conforme `CLAUDE.md`.

**Último commit:** `c79526d`
