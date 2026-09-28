# EVENTPRO · PLAY — VISUAL AI PREMIUM

**Módulo:** Visualização Premium — `lib/features/visual_preview/`
**Status:** 🟢 PLAY PRONTO PARA IMPLEMENTAÇÃO (ver seção 13 — Gates)
**Tipo:** PLAY arquitetural (análise + arquitetura + documentação)
**Linha de produto:** Necessidade comercial prioritária de **apresentação ao cliente**
**Relação com StudioPro3D:** **independente** (ver seção 14)
**Executor de análise:** Deep · **Aprovação:** PO / CTO
**Base:** Auditada em 2026-08-29 sobre a **Visual AI Foundation já existente**

---

## 0. Preâmbulo — O que este documento É e NÃO É

- **É** a especificação arquitetural do fluxo `ORÇAMENTO REAL → IA DE IMAGEM → RENDER PREMIUM CINEMATOGRÁFICO → APRESENTAÇÃO`.
- **É** a organização formal da **Visual AI Foundation já existente** no código (`lib/features/visual_preview/`) — **não duplica**, **não refaz**, **evolui e organiza**.
- **NÃO É** um pedido de implementação nesta tarefa. Este documento registra arquitetura para **futura implementação**, sujeita a gates/aprovação.
- **NÃO altera** `lib/`, banco/schema, Proposal, CatalogItem, AgendaPRO, DJ PRO AI/PLAY, UI ou fluxos nesta tarefa.

---

## 1. Visão do Produto

### Problema comercial

O EventPRO gera orçamentos ricos e reais, mas a **apresentação ao cliente** hoje não traduz esse orçamento em um impacto visual imediato. O vendedor precisa vender **a experiência do evento**, não apenas uma lista de itens.

### Solução

Transformar **um orçamento real** em **uma imagem premium, estática e cinematográfica** ("é assim que meu evento poderá ficar"), pronta para apresentação comercial.

### Prioridade vs. 3D interativo

> **Decisão do PO (2026-08-29):** o EventPRO **não precisa neste momento** de um editor/ambiente 3D navegável em tempo real como solução principal de apresentação. O objetivo prioritário é **UMA IMAGEM PREMIUM ESTÁTICA** com aparência de render 3D profissional.

**Não é requisito do MVP deste PLAY:** navegação 3D · editor 3D · Babylon.js · FPS em tempo real · WebView · ambiente 3D interativo · WebM como requisito principal. Esses recursos poderão existir no futuro, mas **não fazem parte do núcleo** deste PLAY.

---

## 2. Fluxo Oficial

```
ORÇAMENTO REAL DO EVENTPRO
        ↓
DADOS REAIS DO EVENTO
        ↓
EQUIPAMENTOS + QUANTIDADES
        ↓
CONTEXTO VISUAL ESTRUTURADO
        ↓
IA DE IMAGEM
        ↓
🖼️ RENDER PREMIUM CINEMATOGRÁFICO
        ↓
APRESENTAÇÃO PREMIUM AO CLIENTE
```

### Direção artística (qualidade esperada da imagem)

A imagem de saída deve parecer: **premium · realista · cinematográfica · iluminação profissional · composição sofisticada · aparência de evento real · alto valor percebido**. **Sem** aparência de mockup simples · **sem** estética de "3D antigo pesado". O cliente deve pensar: *"É assim que meu evento poderá ficar."* A imagem é uma **ferramenta comercial e de apresentação**.

---

## 3. Arquitetura

### 3.1 Mapa da Visual AI Foundation EXISTENTE (auditado)

A foundation já implementada em `lib/features/visual_preview/` mapeia **quase todo** o pipeline conceitual. **Este PLAY organiza e formaliza o que já existe**, e aponta apenas os espaços a evoluir na implementação.

| Componente conceitual (PLAY) | Já implementado (foundation) |
|---|---|
| **Visual AI Context Builder** | `services/visual_scene_builder.dart` → `VisualScene` |
| **Visual Inventory** | `services/visual_element_classifier.dart` (`VisualElementKind`) |
| **Composition Brief** | `models/visual_brief.dart`, `services/visual_brief_builder.dart` |
| **Prompt Builder** | `services/visual_brief_builder.dart` (`_prompt`) |
| **VisualRenderProvider** | `domain/visual_render_provider.dart` |
| **Wan / Image Model (Alibaba)** | `data/alibaba_cloud_visual_render_provider.dart` (`wan2.7-image-pro`, `ap-southeast-1`) |
| **Mock provider** | `data/mock_visual_render_provider.dart` |
| **Generated Image (resultado)** | `models/visual_render_result.dart` (bytes + `isMock`) |
| **Quality / Fidelity Review** | ⚠️ **parcial** — metadados apenas; sem revisão humana/persistência |
| **Premium Presentation** | `widgets/*`, `visual_preview_screen.dart`, `visual_preview_detail_screen.dart` |

### 3.2 Boundaries (separação de responsabilidades)

O padrão de pastas já segue as camadas; este PLAY **reafirma e completa** cada boundary:

```
visual_preview/
  domain/       → contratos puros (VisualRenderProvider, VisualRenderError)
  data/         → Infraestrutura concreta (Alibaba, Mock, Config, Secret)
  services/     → regras de composição/brief/prompt (Application/domínio de montagem)
  models/       → tipos puros (scene, brief, element, style, direction, request, result)
  providers/    → orquestração Riverpod (seleção de provider, scene/brief, controller de estado)
  widgets/      → Presentation (área de preview, seletor de direção, resumo de cena)
  *_screen.dart → telas (entrada + detalhe)
```

| Camada | Responsabilidade (confirmada) |
|---|---|
| **Domain/Data (dados reais)** | leitura dos dados reais do orçamento/equipamentos; composição do contexto; inventário visual; regras de elegibilidade |
| **Application** | geração do briefing; construção do prompt; orquestração do provider; estados de geração; tratamento de falhas |
| **Infrastructure** | Alibaba Cloud; autenticação (dart-define); API; download da imagem; timeout; erros externos |
| **Presentation** | solicitar geração; loading; preview; comparação/regeneração; apresentação final |

---

## 4. Fonte da Verdade

> **Princípio fundamental:** o **ORÇAMENTO REAL DO EVENTPRO é a fonte da verdade**. A IA **nunca** é fonte de dados.

O pipeline garante que:
- **equipamentos** vêm dos dados reais (`QuoteEquipment`/`Equipment`);
- **quantidades** vêm do orçamento (`QuoteLineItem.quantity`);
- **categorias** vêm do catálogo de equipamentos (`EquipmentCategory`);
- **contexto** vem dos dados reais do evento (`Quote.eventSnapshot` — nome, tipo, local, nº de convidados);
- a **IA recebe apenas uma representação estruturada e controlada** (o `VisualBrief`).

Evidência na foundation: `visual_scene_builder.dart` lê `Quote` + `QuoteEquipment` + `Equipment` + `EquipmentCategory` — **nenhum dado digitado manualmente**; `visual_render_provider.dart` recebe o `VisualBrief` já montado.

---

## 5. Visual Inventory (como decidir o que entra visualmente)

A foundation já classifica itens reais em `VisualElementKind` (stage, sound, lighting, ledPanel, structure, furniture, decoration, dj, transport, other) via `VisualElementClassifier` (cruzamento de nome do item + categoria do equipamento).

### Regras de elegibilidade (a confirmar/evoluir na implementação)

1. **Item físico visualizável** → entra como elemento visual (ex.: palco, LED, iluminação, som, estrutura).
2. **Item de contexto** → pode calibrar direção (ex.: mobiliário, decoração) sem virar objeto literal.
3. **Serviço sem representação visual obrigatória** → **não entra** como objeto visual (mão de obra, operação, transporte, montagem, DJ como serviço). A IA recebe apenas o que é **semanticamente relevante** para a composição.

> **Binder SERVIÇOS:** a base de classificação já existe. A evolução deve **excluir explicitamente** serviços da composição visual, e **não inventar** representação física para o que é serviço.

---

## 6. Composition Brief (orçamento → direção visual)

A foundation já produz o `VisualBrief` com **4 blocos**:
1. **Factual** (`VisualBriefFactual`) — nome/tipo do evento, local, nº de convidados;
2. **Elements** (`List<VisualSceneElement>`) — produção real classificada + quantidade;
3. **Direction** (`VisualDirection`) — estilo, ambiente, período, atmosfera;
4. **Prompt** — prompt final.

**Evolução prevista na implementação:** o brief deve registrar, além do prompt, os **dados de origem** (quoteId, versão dos dados) para futura **auditoria de fidelidade** e **regeneração**.

---

## 7. Prompt Architecture

A foundation já monta o prompt estruturado em pt-BR (`visual_brief_builder.dart`) em blocos: abertura ("Render conceitual premium de evento"), direção visual, elementos de produção, composição cinematográfica, e restrições negativas finais.

### Boas práticas já aplicadas (confirmadas)
- **Conteúdo factual** separado da **direção** separado dos **elementos** — nunca uma string gigante.
- **Restrição negativa** presente: "Sem texto, sem logotipos, sem marca d'água".
- **Fallback honesto**: campo vazio de elementos → "representar o ambiente de forma elegante e limpa" (não inventa objetos).

### Evolução prevista na implementação
- **Prompt estruturado formal** (POSITIVO / NEGATIVO / ESTILO / RESTRIÇÕES).
- **Inventário visual controlado** (lista permitida de elementos).
- **Restrições negativas ampliadas** (ex.: "não adicionar equipamentos; apenas os listados; não alterar marcas/vídeos").
- **Referência de assets quando disponíveis** (wireframe/referência visual futura — `image-to-image`).

---

## 8. Provider Architecture

### Reutilização integral da foundation (nada duplicado)

| Existente | Papel |
|---|---|
| `VisualRenderProvider` (domínio) | contrato agnóstico |
| `AlibabaCloudVisualRenderProvider` | provider real `wan2.7-image-pro` |
| `LocalAlibabaCloudSecretProvider` | API key via `--dart-define=ALIBABA_CLOUD_API_KEY` |
| `EnvAlibabaCloudVisualConfigResolver` | workspace/região via `--dart-define` |
| `MockVisualRenderProvider` | fallback local determinístico |
| Seleção automática (`visualRenderProvider`) | real quando configurado; senão Mock |

### Evolução prevista
- Manter o **gate fail-closed** (sem workspace/API key → Mock; nunca segredo versionado).
- Adicionar tratamento explícito de **timeout/retry/erros externos** já mapeados (`VisualRenderError`, `retryable`).
- Preparar `config.modelId` para troca de modelo futura (já parametrizado).

---

## 9. Fidelidade e Riscos

### Princípio (honestidade técnica)

> **Não prometer fidelidade determinística absoluta.** Uma IA de imagem generativa **não garante** fidelidade perfeita ao orçamento.

### Principais riscos
1. **Equipamentos inexistentes** inventados pela IA;
2. **Marcas/modelos incorretos**;
3. **Quantidade visual incompatível**;
4. **Objetos aleatórios / estruturas fora do orçamento**.

### Mitigações (a implementar/evoluir)
- **Prompt estruturado** (positivo/negativo/estilo) já iniciado na foundation;
- **Inventário visual controlado** (só elementos elegíveis entram);
- **Referências de assets quando disponíveis** (futuro `image-to-image`);
- **Restrições negativas** ampliadas;
- **Validação humana** (revisão antes da apresentação final);
- **Status de confiança/fidelidade** sinalizado na UI (a foundation já distingue `isMock` → "preview conceitual");
- **Possibilidade futura** de image-to-image / referências visuais.

> **REGRA CRÍTICA:** a IA **nunca** é autorizada a **inventar equipamentos** arbitrariamente. Ela recebe apenas a representação estruturada e controlada (VisualBrief).

---

## 10. MVP (menor versão capaz de gerar uma imagem premium real)

O MVP **já está praticamente materializado** pela foundation. Escopo mínimo:

### Entrada
- Dados do evento + equipamentos físicos elegíveis + quantidades + categorias + contexto visual (do orçamento real).

### Processamento
- `VisualSceneBuilder` (contexto) → `VisualBriefBuilder` (brief + prompt) → `VisualRenderProvider.render` (provider).

### Saída
- **UMA imagem** (bytes `png`, `VisualRenderResult`), preview, possibilidade futura de regeneração, preparação para apresentação.

### Estados (já implementados)
`idle → preparing → generating → ready` / `failed` (com `retryable`).

**Evolução mínima para o MVP comercial fechado (a fazer na implementação, não agora):**
1. **Revisão/validação humana** antes de apresentar ao cliente (fidelidade);
2. **Persistência** da imagem/resultado (hoje apenas em memória);
3. **Preparação de apresentação** (exportar/abrir a imagem).

---

## 11. Evolução Futura (fora do MVP)

- **Referências visuais** (wireframe/referência de layout);
- **Múltiplas imagens** (variações);
- **Regeneração** (nova direção artística);
- **Image-to-image** (base na direção/assets do cliente);
- **Aprovação humana** formalizada;
- **Integração com PDF/orçamento** (imagem embutida na apresentação);
- **Variações de estilo** (estilos/cenários diferentes a partir do mesmo orçamento);

> Estes recursos **não** são requisito do MVP e **não** fazem parte deste PLAY como escopo imediato.

---

## 12. Critérios de Sucesso (mensuráveis para o MVP)

| Critério | Meta |
|---|---|
| Imagem gerada a partir de orçamento real | ✅ 1 imagem válida (`png`, bytes não-vazios) |
| Fonte da verdade respeitada | Orçamento é a única fonte; IA só recebe o `VisualBrief` |
| Fidelidade controlada | Nenhum equipamento inventado entrou no prompt/inventário |
| Serviços excluídos | Serviço sem representação visual no prompt |
| Estados coerentes | idle/preparing/generating/ready/failed sempre consistentes |
| Fail-closed de credenciais | Sem chave → Mock, sem segredo versionado |
| Experiência comercial | UI em linguagem comercial, "preview conceitual" quando mock |
| Qualidade visual | Aparência premium/cinematográfica (avaliação humana no review) |

---

## 13. Gates (decisão ao final da documentação)

Para a **implementação** (que **não** foi iniciada), os gates são:

1. **Aprovação do PO** para iniciar a implementação do PLAY.
2. **Confirmação** de que a foundation `visual_preview` é oficialmente a base (já está em código e com 10 suítes de teste).
3. (Futuro) **avaliação em dispositivo real** da imagem gerada — sem objeto físico obrigatório, dado que a imagem é **estática**.

**Decisão desta etapa (documental):**

🟢 **PLAY PRONTO PARA IMPLEMENTAÇÃO**

> O pipeline já está materializado na Visual AI Foundation. A documentação organiza a arquitetura e aponta as evoluções mínimas (validação humana, persistência, preparação de apresentação) e melhorias de fidelidade. Nenhuma implementação foi feita nesta tarefa.

---

## 14. Relação com StudioPro3D / PLAY 015-C

> **NÃO apagar, NÃO modificar, NÃO descongelar, NÃO invalidar.**

O **StudioPro3D / PLAY 015-C permanece 🧊 APROVADO E CONGELADO**, e a **FASE 1 permanece NÃO INICIADA**.

**Visual AI Premium ≠ StudioPro3D runtime.**

- O **MVP do Visual AI Premium NÃO depende de Babylon.js**, WebView, FPS ou ambiente 3D interativo.
- O **StudioPro3D (015-C)** permanece como linha arquitetural separada, aguardando seus próprios gates (convalidação de hardware + autorização do PO).
- Eles **podem se complementar no futuro**, mas por ora são caminhos independentes.

---

## 15. Confirmações de escopo (validação final)

- ✅ **Nenhum arquivo em `lib/` foi alterado** nesta tarefa.
- ✅ **Nenhum banco/schema foi alterado**.
- ✅ **Nenhum fluxo operacional foi alterado**.
- ✅ **PLAY 015-C continua 🧊 APROVADO E CONGELADO**.
- ✅ **FASE 1 do StudioPro3D continua NÃO INICIADA**.
- ✅ **Nenhuma implementação foi feita** — apenas ANÁLISE + ARQUITETURA + DOCUMENTAÇÃO.
- ✅ **Zero commit/merge/push**.

---

*Fim do PLAY — Visual AI Premium.*
