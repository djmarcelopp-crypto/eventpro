# PLAY Guided Follow-ups (FEATURE-017)

Camada **somente leitura** pós–Decision Brief (FEATURE-016).

Converte limitações e lacunas **estruturadas** (014/015/016) em até **três**
perguntas de continuidade de um **catálogo fechado**, associadas à mensagem PLAY
do turno. Seleção **preenche o composer**; o envio permanece **manual**.

> **Não** é módulo do Planner (`PlayModuleId`).
> **Não** altera ERP / agenda / lifecycle / preparation / daily.
> **Não** autoenvia, não executa tools, Safe Actions ou writes.
> Sem HTTP / SDK / IA externa / migrations.
> Catálogo de tools permanece **225**.
> `schemaVersion` **12**.

## Fluxo

```
… → Response Builder (014)
  → Evidence Explorer (015, 1×/turno)
  → Decision Brief (016, 1×/turno)
  → Guided Follow-ups (017, 1×/turno; fora do Planner)
  → chips por mensagem → preenche composer → envio manual
```

## Domínio

`lib/features/assistant/domain/play_guided_follow_ups/`

- Modelos imutáveis (`PlayGuidedFollowUp` com `triggers` ordenados; **sem** parâmetro público `text` — copy só via catálogo)
- `PlayGuidedFollowUpsSet` rejeita >3 itens, `messageId` divergente, IDs duplicados e `duplicatesCollapsed < 0`
- Seleção tipada (`PlayGuidedFollowUpSelection`: messageId + followUpId + text do catálogo)
- Catálogo PT fechado (`PlayGuidedFollowUpCatalog`)
- Engine determinística + facade capability-gated
- ID: `pgf|<hex16>` via digest de `messageId|kind|triggersOrdenados`
- Hard caps: **3** chips após dedupe por kind
- G11: coverage `supported` suprime **somente** G5/G8
- R2: mismatch de `messageId` ou conflito bilateral de `correlationId`
  invalida a **composição inteira** (`prerequisitesUnavailable`)

**Proibido no domínio:** Flutter, GoRouter, `AppRoutes`, `presentation/*`,
leitura de `message`/`content`/`title`/`description`/`claim`/texto do usuário
para gatilho, copy ou prioridade; geração livre de perguntas.

## Apresentação

- Chips sob a mensagem PLAY (`ValueKey(message.id)`); `viewed` só com `hasChips` e 1ª vez por `messageId`
- Widget controla `TextEditingController` / `FocusNode` / cursor no final
- Controller registra somente métricas (`viewed` / `selected`)
- Seleção desabilitada enquanto `isSending`
- Empty-state `applySuggestion` (auto-send) permanece inalterado e separado
- `clearConversation` limpa chaves de viewed; **não** zera contadores cumulativos

## Capabilities

- `canPlayGuidedFollowUps` / `canPlayGuidedFollowUpsDebug` (default `false`)
- `localPlayUi()`: principal on; debug só `demoFriendly: true`
- Factory: `localPlayGuidedFollowUps()` (cap permanece false)

## Observabilidade

**Construção (facade):** `guidedFollowUpSetsBuilt`, `guidedFollowUpsBuilt`,
`guidedFollowUpDuplicatesCollapsed`, `guidedFollowUpLimitedSets`,
`guidedFollowUpEmptySets`, `guidedFollowUpFallbacks`

**Interação (UI):** `guidedFollowUpsViewed` (idempotente por `messageId`),
`guidedFollowUpsSelected`

## Testes

- `assistant_play_guided_follow_ups_test.dart`
- `play_guided_follow_ups_widget_test.dart`

## Relação com FEATURE-018

Após seleção do chip, se `canPlayFollowUpContinuity` estiver on, o controller
**arma** uma âncora efêmera (`armFollowUpAnchor`) além de preencher o composer.
O envio continua **manual**. A facade 018 roda **somente** no fim do pipeline
do envio seguinte — nunca na seleção do chip.
