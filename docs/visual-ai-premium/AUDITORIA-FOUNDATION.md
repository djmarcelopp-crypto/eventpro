# Visual AI Premium — Auditoria da Foundation Existente

**Data:** 2026-08-29
**Branch auditada:** `recovery/eventpro-congelado-aprovado`
**Objetivo:** mapear o que já existe em `lib/features/visual_preview/` para **evoluir e organizar**, jamais duplicar.

---

## 1. Módulo auditado

`lib/features/visual_preview/` — **Visualização Premium** (Alibaba Cloud / Model Studio).

## 2. Arquivos e responsabilidades

### Domínio (contratos puros)
- `domain/visual_render_provider.dart` — interface `VisualRenderProvider` + `VisualRenderResponse`.
- `domain/visual_render_error.dart` — erro estruturado (`code`, `message`, `retryable`, `details`).

### Infraestrutura (concreta)
- `data/alibaba_cloud_visual_render_provider.dart` — provider real `wan2.7-image-pro`, região `ap-southeast-1`, download da imagem, timeout e tratamento de erros (retryable em 429/5xx).
- `data/alibaba_cloud_secret_provider.dart` — API key via `--dart-define=ALIBABA_CLOUD_API_KEY`, fail-closed.
- `data/alibaba_cloud_visual_config.dart` — workspace/região/modelo + endpoint de geração (resolução por env).
- `data/mock_visual_render_provider.dart` — mock local determinístico (PNG gradiente) para experiência sem credenciais.

### Serviços (montagem factual → brief → prompt)
- `services/visual_element_classifier.dart` — classifica itens reais em `VisualElementKind` (stage/sound/lighting/ledPanel/structure/furniture/decoration/dj/transport/other).
- `services/visual_scene_builder.dart` — `Quote` + `QuoteEquipment` + `Equipment` + `EquipmentCategory` → `VisualScene`.
- `services/visual_brief_builder.dart` — `VisualScene` → `VisualBrief` (factual/elements/direction/prompt) + prompt final em pt-BR.

### Models (tipos puros)
- `models/visual_scene.dart`, `visual_scene_element.dart`, `visual_brief.dart`, `visual_style.dart`, `visual_direction.dart`, `visual_render_request.dart`, `visual_render_result.dart`.

### Providers (orquestração Riverpod)
- `providers/visual_preview_providers.dart` — seleção automática real/mock; scene/brief builders; controller de estado (`idle→preparing→generating→ready/failed`).

### Presentation (UI comercial)
- `widgets/visual_preview_area.dart` — área de preview com estados comerciais.
- `widgets/visual_scene_summary.dart`, `widgets/visual_direction_selector.dart`.
- `visual_preview_screen.dart` (lista de orçamentos), `visual_preview_detail_screen.dart` (detalhe: direção artística + resumo + gerar).
- `visual_preview_tokens.dart` (design tokens).

## 3. Testes existentes (10 suítes)

- `test/features/visual_preview/visual_element_classifier_test.dart`
- `test/features/visual_preview/alibaba_cloud_visual_render_provider_test.dart`
- `test/features/visual_preview/visual_render_controller_test.dart`
- `test/features/visual_preview/visual_render_provider_selection_test.dart`
- `test/features/visual_preview/visual_scene_builder_test.dart`
- `test/features/visual_preview/visual_brief_builder_test.dart`
- `test/features/visual_preview/alibaba_cloud_visual_config_test.dart`
- `test/features/visual_preview/visual_preview_area_test.dart`
- `test/features/visual_preview/mock_visual_render_provider_test.dart`

## 4. Mapeamento PLAY ↔ Foundation (prova de não-duplicação)

| Componente do PLAY | Já implementado |
|---|---|
| Visual AI Context Builder | `visual_scene_builder.dart` |
| Visual Inventory / elegibilidade | `visual_element_classifier.dart` |
| Composition Brief (+ factual/elements/direction) | `visual_brief.dart` + `visual_brief_builder.dart` |
| Prompt Builder | `visual_brief_builder.dart` (`_prompt`) |
| Provider agnóstico | `domain/visual_render_provider.dart` |
| Wan / Image Model (Alibaba) | `data/alibaba_cloud_visual_render_provider.dart` |
| Mock / fallback | `data/mock_visual_render_provider.dart` |
| Resultado da imagem | `models/visual_render_result.dart` |
| Estados de geração | `providers/visual_preview_providers.dart` (controller) |
| Apresentação | `widgets/*` + `*_screen.dart` |

## 5. Lacunas identificadas (evolução futura na implementação)

1. **Revisão/validação humana** da fidelidade antes da apresentação.
2. **Persistência** da imagem/resultado (hoje em memória).
3. **Preparação de apresentação** (exportar/abrir imagem).
4. **Fidelidade**: prompt formal (positivo/negativo/estilo), inventário permitido, restrições negativas ampliadas, status de confiança.
5. **Regeneração** e múltiplas imagens (fora do MVP).

## 6. Nota documental

Não foi localizada **task** de `docs/tasks/` registrando a implementação da foundation `visual_preview`. Este PLAY **preenche a lacuna documental** e torna a arquitetura oficial.
