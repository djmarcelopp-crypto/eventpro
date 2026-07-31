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

## Multimodal na UI do PLAY

Sem dropdown técnico de tipo (`IMAGE` / `PHOTO` / `AUDIO` / `TRANSCRIPT` /
`TEXT_ATTACHMENT`). O composer permanece sempre disponível.

Gestos explícitos (somente quando a capability correspondente está ligada):

- `Anexar foto` — `canPlayLocalPhotoAttach`
- `Falar com o PLAY` — `canPlayLocalSpeechInput` + port suportado

Sem seletor duplicado Texto/Foto/Voz. Clique fora do CTA não abre picker,
microfone ou TCC. Sem ação automática, sem autoenvio e sem escrita ERP.

Ainda existe caminho textual multimodal via engines locais (descrição/tags),
com disclaimer de que o provider local não interpreta mídia real.

## Número público de orçamento (interpretação)

`resolveQuotePublicNumber` é o resolvedor único usado pelo classifier e pelo
pipeline. Aceita canônico `ORC-YYYY-NNNN` e formas faladas/espaçadas
equivalentes (`orçamento 2026 0001`, `ORC 2026 0001`), deduplica o mesmo
valor, rejeita referências distintas ou estruturas inválidas/excedentes
(continuação alfanumérica colada ou dígito excedente após espaço/pontuação),
e nunca reescreve a mensagem do usuário.

A gramática canônica tem fonte única em `quote_public_number.dart`
(`collectCanonicalQuotePublicNumberMatches` / `extractQuotePublicNumber`); o
resolvedor não recompila um parser paralelo. Referência inválida ou ambígua
não chama o lookup ERP — o pipeline responde InvalidNumber localmente. O
adapter ERP, quando chamado, recebe somente o canônico.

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

- Sem dropdown técnico multimodal
- Sem escrita em Context/Memory/Workflow
- Sem AssistantShell paralelo (INT-023)
- Foto/voz locais exigem gesture explícito e capability/port

## Próximos passos

- Deep-links por painel
- Confirmação multimodal → Context (feature futura)
