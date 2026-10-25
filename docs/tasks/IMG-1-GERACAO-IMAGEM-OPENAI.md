# IMG-1 — Geração de imagens OpenAI no chat do DJ PRO AI

> ## ⛔ CONGELADO — 15/10/2026 (decisão do responsável pelo OPPER PRO)
>
> **Status: CONGELADO para futura atualização. NÃO concluído. Não reabrir sem
> nova autorização explícita do responsável.**
>
> A funcionalidade de geração de imagens dentro do DJ PRO AI foi congelada
> devido a dois motivos: o **custo da API de imagem** e a **ausência de um
> caminho oficial adequado** para usar a assinatura ChatGPT Go nessa integração
> (ver §2.4). Nenhuma imagem real foi gerada ou exibida; o recurso **não** está
> declarado pronto.
>
> O que permanece preservado (nada foi revertido nem apagado): o código do
> cliente e do backend, todos os testes, esta documentação, as evidências da
> HOMOLOG107 e as demais alterações da etapa.
>
> Estado de segurança no congelamento: nenhum deploy, nenhum segredo
> configurado, `IMAGE_PAID_GENERATION` ausente no cliente e no servidor, nenhuma
> chamada paga, nenhum commit/push/merge.
>
> **Alternativa operacional atual (sem nova integração nesta etapa):** o DJ PRO
> AI pode preparar **prompts descritivos** para o usuário copiar e usar no
> ChatGPT, fora do aplicativo.
>
> Para retomar: exige nova autorização do responsável, e o caminho de ativação
> continua sendo o descrito na seção
> [Como habilitar a primeira geração real](#como-habilitar-a-primeira-geração-real).

**Status histórico da etapa anterior: implementado e verificado por testes. NÃO declarado pronto.**
A função só pode ser declarada pronta depois que uma imagem real for gerada pelo
provedor e aparecer no chat. O passo único que falta está na seção
[Como habilitar a primeira geração real](#como-habilitar-a-primeira-geração-real).

Mudança de direção (Product Owner): o provedor de imagem do produto é a
**OpenAI**, integrada ao chat do DJ PRO AI. O Alibaba Cloud **não** é o provedor
principal e **não** é usado como substituto silencioso; o adaptador existente foi
preservado e continua isolado, funcionando para a tela de visualização premium.

---

## 1. Arquitetura escolhida

```
┌──────────────────────────── App Flutter (cliente) ────────────────────────────┐
│  DJ PRO AI (chat)                                                             │
│    ├── Agent Core: tool `generate_image` (write handler, 2 fases)             │
│    │     ├── prepare → gate de custo VISÍVEL (estimativa em US$)              │
│    │     └── handle  → gera e deposita a imagem num canal lateral de turno    │
│    ├── PlayGeneratedImageInbox  (bytes nunca entram no contexto do modelo)    │
│    └── PlayGeneratedImageCard   (Image.memory + "Salvar imagem")              │
│                                                                                │
│  Configuração de build (env.image.json, NÃO versionado):                       │
│    IMAGE_PROVIDER=openai · IMAGE_PAID_GENERATION · OPENAI_IMAGE_MODEL/QUALITY  │
│    DJPROAI_IMAGE_ENDPOINT (ou derivado de DJPROAI_ENDPOINT)                    │
│  Credencial do cliente = DJPROAI_SECRET (token de aplicação, não da OpenAI)    │
└──────────────────────────────┬────────────────────────────────────────────────┘
                               │ HTTPS + Bearer DJPROAI_SECRET
                               ▼
┌─────────────── Backend seguro (Supabase Edge Function djproai-image) ─────────┐
│  • gate de custo AUTORITATIVO: IMAGE_PAID_GENERATION == "true" (senão 403)    │
│  • chave da OpenAI: OPENAI_API_KEY (variável de ambiente do servidor)         │
│  • allowlists: prompt ≤ 32.000 chars, size ∈ {1024x1024, 1024x1536,           │
│    1536x1024}, quality ∈ {low, medium, high}, model (default gpt-image-1)     │
│  • CORS por allowlist (DJPROAI_CORS_ORIGINS)                                  │
│  • traduz erro do fornecedor em código estável, sem vazar a chave            │
└──────────────────────────────┬────────────────────────────────────────────────┘
                               │ Bearer OPENAI_API_KEY
                               ▼
                 OpenAI API — POST /v1/images/generations
```

### Decisões que a arquitetura codifica

1. **A chave da OpenAI nunca vive no cliente.** Uma chave `sk-` é uma credencial
   de cobrança: em um app desktop ela seria extraída do binário e usada na conta
   do operador. Ela existe apenas como variável de ambiente da Edge Function.
2. **Dois gates de custo, e o autoritativo é o do servidor.** A flag do cliente
   (`IMAGE_PAID_GENERATION` no `env.image.json`) é aviso de UX e pode ser
   contornada por quem edita o build; o servidor recusa (`paid_generation_disabled`)
   independentemente do que o cliente pediu.
3. **Provedor escolhido explicitamente, sem inferência e sem fallback.** Com dois
   provedores vivos, inferir pelo "qual credencial está presente" faria o app
   escolher silenciosamente o fornecedor errado — e gastar nele. Se a OpenAI está
   selecionada e falha, o erro é **reportado**, nunca mascarado por uma geração
   no Alibaba.
4. **Falha fechada no chat: nunca mock disfarçado de geração paga.** Se o provedor
   real não está configurado/autorizado, o caminho do chat do `generate_image`
   devolve erro estruturado. O preview conceitual local continua existindo apenas
   na tela de visualização premium e é sempre rotulado como preview.
5. **Os bytes da imagem não entram no contexto do modelo.** O resultado do tool é
   serializado como evidência do reasoner; alguns MB de base64 encareceriam e
   degradariam cada turno. A imagem viaja num canal lateral de escopo de turno
   (`PlayGeneratedImageInbox`), consumido pela conversa e anexado a uma única
   mensagem.
6. **O ERP não muda.** Todo resultado de `generate_image` sai com
   `mutatesErp: false`, mesmo com `verified: true` (verificado aqui significa
   "existem bytes de imagem de verdade").

---

## 2. Documentação oficial consultada (OpenAI)

| Fonte | O que foi verificado |
|---|---|
| [Image generation guide](https://platform.openai.com/docs/guides/image-generation) | Endpoint, tamanhos recomendados, qualidade, formatos, moderação, limitações de latência, custo por tokens de imagem |
| [API reference — Create image](https://platform.openai.com/docs/api-reference/images/create) | Contrato de `/v1/images/generations` e `/v1/images/edits`; modelos suportados; `b64_json` é o retorno padrão dos modelos GPT Image; `url` não é suportado nos GPT Image; prompt máximo de **32.000 caracteres** |
| [Pricing](https://platform.openai.com/docs/pricing) | Preços por 1M de tokens dos modelos de imagem (tabela abaixo) |
| [Billing: ChatGPT × API](https://help.openai.com/en/articles/8156019-does-my-chatgpt-plus-subscription-include-api-access) | "ChatGPT and the API platform have separate billing systems… API usage is billed separately from your ChatGPT subscription" |
| [Sign in with ChatGPT](https://help.openai.com/en/articles/20001410-sign-in-with-chatgpt) | Existe caminho oficial para usar o plano ChatGPT em app externo, via parceiro participante + permissão separada de uso |
| [Usar o plano ChatGPT em outros apps](https://help.openai.com/en/articles/20001542-using-your-chatgpt-plan-in-other-apps-and-sites) | Uso do plano vale para Plus/Pro em parceiros comerciais participantes; consumir o plano não dá acesso a conversas/memória |
| [Sign in with ChatGPT — preview limitations](https://developers.openai.com/siwc/token-sharing-open-source/preview-limitations) | **Geração de imagem é explicitamente NÃO suportada** no fluxo de uso do plano ("Unsupported tools: Image generation, file search, Code Interpreter…") |
| [SIWC — overview](https://developers.openai.com/siwc/token-sharing-open-source) | Uso do plano é para apps open-source/locais; app pago ou remotamente hospedado precisa de aprovação (waitlist) |

### 2.1 Modelos de imagem disponíveis hoje (API)

`gpt-image-1`, `gpt-image-1-mini`, `gpt-image-1.5`, `gpt-image-2`,
`gpt-image-2-2026-04-21`, `gpt-image-2.5-sunburst`,
`gpt-image-2.5-sunburst-2026-09-08`, `gpt-image-2.5-flare`,
`gpt-image-2.5-flare-2026-09-08`, `chatgpt-image-latest`; legados `dall-e-2` e
`dall-e-3`. Os modelos `gpt-image-2`/`2.5` aceitam resoluções arbitrárias
(`WIDTHxHEIGHT`, múltiplos de 16, proporção entre 1:3 e 3:1, máximo 3840x2160);
os tamanhos recomendados continuam `1024x1024`, `1536x1024`, `1024x1536`.

O projeto usa **`gpt-image-1`** por padrão: é o modelo com preço público mais
conservador entre os GPT Image e o único com tabela de tokens documentada por
tamanho/qualidade (usada pela estimativa de custo mostrada ao usuário). Trocar o
modelo é uma linha de configuração (`OPENAI_IMAGE_MODEL`), sem tocar no código.

### 2.2 Autenticação e limites

- Autenticação: `Authorization: Bearer <OPENAI_API_KEY>`. No produto, essa chave
  **só** existe no servidor; o cliente se autentica com `DJPROAI_SECRET`.
- Prompt: máximo 32.000 caracteres (validado no cliente e revalidado no backend).
- Retorno: `b64_json` por padrão nos modelos GPT Image (`response_format` não é
  aceito por eles — o backend não o envia).
- Entrada de imagem: suportada via `/v1/images/edits` (até 16 imagens de
  referência, máscara e `input_fidelity`). **Fora do escopo deste checkpoint**
  (ver §7).
- Moderação: "All prompts and generated images are filtered in accordance with
  our content policy". Falhas corrigíveis pelo usuário retornam
  `error.type = "image_generation_user_error"` com `error.code` estável — o
  produto **não** repete automaticamente esses casos.
- Latência: prompts complexos podem levar até ~2 minutos (o teto do cliente é
  180 s; o backend tem o seu próprio).

### 2.3 É possível usar a assinatura ChatGPT dentro do app? (pergunta 3)
Resposta verificada, com as duas metades:

- **Existe** um caminho oficial — "Sign in with ChatGPT" com uso do plano
  (token sharing). Ele não passa por cookies/sessão: é OAuth, com escopos de
  identidade e uma permissão separada (`resource.invoke` /
  `chatgpt.tokens.use.direct`), e o usuário vê e limita o consumo em
  ChatGPT → Settings. **Nada disso autoriza reutilizar cookies, tokens de sessão
  ou credenciais da conta ChatGPT como se fossem API** — e este projeto não faz
  isso em nenhum caminho.
- **Mas ele não serve para o nosso caso**: no fluxo de uso do plano,
  "Unsupported tools: **Image generation**, file search, Code Interpreter…".
  Além disso, o uso do plano está limitado a apps open-source/locais; app pago ou
  remotamente hospedado depende de aprovação da OpenAI (interest form/waitlist).

**Conclusão de produto:** a geração de imagem no DJ PRO AI só tem um caminho
oficial — a API, com cobrança de API separada da assinatura ChatGPT. Contratar
créditos de API exige autorização explícita do Product Owner (não foi feito).

### 2.4 O plano ChatGPT **Go** serve para gerar imagem? (resposta definitiva)

Pergunta específica respondida com documentação oficial em fonte primária. A
resposta tem **dois bloqueios independentes** — cada um deles, sozinho, já
encerra a possibilidade. Vale registrar os dois, porque alguém pode raciocinar
"o Go é elegível" (verdade) e concluir "então serve" (falso).

**Bloqueio 1 — elegibilidade do aplicativo: o Go é elegível, o OPPER PRO não.**
A [central de ajuda](https://help.openai.com/en/articles/20001542-using-your-chatgpt-plan-in-other-apps-and-sites)
confirma que "the option to use your ChatGPT plan in participating commercial
apps and sites is only available with **Go, Plus, and Pro**". O
[Go](https://help.openai.com/en/articles/11989085-what-is-chatgpt-go) confirma:
extended access to image generation **dentro do ChatGPT**, e "API usage is not
included and billed independently".

Mas a [documentação de desenvolvedor do SIWC](https://developers.openai.com/siwc/token-sharing-open-source/)
define para quem o recurso existe:

> "These docs explain ChatGPT plan usage for **open-source and locally hosted
> apps**. If you're interested in offering it in a **paid or remotely hosted
> app, complete the interest form**."

O OPPER PRO é um aplicativo **comercial pago, de código fechado**, distribuído
como binário macOS — não é open-source nem local-only. Pelas próprias regras,
o caminho OSS não é o nosso; o nosso exigiria **aprovação prévia da OpenAI via
interest form** (que não foi submetido).

**Bloqueio 2 — a capability: o uso do plano exclui geração de imagem.**
Mesmo que o aplicativo fosse aprovado, a
[lista de limitações](https://developers.openai.com/siwc/token-sharing-open-source/preview-limitations)
é explícita:

> **Unsupported tools:** Image generation, file search, Code Interpreter, native
> computer use, hosted MCP/connectors, and Responses `tool_search`. **Client-side
> execution does not make `tool_search` supported.**

Não há como contornar executando a geração no cliente — está dito na letra. E o
[guia de erros](https://developers.openai.com/siwc/token-sharing-open-source/errors-and-recovery)
prevê o código `subscription_sharing_unsupported_capability` (400) para esse caso.

**Bloqueio 3 — de produto, e não técnico.**
Os [Sign in with ChatGPT Terms](https://openai.com/policies/sign-in-with-chatgpt-terms/)
impõem:

> "**No charge.** Users must be able to use their ChatGPT plan through SIWC
> without paying you or upgrading to a paid version of your application."
> "**Connected application only.** Use the user's plan only for the application
> they connected. Do not provide general-purpose API access."

O OPPER PRO é vendido como produto pago. Usar o plano do usuário para alimentar
uma feature de um produto pago conflita diretamente com o primeiro termo.

**Veredito — não existe caminho oficialmente suportado:**

1. **NÃO** existe caminho oficial para gerar imagem com o plano ChatGPT Go (nem
   Plus/Pro) dentro de um aplicativo externo, nem com execução no cliente.
2. O OPPER PRO **não se qualifica** nem para o caminho OSS/local (é comercial e
   fechado); o caminho pago/remoto exigiria aprovação da OpenAI, não solicitada.
3. O plano autoriza *inferência de texto* via SIWC, não geração de imagem.
4. Assinatura ChatGPT e API têm cobranças separadas; imagem exige créditos de API.
5. Nenhum cookie, sessão ou credencial privada foi usado — e nenhum caminho do
   código faz isso. O SIWC é OAuth com escopo explícito (`chatgpt.tokens.use.direct`)
   e consentimento do usuário; **este projeto não o implementa**.
6. Caminho oficial único permanece: **API OpenAI por backend seguro**
   (`djproai-image`), com cobrança separada. É o que está implementado.

**Não tentado, por decisão:** reaproveitar cookies/sessão do ChatGPT, extrair
token de sessão do navegador, usar a conta ChatGPT como se fosse chave de API, ou
qualquer outra forma de contornar. Reutilizar credenciais de sessão violaria os
termos e a segurança do usuário; a arquitetura já impede isso por construção
(o binário não guarda chave da OpenAI — só o backend guarda).

---

## 3. Custos atuais (tabela pública da OpenAI)

Preços por 1M de tokens ([pricing](https://platform.openai.com/docs/pricing)):

| Modelo | Imagem (input) | Imagem (cached) | Imagem (output) |
|---|---|---|---|
| `gpt-image-1` | $10,00 | $2,50 | **$40,00** |
| `gpt-image-1-mini` | $2,50 | $0,25 | $8,00 |
| `gpt-image-1.5` | $8,00 | $2,00 | $32,00 |
| `gpt-image-2` | $8,00 | $2,00 | $30,00 |
| `gpt-image-2.5-sunburst` / `-flare` | $8,00 | $2,00 | $30,00 |
| `chatgpt-image-latest` | $8,00 | $2,00 | $32,00 |

Tokens de saída por imagem (modelos anteriores ao `gpt-image-2`, ou seja,
`gpt-image-1` inclusive):

| Qualidade | 1024x1024 | 1024x1536 | 1536x1024 |
|---|---|---|---|
| low | 272 | 408 | 400 |
| medium | 1056 | 1584 | 1568 |
| high | 4160 | 6240 | 6208 |

Custo por imagem só de tokens de saída, com `gpt-image-1` ($40/1M):

| Qualidade | 1024x1024 | 1024x1536 | 1536x1024 |
|---|---|---|---|
| low | **≈ US$ 0,011** | ≈ US$ 0,016 | ≈ US$ 0,016 |
| medium | **≈ US$ 0,042** | ≈ US$ 0,063 | ≈ US$ 0,063 |
| high | **≈ US$ 0,166** | ≈ US$ 0,250 | ≈ US$ 0,248 |

O chat do `generate_image` pede sempre **1024x1024**, então a estimativa exibida
ao usuário (`low` 0,011 / `medium` 0,042 / `high` 0,167) corresponde exatamente ao
valor dessas três células. O rótulo apresentado ao usuário diz, em texto, que é
**estimativa de tabela pública, não fatura**; tokens de entrada de texto não estão
incluídos e são marginais nesta escala.

> Preços de fornecedor mudam. Se a tabela da OpenAI mudar, o único ponto a
> atualizar é `ImageGenerationSettings.estimatedCostUsdPerImage` — e os testes
> travam a lista de qualidades e o formato do rótulo.

---

## 4. Fluxo no chat (o que o usuário vê)

1. Usuário pede uma imagem ("gera uma arte do palco com LED dourado").
2. O reasoner escolhe `generate_image`; o **Write Guard** chama `prepare`, que
   não toca a rede e devolve, em texto: o prompt que será usado + a linha de
   custo (`Custo: US$ 0,042 por imagem (estimativa…)`) + "Nenhum dado do ERP é
   criado, alterado ou apagado."
3. Sem descrição, sem provedor configurado ou sem autorização de custo, o
   `prepare` **bloqueia** explicando exatamente qual é o problema (três mensagens
   distintas, de propósito).
4. Após a confirmação explícita, `handle` chama o backend seguro, recebe os bytes
   e os deposita no canal de turno.
5. A bolha da mensagem exibe a imagem real (`Image.memory`), a origem
   ("Imagem gerada por IA · gpt-image-1 · 1024x1024") e o botão
   **"Salvar imagem"** (diálogo de destino + gravação, com estados
   salvando/salvo/cancelado/falhou). Sem `saver`, o botão aparece desabilitado em
   vez de falhar no toque.
6. Uma imagem de preview conceitual (`isMock`) nunca se passa por geração paga:
   a bolha mostra a faixa "Preview conceitual local — não é o resultado do
   provedor de imagem."

---

## 5. Arquivos

### Criados

| Arquivo | Papel |
|---|---|
| `supabase/functions/djproai-image/index.ts` | Backend seguro: gate de custo autoritativo, chave da OpenAI, allowlists, CORS, tradução de erro |
| `supabase/functions/djproai-image/djproai-image_test.ts` | Testes da função (Deno — ver §6) |
| `lib/features/visual_preview/data/image_credential_guard.dart` | Guarda única de sentinelas de build / URL https real |
| `lib/features/visual_preview/data/image_generation_settings.dart` | Resolução da configuração (provedor, custo, endpoint, modelo, qualidade) + estimativa |
| `lib/features/visual_preview/data/image_backend_secret_provider.dart` | Token de aplicação do backend (`DJPROAI_SECRET`) |
| `lib/features/visual_preview/data/openai_image_render_provider.dart` | Adapter `VisualRenderProvider` que fala com o backend seguro |
| `lib/features/visual_preview/data/play_image_generation_port_adapter.dart` | Implementa a porta do assistente (falha fechada, sem mock) |
| `lib/features/visual_preview/data/play_generated_image_saver_adapter.dart` | Gravação em disco reusando a infraestrutura da visualização premium |
| `lib/features/assistant/domain/play_generated_image/play_generated_image.dart` | Modelo do artefato (bytes + metadados + `isMock`) |
| `lib/features/assistant/domain/play_generated_image/play_generated_image_inbox.dart` | Canal lateral de turno |
| `lib/features/assistant/domain/play_generated_image/play_image_generation_port.dart` | Porta que o Agent Core conhece |
| `lib/features/assistant/domain/play_generated_image/play_generated_image_saver.dart` | Porta de gravação + outcome (salvo/cancelado/falhou) |
| `lib/features/assistant/services/agent_core/generate_image_agent_tool.dart` | Handler do `generate_image` (prepare + handle) |
| `lib/features/assistant/presentation/play/play_generated_image_card.dart` | Bolha da imagem no chat (exibição + salvar) |
| `env.image.json.example` | Modelo do arquivo de configuração de imagem |
| `env.image.json` | Configuração local (não versionada) |

### Alterados

| Arquivo | Alteração |
|---|---|
| `lib/features/assistant/domain/tool_registry/play_tool_definition.dart` | `PlayToolCapability.generateImage` |
| `lib/features/assistant/domain/tool_registry/play_tool_registry.dart` | Ferramenta `generate_image` no catálogo |
| `lib/features/assistant/services/assistant_capabilities.dart` | Flag `canExecuteGenerateImage` |
| `lib/app/providers/agent_core_provider.dart` | Switch ligado, inbox única, porta, handler registrado |
| `lib/app/router/app_router.dart` | Injeta inbox + saver no `PlayPage` |
| `lib/features/assistant/presentation/play/play_page.dart` | Repassa inbox + saver ao painel |
| `lib/features/assistant/presentation/play/play_widgets.dart` | Painel/bolha de mensagem com a imagem e o saver |
| `lib/features/assistant/presentation/play/play_view_models.dart` | `generatedImages` no view model |
| `lib/features/assistant/presentation/play/play_pipeline_result.dart` + `play_pipeline_result_assembler.dart` | `generatedImages` no resultado do turno |
| `lib/features/assistant/presentation/play/play_local_pipeline.dart` | `take()`/`discard()` no fim do turno |
| `lib/features/assistant/presentation/play/play_conversation_controller.dart` | Threading da inbox + `generatedImages` na mensagem |
| `lib/features/visual_preview/providers/visual_preview_providers.dart` | Providers do saver e da porta |
| `lib/features/visual_preview/data/alibaba_cloud_placeholder_guard.dart` | Delega para a guarda compartilhada (API pública preservada) |
| `scripts/run_beta_macos.sh` / `scripts/build_beta_macos.sh` | Carregam `env.image.json` quando presente |

---

## 6. Testes

Novos (todos em `flutter test`, 84 casos, verdes):

| Arquivo | Cobre |
|---|---|
| `test/features/visual_preview/image_credential_guard_test.dart` | Sentinela de build, https real, credencial utilizável |
| `test/features/visual_preview/image_generation_settings_test.dart` | Provedor explícito, gate de custo, derivação de endpoint, tamanhos, estimativa |
| `test/features/visual_preview/openai_image_render_provider_test.dart` | Sucesso, host do backend (nunca `api.openai.com`), payload, truncamento, erros traduzidos, retentativa, timeout, resposta malformada |
| `test/features/visual_preview/play_image_generation_port_adapter_test.dart` | Falha fechada, Alibaba não substitui OpenAI, geração real, erro estruturado |
| `test/features/visual_preview/play_generated_image_saver_adapter_test.dart` | Nome de arquivo, salvo/cancelado/falhou |
| `test/features/assistant/domain/play_generated_image/play_generated_image_inbox_test.dart` | Depósito, retirada única, descarte |
| `test/features/assistant/services/agent_core/generate_image_agent_tool_test.dart` | Gate de custo visível, bloqueios distintos, `mutatesErp: false`, imagem sem bytes, exceção do provedor |
| `test/features/assistant/presentation/play/play_generated_image_card_test.dart` | Exibição real, aviso de preview, salvar, cancelar, falhar, bytes inválidos |

Atualizado: `test/features/assistant/domain/tool_registry/play_tool_registry_test.dart`
(a lista de escritas ganhou `visual.generateImage`).

Verificação executada (run definitivo, log em
`build/homolog107/full_suite_final.log`):

```
flutter analyze   → 0 erros
flutter test      → 6590 passaram, 20 pulados, 2 falhas — ambas de baseline
```

As 2 falhas são as de `agenda_new_event_flow_test.dart` já isoladas em
`build/homolog107/baseline-agenda-failure.txt`: reproduzem em worktree limpo, sem
nenhuma alteração desta tarefa, porque o teste deriva "HOJE"/"AMANHÃ" de
`DateTime.now()`. Nenhum arquivo tocado por IMG-1 participa desse fluxo.

Em runs anteriores o teste de DNS do `deepseek_agent_reasoner_test.dart` falhou
sob carga da suíte completa (passa em isolamento); no run definitivo ele passou.
O que importa é que a suíte não tem **nenhuma falha nova** — em particular,
`agent_core_mission_test.dart`, que antes acusava o catálogo de escritas por não
conhecer `visual.generateImage`, passa integralmente.

**Não executado na ocasião:** `deno test supabase/functions/djproai-image/djproai-image_test.ts`
(sem `deno` instalado nesta máquina). Naquele momento a função não tinha cobertura
executada localmente — apenas os testes Dart do contrato do cliente. Isso foi
resolvido em §8 (34 testes executados).

---

## Como habilitar a primeira geração real

Falta **um** passo, no servidor (o cliente já está pronto e configurado):

1. **Antes de tudo:** definir o *usage limit* do projeto OpenAI em
   platform.openai.com → Billing → Limits. O código tem teto **por solicitação**;
   o limite **agregado** existe apenas lá, fora deste repositório — e é a única
   proteção contra um loop de confirmações.

2. Publicar a Edge Function com a chave da OpenAI e o custo ligado:

   ```bash
   supabase functions deploy djproai-image
   supabase secrets set OPENAI_API_KEY=sk-...        # chave da API (não a do ChatGPT)
   supabase secrets set IMAGE_PAID_GENERATION=true   # gate autoritativo do servidor
   supabase secrets set IMAGE_MAX_COST_USD_PER_REQUEST=0.35   # opcional; este é o default
   supabase secrets set DJPROAI_SECRET=<mesmo token já usado pelo djproai-model>
   supabase secrets set DJPROAI_CORS_ORIGINS=<origens permitidas>
   ```

   > Isso só deve ser feito com autorização explícita de custo do Product Owner:
   > a partir daí cada imagem confirmada é cobrada na conta da API da OpenAI.
   > `DJPROAI_ENDPOINT` já aponta para o projeto e o endpoint de imagem é derivado
   > dele; `IMAGE_PAID_GENERATION` no cliente precisa virar `"true"` no
   > `env.image.json` para o botão de custo liberar a confirmação.

3. Rodar o app (`./scripts/run_beta_macos.sh`) e pedir uma imagem no DJ PRO AI.
   A função será declarada pronta quando essa imagem aparecer no chat.

> **Não é possível** substituir o passo 2 pela assinatura ChatGPT Go/Plus/Pro:
> o plano não autoriza geração de imagem em app externo (§2.4).


---

## 7. Escopo excluído (deliberadamente)

- Edição/variação de imagem de entrada (`/v1/images/edits`, máscaras,
  `input_fidelity`) — o caminho existe na API, mas não é necessário para o
  primeiro caso de uso e ampliaria o escopo de custo.
- Uso da assinatura ChatGPT (Go, Plus ou Pro) como fonte de geração — **não é
  possível** para imagem pelo caminho oficial (§2.3 e §2.4).
- Gerar mais de uma imagem por pedido (`n > 1`) — multiplicaria o custo sem
  decisão de produto.
- Substituir o Alibaba no chat — o adaptador permanece isolado e funcional na
  tela de visualização premium.
- Qualquer commit, push, merge ou publicação.

---

## 8. Correção dos bloqueios de ativação (sem ligar cobrança)

Nada nesta seção foi deployado, e `IMAGE_PAID_GENERATION` continua ausente no
servidor. O trabalho aqui é fechar os três bloqueios do checklist de ativação e
os defeitos que apareceram ao executar a suíte pela primeira vez.

### 8.1 Bloqueio A — `supabase/config.toml` sem a função

Sem a seção, o CLI aplica o default (`verify_jwt = true`) e o gateway Supabase
rejeita o `Bearer <DJPROAI_SECRET>` com 401 **antes** de a função rodar — a
autenticação própria da função ficaria inalcançável.

Adicionado `[functions.djproai-image] verify_jwt = false`, com o mesmo modelo de
auth do `djproai-model`, e o bloco de secrets documentado em comentário (sem
nenhum segredo no arquivo, que é versionado).

**Testado localmente:**
- `TOML parse: OK`; as três funções (`djproai-model`, `whatsapp-bridge`,
  `djproai-image`) declaram `verify_jwt = false`.
- `supabase functions serve` exige Docker, que não existe nesta máquina
  (`docker: command not found`, podman também não). A validação estrutural acima
  é o mais forte possível neste ambiente; o comportamento do gateway só é
  observável num deploy.

### 8.2 Bloqueio B — teste do gate inconsistente e nunca executado

O teste afirmava que `"TRUE"` deveria **desligar** o gate, mas
`isPaidGenerationEnabled` compara em minúsculas — logo `"TRUE"` **libera**.
O teste contradizia o contrato e falharia se rodasse.

Contrato decidido: **aceitar `true` sem distinção de caixa** (um operador que
escreve `TRUE` não fica desprotegido nem sem a feature). Os testes foram
reescritos em dois casos — o que libera (5 variações de caixa/espaço) e o que
recusa (`1`, `yes`, `sim`, `on`, `true!`, `false`, vazio, ausente).

**Runtime encontrado:** `deno` não estava no PATH; em `~/.deno/bin/deno` havia um
binário **arm64** numa máquina x86_64 (`bad CPU type`). Resolvido com
`npx -y deno` (2.9.6, x86_64) — runtime disponível, nenhuma instalação permanente.

### 8.3 Bloqueio C — allowlist de modelos + teto por solicitação

**Allowlist** (`allowedModels`): `gpt-image-1`, `gpt-image-1-mini`,
`gpt-image-1.5`. Valor desconhecido → `400 invalid_request`, sem chamar o
upstream, com a lista permitida em `details`. É constante de código, não env var:
um override em runtime admitiria um modelo que o teto não sabe precificar.

Ficaram **fora** (documentado em comentário): `gpt-image-2` / `2.5-*`,
`chatgpt-image-latest` (preço conhecido, tabela de tokens por tamanho não
verificada neste arquivo) e os legados `dall-e-*`. Adicionar um modelo é uma
linha na tabela de preço + uma na de tokens — e o teste de invariante falha até
as duas existirem.

**Teto por solicitação** (`IMAGE_MAX_COST_USD_PER_REQUEST`):
- default `defaultMaxCostUsdPerRequest = 0.35` = o pior caso da allowlist **com o
  prompt no limite** (`gpt-image-1` · `high` · `1024x1536` = 6 240 tokens ×
  $40/1M = US$ 0,24960 **mais** 32 000 chars ÷ 2 = 16 000 tokens × $5/1M =
  US$ 0,08 ⇒ ≈ US$ 0,32960), arredondado para cima — nenhum pedido legítimo é
  recusado, e o teto é um limite duro;
- valor ausente/inválido/não-finito/≤ 0 → **cai no default** (um erro de
  digitação nunca *remove* o limite);
- estourado → `400 cost_cap_exceeded` com `estimate_usd` e `cap_usd`, **antes**
  do upstream;
- `n` continua fixo em `1`: uma requisição aceita é uma imagem, sempre.
- **O teto abaixo do pior caso é seguro**: ele recusa a combinação com
  `cost_cap_exceeded` antes do upstream, em vez de permitir gasto acima do
  limite. Nunca subestima e aceita.

**Limite que ainda depende de configuração externa — declarado com honestidade:**
o teto é **por solicitação**. Não existe limite por dia, por mês nem por usuário
neste código, **e não existe rate limit** — o gate `IMAGE_PAID_GENERATION` é um
interruptor booleano, não uma cota. Ver §10 para o limite agregado e os controles
que faltam.

### 8.4 Defeitos de produção encontrados ao executar a suíte pela primeira vez

A suíte Deno nunca havia rodado; ao rodar, revelou três defeitos reais e um erro
meu de método.

**(a) Preflight `OPTIONS` lançava TypeError.** `new Response("ok", {status: 204})`
é inválido — 204 é status de corpo nulo. Toda chamada de navegador morreria num
500 não tratado antes do preflight terminar. Corrigido para `new Response(null,
…)`. Apps nativos não enviam preflight, então isso só atingiria chamadores web.

**(b) Erro de tipo no arquivo de teste** (`upstreamOk()()` chamado sem
argumentos) — outra consequência de nunca ter sido executado.

**(c) `OPENAI_IMAGES_URL` não era lida pelo servidor.** O campo está documentado
como "Override for tests; never set in production", mas o `Deno.serve` nunca o
lia do ambiente. Isso é **bom** — significa que o host do upstream não é
configurável por secret. Mas era acidental e indistinguível de um bug. Agora é
uma garantia explícita: a construção do env foi extraída para
`buildImageEnv(read)`, que deliberadamente **não** lê `OPENAI_IMAGES_URL`, e um
teste trava isso. Se fosse lida do ambiente, um erro de configuração mandaria a
`OPENAI_API_KEY` para um host arbitrário.

**(d) Erro de método meu, registrado.** Meu primeiro teste de integração por
shell setava `OPENAI_IMAGES_URL` esperando que o servidor a respeitasse — e
como não respeita, a chamada foi para `https://api.openai.com` de verdade,
rejeitada com **401 "Incorrect API key provided: sk-local***********-key"**.
Consequências: **nenhuma geração, nenhum custo, nenhum dado** (401 é recusa antes
de qualquer inferência, e a chave era fictícia). Mas foi um pedido de saída não
intencional e não deve se repetir. O teste foi reescrito para injetar o upstream
pelo parâmetro `env` de `handleRequest` (injeção de dependência), com mock local
e sem tocar a rede externa.

### 8.5 Arquivos desta correção

| Arquivo | Mudança |
|---|---|
| `supabase/config.toml` | seção `[functions.djproai-image] verify_jwt = false` + secrets documentados |
| `supabase/functions/djproai-image/index.ts` | allowlist de modelos; tabela de preço/tokens; `estimateCostUsd`; `maxCostUsdPerRequest`; gate `cost_cap_exceeded`; **fix do preflight 204**; `buildImageEnv` (não lê `OPENAI_IMAGES_URL`) |
| `supabase/functions/djproai-image/djproai-image_test.ts` | gate em dois casos (caixa); allowlist; teto; invariante preço↔tokens; `buildImageEnv`; fix do erro de tipo |
| `supabase/functions/djproai-image/djproai-image_integration_test.ts` | **novo** — integração com socket real e mock local |
| `docs/business-rules/quotes.md` | regras 1–10 da geração de imagem nos orçamentos |
| `test/features/quotes/quotes_do_not_generate_images_test.dart` | **novo** — regra 10 executável |
| `docs/tasks/IMG-1-GERACAO-IMAGEM-OPENAI.md` | esta seção + §2.4 (plano Go) |

Nada de `lib/` foi alterado nesta correção: o cliente já estava correto.

### 8.6 Resultado dos testes

```
npx -y deno test --allow-env --allow-net supabase/functions/djproai-image/
  → 34 passed | 0 failed     (27 unitários + 7 de integração com socket real)

flutter test test/features/quotes/quotes_do_not_generate_images_test.dart
  → 12 passed | 0 failed

flutter test test/features/visual_preview/image_generation_settings_test.dart
  → 21 passed | 0 failed

flutter test test/features/assistant/services/agent_core/generate_image_agent_tool_test.dart
  → 14 passed | 0 failed
```

### 8.7 Corrigido depois disso: a estimativa de custo subestimava

Achado na revisão do gate de custo, e vale registrar porque é exatamente o tipo
de erro que a regra de transparência deveria impedir.

`ImageGenerationSettings.estimatedCostUsdPerImage` é a tabela do formato
**quadrado** (1024×1024). O comentário afirmava que ela era "conservadora" por
ignorar retrato/paisagem — mas ela é o oposto: retrato/paisagem custam **mais**
(`low`: US$ 0,016 contra US$ 0,011, ~48% acima), então a tabela **subestima**
qualquer pedido não quadrado. Ou seja: o comentário descrevia como seguro um
número que, se o tamanho mudasse, faria o usuário confirmar vendo menos do que
pagaria.

O comportamento atual está **correto** — `GenerateImageAgentTool` sempre pede
1024×1024 (`defaultWidth`/`defaultHeight`), que é o único formato que a tabela
cobre. O que estava errado era a justificativa e o acoplamento implícito.

Correções:
- o comentário agora diz a verdade, com os números, e nomeia o acoplamento;
- um teste trava o formato pedido pelo handler, para que mudar o tamanho sem
  tornar a estimativa consciente do tamanho **falhe** em vez de passar em
  silêncio;
- um teste cruza a tabela do cliente com a do servidor (lê `outputTokensByQuality`
  × `outputUsdPerMillionTokens` de `index.ts`), para que a estimativa exibida e o
  teto avaliado não divirjam — as duas tabelas vivem em linguagens diferentes e
  nada além disso as amarravam.

### 8.8 Preservação verificada

Nada foi reiniciado nem sobrescrito:

| Recurso | Situação |
|---|---|
| Implementação IMG-1 (`lib/features/…`, 12 arquivos) | intacta — nenhuma alteração de `lib/` nesta rodada |
| Evidência HOMOLOG 107 (`build/homolog107/`) | intacta e não reescrita |
| `docs/handoffs/ESTADO-ATUAL-2026-10-09.md` | não alterado (a modificação listada no git status é anterior a esta task) |
| Banco real, app Official, backups, Betas | não tocados |
| Projeto Supabase compartilhado | não tocado — nenhum segredo, nenhum deploy |
| Git | nenhum commit, push, merge ou tag |

### 8.9 Testes que **não** podem rodar aqui — e por quê

| O que | Por que não roda |
|---|---|
| `supabase functions serve` (emular a Edge Function) | exige **Docker**, ausente nesta máquina (`podman` também). A validação de config é estrutural (parse do TOML); o comportamento do gateway só é observável num deploy. |
| Geração real de imagem | exigiria `OPENAI_API_KEY` + `IMAGE_PAID_GENERATION=true`, o que é **proibido** nesta etapa (custo). |
| `test/homologation/dj_pro_ai_*_real_model_test.dart` (13 casos) | exigem `--dart-define-from-file=env.beta.json`, ou seja credencial + **chamada paga** ao modelo. Deliberadamente **não executados**. |
| `test/homologation/quote_*_real_database_test.dart` (3 arquivos) | exigem a cópia do banco real no caminho esperado; já se pulam sozinhos (`skip:`), preservando o banco de origem. |
| Deploy da função / verificação pós-deploy | **proibido** nesta etapa (item 6). |

O `supabase` CLI existe (`/usr/local/bin/supabase`), mas sem Docker ele não
consegue subir o runtime local das funções.

---

## 9. Situação real da integração

**Pronta para ativar, deliberadamente desligada.**

| Camada | Estado |
|---|---|
| Cliente (porta, adapter, provider, card, saver) | **completo** e coberto por testes |
| Handler `generate_image` no Agent Core | **completo** — gate de custo em duas fases, `mutatesErp: false` |
| Edge Function `djproai-image` | **escrita e testada** (44 testes), **não deployada** |
| `supabase/config.toml` | corrigido (`verify_jwt = false`); **não aplicado** (sem deploy) |
| Gate de custo no servidor | `IMAGE_PAID_GENERATION` **ausente** = geração recusada (fail-closed) |
| Caminho oficial com o plano Go | **inexistente** (§2.4) |
| Orçamentos | **independentes** da geração, provado por teste (§ regra 10) |

Nenhuma imagem real foi gerada e exibida. A integração **não** está declarada
concluída — por definição, ela só se conclui com uma imagem efetivamente gerada
aparecendo no chat do DJ PRO AI.

### O único passo restante para testar a geração real

1. **Antes:** definir o *usage limit* do projeto OpenAI em platform.openai.com →
   Billing → Limits (o teto agregado; o código só limita por solicitação).
2. Autorizar o custo. Com isso:
   ```bash
   supabase functions deploy djproai-image
   supabase secrets set OPENAI_API_KEY=sk-...
   supabase secrets set IMAGE_PAID_GENERATION=true
   supabase secrets set DJPROAI_SECRET=<token já usado pelo djproai-model>
   ```
   E `IMAGE_PAID_GENERATION=true` no `env.image.json` do cliente.
3. Rodar o app e pedir **uma** imagem no DJ PRO AI.

Esse é o único passo, e ele é **exatamente o que esta etapa proibiu** (item 6):
deploy, segredo e chamada paga. Está pronto para execução sob autorização do
Product Owner.

---

## 10. Revisão de segurança da Edge Function

Revisão feita **sem deploy** — leitura do código, dos contratos e execução de
testes locais. O objetivo é declarar o que protege de verdade, o que não protege,
e o que falta antes de ligar a cobrança.

### 10.1 Autenticação: o que o segredo compartilhado é e não é

O item 2 do pedido é explícito: **não considerar o segredo embutido no aplicativo
um mecanismo seguro de autenticação**. Concordo, e o código e a documentação
passam a dizer isso sem eufemismo.

O que existe hoje: `Authorization: Bearer <DJPROAI_SECRET>`, comparado em tempo
constante (`constantTimeEqual`), fail-closed quando o segredo do servidor não
está configurado (503) e quando o header está ausente/errado (401).

**O que isso é:** uma prova de posse de um segredo **compartilhado por todas as
instalações**. Ele é compilado no binário (`--dart-define` a partir do
`env.image.json`) e é o mesmo que o `djproai-model` já usa.

**O que isso NÃO é:**
- **não é autenticação de usuário** — não há identidade, nem sessão, nem login;
- **não é autorização por usuário** — não existe "quem pode gastar quanto";
- **não é revogável por instalação** — para bloquear um cliente seria preciso
  trocar o segredo de todos;
- **não é secreto de fato** — quem extrair o binário (ou o `env.image.json` de um
  build) obtém o segredo e pode chamar a função **diretamente**, sem passar pelo
  aplicativo, sem confirmação de custo e sem a UI;
- **não protege contra uso indevido por um cliente legítimo** — um usuário do app
  pode repetir pedidos pagos.

Consequência prática: **contra um atacante que tenha o binário, a autenticação
não é uma barreira de custo.** Ela eleva o custo de um scan cego na internet e
nada além disso. Por isso as barreiras que realmente importam nesta função são o
gate desligado por padrão, o teto por solicitação e — obrigatoriamente — o
**limite de gasto do projeto OpenAI**, que é o único que não pode ser contornado
do lado do cliente.

**Fix estrutural (não implementado, precisa de decisão de produto):** trocar o
segredo compartilhado por **JWT do Supabase Auth** (`verify_jwt = true`),
identificando o usuário, e somar um **registro de cota por usuário** (tabela com
contagem de gerações/dia, checada antes do upstream). Isso dá identidade,
autorização, revogação individual e limite por usuário — coisas que a arquitetura
atual não tem como oferecer. Também elimina a necessidade do `DJPROAI_SECRET` no
binário.

### 10.2 Proteções implementadas

| Proteção | Onde | Verificada por |
|---|---|---|
| **Gate desligado por padrão** — gasto só com `IMAGE_PAID_GENERATION` exatamente `true` (caixa tolerada) | servidor | 2 testes unitários + 2 de integração |
| **Teto por solicitação** incluindo **prompt + imagem**, checado **antes** do upstream | servidor | teste que enumera 27 combinações no prompt máximo; teste de integração na rede |
| **Allowlist de modelos** — recusa antes do upstream, sem adivinhar; constante de código, não env | servidor | 3 testes unitários + integração |
| **Allowlist de tamanho/qualidade** — nada é inventado | servidor | 2 testes |
| **`n` fixo em 1** — uma requisição aceita é uma imagem | servidor | asserção no payload enviado |
| **Ordem auth → gate → chave → custo → upstream** — nenhum gasto em backend desligado | servidor | testes de ordem |
| **Auth fail-closed** + comparação em tempo constante | servidor | testes de bearer ausente/errado/não configurado |
| **CORS restrito à allowlist** (só navegador; nativo não envia `Origin`) | servidor | 2 testes |
| **Limite de corpo (200 kB) antes de parsear**, com re-checagem do corpo computado | servidor | 2 testes (inclui `Content-Length` mentiroso) |
| **Timeout de upstream (170 s)**, abaixo do timeout do cliente, com erro distinguível | servidor | teste unitário |
| **Nunca logar** chave, prompt ou bytes de imagem | servidor | teste que varre respostas de erro por segredo e chave |
| **Truncamento de mensagem do provedor** (300 chars) | servidor | teste |
| **`OPENAI_IMAGES_URL` não é lida do ambiente** — host do upstream não é configurável | servidor | 2 testes + integração |
| **Fail-closed no cliente** — sem configuração/autorização, erro estruturado, **sem** preview enganoso | cliente | testes do adapter |
| **Confirmação de custo em duas fases** no chat | cliente | 5 testes |
| **Imagem não muta o ERP** (`mutatesErp: false`) | cliente | 3 testes |
| **Orçamento independente de imagem** | ambos | 12 testes |

### 10.3 Limite rígido de gastos no projeto OpenAI (como configurar)

O código limita **uma** solicitação. O limite **agregado** só existe no painel da
OpenAI, fora deste repositório — e é o que impede que muitos pedidos pequenos
somem uma conta grande. **Configurar antes de ligar o gate.**

1. **Projeto dedicado.** platform.openai.com → *Projects* → criar um projeto
   exclusivo para geração de imagem. A chave (`OPENAI_API_KEY`) pertence a ele.
   Isolar por projeto faz o limite valer só para esta feature — uma chave
   comprometida não alcança o resto da conta, e o bloqueio por limite não afeta
   outros usos.
2. **Limite mensal (hard limit).** *Settings → Limits* → **Monthly budget**.
   Escolher o valor máximo aceitável de perda num mês ruim. Onde o limite é
   *hard*, ao atingi-lo a API devolve erro — é o que transforma o pior caso em um
   número conhecido.
3. **Alertas.** Definir *notification threshold* abaixo do limite (ex.: 50% e
   80%) com e-mail para uma caixa monitorada — é o aviso **antes** de bater no
   teto.
4. **Limitar o modelo.** *Limits → allowed models* → permitir apenas
   `gpt-image-1`, `gpt-image-1-mini` e `gpt-image-1.5`. Reduz a superfície a
   exatamente o que a allowlist do código aceita.
5. **Confirmar o comportamento do limite.** Com **prepaid credits**, o teto é o
   próprio saldo: ao acabar, a API recusa. Com **postpaid**, o *monthly budget* é
   o controle. Conferir o estado da conta no painel em vez de presumir.
6. **Chave separada por ambiente.** Nunca reutilizar a chave de outro produto, e
   nunca colocar a chave no repositório ou no cliente.

**Controles adicionais necessários para impedir abuso** (nenhum implementado —
são a lacuna real, e nenhum deles é resolvido por configuração da OpenAI):

| Lacuna | Risco | Correção recomendada |
|---|---|---|
| **Sem rate limit** | um cliente com o segredo (ou um binário extraído) faz N pedidos seguidos; cada um respeita o teto, o total não | limitar por chave/usuário por janela de tempo (tabela + contador, ou o rate limit do gateway) |
| **Sem cota por usuário** | impossível dizer quanto cada usuário gastou; impossível bloquear o abusador sem bloquear todos | identidade via Supabase Auth + tabela de consumo por usuário/dia |
| **Segredo compartilhado** | não revogável individualmente; extraível do binário | JWT do Supabase Auth no lugar do bearer estático |
| **Sem auditoria** | não há registro de quem pediu o quê (só o painel da OpenAI vê o total) | registrar `user_id`, timestamp e custo estimado por geração |
| **Gate é booleano** | não há "ligado com cota" — só ligado ou desligado | trocar o booleano por cota quando houver identidade |

Enquanto as lacunas acima existirem, a postura correta é: **gate desligado** ou
**ligado com o limite mensal do projeto já configurado**, tratando a feature como
recurso de uso interno/limitado, não aberto a todos os clientes.

### 10.4 Achado corrigido: o teto não limitava o custo total da solicitação

O item 3 pede verificar se o teto de US$ 0,25 é aplicado no servidor e se todas as
combinações permitidas o respeitam. A verificação encontrou um problema real.

**O que estava certo:** o teto era aplicado no servidor, antes do upstream, e
todas as combinações de modelo × qualidade × tamanho respeitavam US$ 0,25 — o pior
caso era `gpt-image-1` · `high` · `1536x1024` = 6 208 tokens × $40/1M =
**US$ 0,2483**, dentro do limite por uma margem de **US$ 0,0017**.

**O que estava errado:** o cálculo somava **apenas os tokens de imagem de saída**.
Mas um pedido é cobrado em duas parcelas, e a segunda foi ignorada:

> Texto (entrada) — **$5 / 1M tokens** (o prompt)
> Imagem (saída) — $40 / 1M tokens
> — [documentação oficial do `gpt-image-1`](https://developers.openai.com/api/docs/models/gpt-image-1)

Com `maxPromptChars = 32 000` e ~2 chars/token, o prompt pode chegar a 16 000
tokens ⇒ **$0,08** de custo de entrada. O custo real do pior caso era
**≈ US$ 0,33**, e não US$ 0,2483. Ou seja: o teto **não limitava a solicitação** —
limitava a sua maior parcela. Um chamador com prompt longo gastaria acima do
número que o teto alegava permitir. (Para o app o impacto é pequeno, porque ele
pede 1024×1024 · `medium` com prompt curto; mas o teto existe justamente para o
caso em que o cliente **não** é bem-comportado.)

**Correção:**
- `estimateCostUsd` passou a somar **imagem de saída + prompt como texto de
  entrada**, com a tabela oficial de texto por modelo (`$5` / `$2` / `$5` por 1M);
- `charsPerTextToken = 2` documentado como pessimista de propósito (superestima os
  tokens, que é o lado seguro para um limite de gasto);
- o default passou de **0,25 → 0,35**, igual ao novo pior caso arredondado
  (US$ 0,24960 + US$ 0,08 = US$ 0,32960). A invariante é a mesma — *"o default é o
  pior caso da allowlist, então nada legítimo é recusado e o teto continua duro"*;
  só a aritmética ficou completa;
- um teste **enumera as 27 combinações com o prompt no limite** e falha se alguma
  exceder o default (e também se o default ficar frouxo, > 10% acima do pior caso);
- um teste de **integração pela rede** prova que o prompt conta: com cap 0,05, um
  pedido de prompt curto passa (200) e o de prompt máximo é recusado (400) **sem
  tocar o upstream**;
- a estimativa **exibida ao usuário** no cliente continua sendo a da imagem
  quadrada (referência), e o comentário agora diz que ela não inclui o prompt —
  cobrado à parte, em fração de centavo para prompts reais.

### 10.5 Outros achados desta revisão

| Achado | Gravidade | Ação |
|---|---|---|
| Comentário dizia "roda antes do *credential check*" quando o gate roda **depois** da auth | baixa (comentário falso, não bug) | corrigido: o comportamento (auth → gate → chave) está certo e agora está descrito certo |
| Corpo sem limite antes do parse — `req.json()` materializa tudo em memória | média (exaustão do isolate) | corrigido: limite de 200 kB checado antes, com re-checagem do corpo computado |
| `fetch` do upstream sem timeout | média (invocação presa) | corrigido: 170 s, abaixo dos 180 s do cliente, com erro distinguível |
| `server_missing_credential` (503) vs `unauthorized` (401) revela se o segredo está configurado | baixa (info disclosure) | aceito e documentado: um atacante sem o segredo já não consegue gastar |
| CORS não se aplica a clientes nativos (sem `Origin`) | baixa, por desenho | documentado — CORS não é fronteira de segurança, é controle de navegador |

### 10.6 Riscos residuais (declarados, não resolvidos)

1. **Segredo compartilhado não é autenticação de usuário** (§10.1). É o risco
   principal. Mitigação hoje: gate desligado + teto por solicitação + limite
   mensal do projeto. Fix real: Supabase Auth + cota por usuário.
2. **Sem rate limit e sem cota por usuário.** Nada impede um cliente de repetir
   pedidos. O único freio agregado é o limite da OpenAI.
3. **Chave da OpenAI e segredo podem ser comprometidos juntos** no servidor;
   mitigação: projeto dedicado na OpenAI e rotação do segredo.
4. **A tabela de preços é um retrato datado.** Se a OpenAI mudar preços, o teto
   fica incorreto até a tabela ser atualizada. Não há verificação automática de
   preço.
5. **`charsPerTextToken = 2` é uma estimativa.** Um texto que tokenize ainda pior
   (base64 dentro do prompt, por exemplo) teria mais tokens do que o previsto; o
   limite de 32 000 chars segue respeitado, mas o custo de entrada real poderia
   superar a estimativa em algum caso patológico.
6. **Sem Docker nesta máquina**, o comportamento do gateway Supabase
   (`verify_jwt = false`) só é observável num deploy — validado apenas
   estruturalmente (parse do TOML).
7. **O `OPENAI_IMAGES_URL` de teste não existe em produção**, o que é correto,
   mas significa que a integração com a **API real** nunca foi exercitada de
   verdade — só contra o mock local.

### 10.7 Verificação desta etapa

```
npx -y deno test --allow-env --allow-net supabase/functions/djproai-image/
  → 44 passed | 0 failed     (37 unitários + 7 de integração com socket real)
```

Nenhum deploy, nenhum segredo configurado, `IMAGE_PAID_GENERATION` continua
ausente, nenhuma chamada paga, nenhum commit, nenhuma homologação sobrescrita.

---

## 11. Revisão final de execução (15/10/2026)

Revisão orientada à execução, com o objetivo de fechar o caminho
"gerar → exibir" e não de reabrir o que já estava resolvido. Quatro perguntas,
quatro respostas, e **um** defeito real corrigido no caminho de exibição.

### 11.1 O que falta para gerar e exibir uma imagem real

**Nada de código.** O trajeto está inteiro e verificado ponta a ponta:

    handler `generate_image`  →  PlayGeneratedImageInbox (canal lateral de turno)
      →  PlayLocalPipeline._agentCoreReply (`take()`)
      →  PlayPipelineResult.generatedImages
      →  PlayPipelineResultAssembler → PlayMessageViewModel.generatedImages
      →  PlayGeneratedImageCard, renderizado acima do texto da mesma mensagem

O que falta é exclusivamente **configuração de credencial e autorização
financeira** (§11.4). Os scripts `run_beta_macos.sh` e `build_beta_macos.sh` já
repassam `--dart-define-from-file=env.image.json` quando o arquivo existe
(verificado nesta etapa), então não há elo de build faltando.

### 11.2 Achado e correção: imagem órfã podia ser anexada ao turno seguinte

**Defeito real, corrigido nesta etapa.**

A imagem é retirada do canal lateral em **um único ponto** (`_agentCoreReply`).
Se o Agent Core rodasse, executasse a geração e depositasse a imagem, mas a
resposta do turno **não** lhe pertencesse (`ownsReply == false`, e o turno
seguisse para a camada de resposta seguinte), a retirada nunca acontecia: a
imagem permanecia pendente na caixa e seria anexada à mensagem de um turno
**posterior**. O usuário veria a imagem de um pedido antigo colada em outra
resposta — exatamente o que o próprio contrato de `PlayGeneratedImageInbox`
declara proibido ("uma imagem nunca é anexada a duas mensagens").

Correção em `lib/features/assistant/presentation/play/play_local_pipeline.dart`:
no ramo em que o cérebro rodou mas não é dono da resposta, a caixa é
**descartada** (`discard()`), garantindo que uma imagem só exista na mensagem do
turno que a produziu.

Testes novos —
`test/features/assistant/presentation/play/play_generated_image_attachment_test.dart`
(3 testes, todos passando):

| Cenário | Invariante provada |
|---|---|
| Turno **não** possuído pelo cérebro | a imagem pendente é descartada; `result.generatedImages` vazio |
| Turno possuído pelo cérebro | a imagem é anexada à própria mensagem e a caixa zera |
| Pipeline sem caixa | comportamento inalterado (compatibilidade) |

### 11.3 A autenticação da Edge Function é segura para um app distribuído?

**Não — e isso está declarado, não escondido.** `DJPROAI_SECRET` é um segredo
**compartilhado** por todas as instalações e viaja no bundle do app: é um teste
de posse, **não** autenticação de usuário. Não é por usuário, não é revogável
por instalação, e quem lê o bundle extrai o segredo e chama a função direto.
Não existe, portanto, autorização nem cota por usuário neste ponto.

O que ela ainda assim garante: rejeição fail-closed de bearer ausente/inválido
(comparação em tempo constante), CORS restrito por allowlist, `n` fixo em 1, e
nenhum vazamento de chave/prompt/bytes em log ou resposta de erro. Serve para
elevar a barreira contra varredura cega na internet — nada além disso.

O plano de substituição (Supabase Auth JWT + ledger de cota por usuário) está em
§10.1. Enquanto ele não existir, **a barreira financeira real é o limite de
gastos do projeto OpenAI** (§10.3), não esta autenticação.

### 11.4 O limite de custo é realmente aplicado no servidor?

**Sim, e antes de qualquer gasto.** Quatro camadas independentes, todas
fail-closed, dentro da função:

1. `IMAGE_PAID_GENERATION` precisa ser exatamente `true` no **servidor** — sem
   isso a resposta é `403 paid_generation_disabled`, **antes** de checar a
   credencial e **antes** de qualquer chamada upstream;
2. o modelo precisa estar na allowlist precificada (`allowedModels`), então toda
   solicitação que sai da função tem custo **conhecido**;
3. `estimateCostUsd(model, size, quality, prompt.length)` — **tokens da imagem
   somados ao prompt cobrado como texto de entrada** — precisa caber em
   `IMAGE_MAX_COST_USD_PER_REQUEST` (padrão `$0.35`), senão `400
   cost_cap_exceeded`;
4. `n` fixo em 1: uma solicitação aceita é uma imagem, sempre.

O que **não** é limitado aqui: o gasto **agregado** (dia/mês) e a quantidade de
solicitações por chamador — não há rate limit. Isso só existe no limite de
gastos do projeto OpenAI (§10.3).

### 11.5 O menor caminho seguro para testar uma única imagem

1. Definir o *usage limit* do projeto OpenAI em platform.openai.com → Billing →
   Limits (o teto agregado que o código não dá).
2. Com autorização financeira explícita, publicar e configurar:
   ```bash
   supabase functions deploy djproai-image
   supabase secrets set OPENAI_API_KEY=sk-...
   supabase secrets set IMAGE_PAID_GENERATION=true
   supabase secrets set DJPROAI_SECRET=<mesmo token já usado pelo djproai-model>
   ```
3. No cliente, `env.image.json` com `IMAGE_PROVIDER=openai`,
   `IMAGE_PAID_GENERATION=true` e o endpoint do mesmo projeto Supabase.
4. Rodar o app e pedir **uma** imagem, por comando explícito, com o custo
   estimado visível no chat. Orçamento e PDF continuam sem gerar imagem nenhuma
   (provado por `quotes_do_not_generate_images_test.dart`, 12 testes).

Nada disso foi executado: exige autorização financeira e está fora do que esta
etapa permitiu.

### 11.6 Verificação desta etapa

```
flutter analyze
  → 0 avisos nos arquivos alterados (186 issues pré-existentes no restante do repo)

flutter test test/features/assistant/presentation/play/
              test/features/assistant/domain/play_generated_image/
              test/features/assistant/services/agent_core/generate_image_agent_tool_test.dart
              test/features/visual_preview/
              test/features/quotes/quotes_do_not_generate_images_test.dart
  → 958 passed | 5 skipped | 0 failed
     (inclui os 3 testes novos de anexação de imagem)

flutter test ... play_generated_image_attachment_test.dart
  → 3 passed | 0 failed
```

**Testes Deno não reexecutados nesta etapa** por limitação do ambiente: o shell
disponível roda sob Rosetta (`uname -m` → `x86_64`) e o binário do Deno é
`arm64` (`bad CPU type in executable`). Nenhum arquivo do backend foi tocado
nesta etapa — `mtime` de `index.ts` e dos testes segue em 14/10 23:44–23:49 —
portanto o resultado anterior (44 passed | 0 failed) permanece válido.

---

## 12. Congelamento (15/10/2026)

A etapa foi **encerrada por decisão do responsável pelo OPPER PRO**. Este
documento é o registro oficial do congelamento:

- **Estado:** CONGELADO para futura atualização. **NÃO concluído** (nenhuma
  imagem real foi gerada ou exibida) e **reservado para avaliação futura**.
- **Motivo:** custo da API de imagem e ausência de caminho oficial adequado para
  usar a assinatura ChatGPT Go na integração (§2.4).
- **Preservação:** código, testes, documentação, evidências da HOMOLOG107 e as
  demais alterações da etapa foram mantidos. Nada foi apagado nem revertido em
  massa.
- **Nada foi ativado:** sem deploy, sem segredos, sem cobrança, sem chamadas
  pagas, sem commit/push/merge, com o app oficial, o banco real e as
  homologações intactos.
- **Alternativa operacional atual:** o DJ PRO AI pode preparar prompts
  descritivos para o usuário copiar e usar no ChatGPT, fora do aplicativo. Nenhuma
  nova integração foi implementada nesta etapa.
- **Para retomar:** exige nova autorização explícita do responsável. O caminho de
  ativação permanece o da seção
  [Como habilitar a primeira geração real](#como-habilitar-a-primeira-geração-real).

**Prioridade retomada:** conclusão da integração do **WhatsApp** no OPPER PRO.





