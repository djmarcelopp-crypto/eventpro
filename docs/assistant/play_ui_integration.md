# PLAY UI Integration (FEATURE-003)

Primeira integração funcional do núcleo cognitivo do PLAY na UI do EventPRO.

> Sem IA externa · sem HTTP · sem SDK · sem câmera/mic/upload · sem visão/OCR/STT reais.
> Sem alteração automática de ERP · sem orçamento · sem contrato · sem Draft · sem Safe Action.
> Catálogo permanece **225** tools.
> `schemaVersion` **12**.

## Objetivo

Permitir abrir o PLAY, enviar mensagem, ver resposta e consultar painéis
operacionais, comerciais e multimodais (textuais) via engines locais.

## Arquitetura de entrada

```
AppShell (rail/drawer)
  → destino PLAY → AppRoutes.assistant (`/assistant`)
  → PlayPage
  → PlayWorkspacePanel(capabilities: localPlayUi())
```

- Página pública: `presentation/play/play_page.dart` (`PlayPage`)
- Host de navegação: `AppShell` existente (sem AssistantShell / INT-023)
- Design system: `AppColors`, `AppTextStyles`, `AppCard`
- Guard de capability: `AssistantCapabilityGuard` (widget shared mínimo)

## Rota e entrada (canônico)

- Rota oficial: `/assistant` (`AppRoutes.assistant`)
- Destino **PLAY** em `appShellDestinations`
- Seleção: `appShellSelectedIndex('/assistant')` resolve o índice PLAY
- AppBar: título `PLAY` + subtítulo `Assistente inteligente do EventPRO`
- Caps: `AssistantCapabilities.localPlayUi()`

## Pacote UI

`presentation/play/`:

- `PlayPage` — entrada pública do produto
- `PlayConversationController` (ChangeNotifier)
- `PlayLocalPipeline` (Classifier → Tool mock → Facades/Engines → Reply)
- View models de apresentação
- Widgets (`PlayWorkspacePanel`, bubbles, painéis)

## Componentes

`PlayMessageBubble`, `PlayComposer`, `PlayEmptyState`, `PlayLoadingIndicator`,
`PlayErrorView`, `PlayStatusBadge`, `PlayConfidenceBadge`, `PlaySectionCard`,
`PlayRecommendationCard`, `PlayInsightCard`, `PlayCommercialRiskCard`,
`PlayCommercialOpportunityCard`, `PlayOperationalOverview`,
`PlayMultimodalAnalysisCard`, `PlayWorkspacePanel`

## Controller e estados

`INITIAL` · `IDLE` · `SENDING` · `LOADED` · `EMPTY` · `ERROR`

## Pipeline

```
Usuário → Classifier → Tool Framework (mock) → Engine/Facade
  → Response → Mensagem PLAY → Painéis
```

## Capabilities

Respeita `canOperationalIntelligence`, `canCommercialCopilot`,
`canMultimodalIntelligence` (defaults globais permanecem false;
factory `localPlayUi` habilita só na entrada PLAY/testes).

## Multimodal textual

Dropdown de tipo (PHOTO / IMAGE / AUDIO / TRANSCRIPT / TEXT_ATTACHMENT).
Apenas descrição/transcrição/tags. Disclaimer obrigatório:
provider local não interpreta mídia real.

## Responsividade

- Ampla (≥1024): conversa | painéis
- Média (800–1023): tabs Conversa / Painéis
- Estreita (<800): coluna com painéis abaixo

## Acessibilidade

Enter envia · tooltips · Semantics nas seções · SelectionArea nas respostas ·
foco no composer · contraste do design system.

## Segurança

UI somente leitura/visualização. Nenhuma ação automática.
Sem IA externa e sem efeitos colaterais no ERP.

## Observabilidade

Counters em `PlayUiObservation` — sem conteúdo de mensagens.

## Testes

- `play_conversation_controller_test.dart`
- `play_workspace_widget_test.dart` — workspace, `PlayPage`, rota `/assistant`,
  destino PLAY e ausência de overflow

## Limitações

- Sem file picker/câmera/mic
- Sem escrita em Context/Memory/Workflow
- Sem AssistantShell paralelo (INT-023)

## Próximos passos

- Deep-links por painel
- Confirmação multimodal → Context (feature futura)
