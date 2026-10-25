# D1 — WhatsApp Bridge (relé Cloud API ↔ EventPRO)

**Data:** 10/09/2026
**Branch:** `recovery/eventpro-congelado-aprovado`
**Status:** **IMPLEMENTADO · DEPLOYADO · HOMOLOGADO em runtime ✅** — *bloqueado na Meta* (ver §9).

**Commit do D1:** `dea88cf` — `feat(whatsapp): persistir bridge e integração WhatsApp D1`.

**Projeto Supabase:** `wgexpqutirvviwotzqum` (EventPRO Beta).

---

## 1. Objetivo

Dotar o EventPRO de um canal WhatsApp oficial (Meta Cloud API) **sem** mover o
ERP para a nuvem. O EventPRO continua **local-first**: o Supabase recebe apenas
uma **caixa de entrada de relé**, e a Edge Function `whatsapp-bridge` faz a
ponte entre a Meta e o app.

```text
WHATSAPP (cliente)
      ↓
META CLOUD API
      ↓  webhook assinado (HMAC-SHA256)
┌──────────────────────────────────────────┐
│  EDGE FUNCTION  whatsapp-bridge           │
│  · valida assinatura + verify token       │
│  · persiste inbox no Supabase             │
│  · encaminha respostas à Graph API        │
└──────────────────────────────────────────┘
      ↓  /inbox · /reply · /processed  (Bearer BRIDGE_API_KEY)
APLICATIVO EVENTPRO (local-first)
      ↓
BANCO LOCAL (Drift/SQLite) — histórico das interações
```

Nenhum dado de negócio do ERP (clientes, orçamentos, financeiro) trafega ou é
armazenado no Supabase por causa do D1.

---

## 2. Arquitetura do bridge

| Componente | Caminho | Papel |
|---|---|---|
| Edge Function | `supabase/functions/whatsapp-bridge/index.ts` | Relé: webhook, inbox, reply, processed |
| Testes da função | `supabase/functions/whatsapp-bridge/whatsapp-bridge_test.ts` | Testes Deno/TS com store em memória |
| Migration | `supabase/migrations/20260827170000_whatsapp_bridge.sql` | Tabelas do relé + RLS |
| Config CLI | `supabase/config.toml` | `verify_jwt = false` + comentários dos secrets |
| Feature Flutter | `lib/features/whatsapp/` | Tela, cliente HTTP, providers, serviços |
| Testes Flutter | `test/features/whatsapp/` | 44 testes (ver §10) |

> **Pendência conhecida do `supabase/config.toml`:** o arquivo declara **duas**
> funções — `[functions.djproai-model]` (escopo **D0/C5**) e
> `[functions.whatsapp-bridge]` (escopo **D1**). Ao versionar o `config.toml`
> como parte da Fase 3, a pasta `supabase/functions/djproai-model/` permaneceu
> **fora** do versionamento por pertencer a outra etapa. Em um clone limpo,
> portanto, o bloco `[functions.djproai-model]` fica sem diretório
> correspondente. Isso **não** afeta o D1 (que só usa o bloco
> `whatsapp-bridge`, cuja pasta já está versionada) e **não** quebra
> `db push`/deploy do bridge. Fica registrado como **pendência da Fase D0**:
> versionar `supabase/functions/djproai-model/**` junto.


**Injeção de dependência:** a persistência é abstraída por `WhatsappStore`.
Em produção usa `createSupabaseStore()` (REST + service-role); nos testes usa um
fake em memória — nenhum teste toca a rede.

**Runtime:** Deno. O `Deno.serve` é protegido por guarda (`denoGlobal?.serve`)
para permitir carregar/testar o módulo fora do Deno.

**Versão da Graph API:** `https://graph.facebook.com/v26.0` (constante
`metaMessagesUrl`). A versão foi **fixada explicitamente na v26.0** (Fase 1 —
higiene técnica), substituindo a v20.0 — que a Meta **remove em 24/09/2026** —
e eliminando a dependência do *auto-upgrade* implícito. Ver §14 (higiene).

---

## 3. Rotas existentes

Prefixo: `/functions/v1/whatsapp-bridge`

| Método | Rota | Consumidor | Autenticação |
|---|---|---|---|
| `GET` | `/` | Meta (webhook verification) | `hub.verify_token` = `WHATSAPP_VERIFY_TOKEN` |
| `POST` | `/` | Meta (webhook delivery) | `X-Hub-Signature-256` (HMAC-SHA256) |
| `GET` | `/inbox?limit=N` | App | `Authorization: Bearer <BRIDGE_API_KEY>` |
| `POST` | `/reply` | App | `Authorization: Bearer <BRIDGE_API_KEY>` |
| `POST` | `/processed` | App | `Authorization: Bearer <BRIDGE_API_KEY>` |
| `OPTIONS` | `*` | Navegador | CORS preflight (allowlist) |

**Limites e validações**

- `GET /inbox`: `limit` entre 1 e 50 (padrão 20).
- `POST /processed`: `messageIds` com 1..200 ids.
- `POST /reply`: `to` deve casar `^[0-9]{8,15}$`; `text` com 1..4096 caracteres.
- Webhook: corpo limitado a **256 KB**; payload maior → `413`.
- Rota desconhecida → `404`; método errado → `405`.

**Códigos de erro relevantes**

| Código | HTTP | Origem |
|---|---|---|
| `cors_forbidden` | 403 | Origem fora da allowlist |
| `verification_failed` | 403 | Verify token divergente |
| `invalid_signature` | 401 | HMAC do webhook inválido |
| `unauthorized` | 401 | Bearer ausente/inválido |
| `server_missing_credential` | 503 | `BRIDGE_API_KEY` ou credenciais Meta ausentes |
| `provider_unavailable` | 502 | Falha de rede até a Graph API |
| `invalid_token` / `rate_limited` / `provider_error` | 502 | Recusa da Graph API (401/403 · 429 · outros) |

---

## 4. Autenticação

Três fronteiras distintas, todas **fail-closed**:

1. **Webhook (Meta → bridge)** — `X-Hub-Signature-256` validado por HMAC-SHA256
   sobre o **corpo bruto**, com `WHATSAPP_APP_SECRET`. Implementação própria e
   determinística (`hmacSha256Hex`, SHA-256 FIPS 180-4 / HMAC RFC 2104) para não
   depender de WebCrypto. Sem `WHATSAPP_APP_SECRET` configurado → **sempre
   rejeita**.
2. **Verificação do webhook (Meta → bridge)** — comparação de
   `hub.verify_token` com `WHATSAPP_VERIFY_TOKEN`.
3. **App → bridge (`/inbox`, `/reply`, `/processed`)** —
   `Authorization: Bearer <BRIDGE_API_KEY>`.

**Comparação em tempo constante:** `constantTimeEqual()` é usado em todas as
comparações de segredo (Bearer e verify token), e retorna `false` de imediato se
os comprimentos divergirem. Presença do header nunca é tratada como
autorização.

**`verify_jwt = false`:** intencional. Webhooks da Meta não carregam JWT do
Supabase, e o app autentica com o próprio `BRIDGE_API_KEY`. A validação é feita
integralmente pela função.

---

## 5. Persistência

Somente **duas** tabelas, ambas de relé (não são dados de ERP):

**`public.whatsapp_conversations`**

| Coluna | Tipo | Observação |
|---|---|---|
| `id` | `uuid` PK | |
| `contact_identifier` | `text not null unique` | `wa_id` normalizado (só dígitos) |
| `state` | `text` | `open` \| `closed` (check) |
| `created_at` / `updated_at` | `timestamptz` | |

**`public.whatsapp_messages`**

| Coluna | Tipo | Observação |
|---|---|---|
| `id` | `uuid` PK | |
| `conversation_id` | `uuid` FK | `on delete cascade` |
| `wamid` | `text not null unique` | **chave de idempotência** |
| `direction` | `text` | `inbound` \| `outbound` (check) |
| `message_type` | `text` | `text` \| `button` \| … |
| `content` | `text` | corpo usado no processamento |
| `from` | `text` | `wa_id` do remetente (só inbound) |
| `timestamp` | `bigint` | epoch **segundos** da Meta |
| `status` | `text` | `pending` \| `processed` \| `sent` \| `failed` (check) |
| `processed_at` | `timestamptz` | |
| `created_at` | `timestamptz` | |

Índices: `conversation_id`, `wamid`, e composto
`(direction, status, created_at)` — que serve exatamente a query do `/inbox`.

**RLS:** `enable row level security` nas duas tabelas, **sem nenhuma policy**.
Portanto `anon`/`authenticated` têm **zero** acesso. Só a Edge Function acessa,
server-side, com a `service_role` (que ignora RLS por design). **O app Flutter
nunca fala com o Supabase diretamente e nunca recebe a `service_role`.**

**Acesso ao banco:** via REST (`/rest/v1/...`) com `apikey` + `Bearer`
service-role, header `Prefer: return=representation`.

**Privacidade em logs:** `maskPhone()` reduz o número a `67****2033`-like. Logs
nunca contêm mensagem completa nem telefone completo — apenas contadores
(`accepted=`, `skipped=`, `status=`).

**Espelho local:** o app mantém o histórico em `WhatsAppInteractions`
(Drift/SQLite, com `wamid` único e índice por `createdAt`), permitindo a tela
WhatsApp funcionar offline.

---

## 6. Idempotência

Duas camadas independentes:

1. **Na ingestão (`POST /` webhook)** — antes de inserir, o bridge chama
   `findMessageByWamid(wamid)`. Se já existe, **ignora** (`continue`) e não conta
   como aceito. Protege contra **redelivery da Meta**, que é esperado e
   frequente.
2. **No banco** — `wamid text not null unique` na tabela, garantindo a
   invariante mesmo sob concorrência (a aplicação não é a única linha de
   defesa).

**Eventos não-mensagem** (status updates, echoes) são reconhecidos com
`{ ok: true, accepted: 0 }` e **não** persistem nada — evita poluir o inbox.

**Outbound:** ao responder, o bridge grava um `wamid` sintético
(`out-<ts>-<uuid>`) para manter a unicidade sem colidir com ids da Meta.

**Contagem observável:** o retorno do webhook expõe `accepted`; a diferença
`inbound.length - accepted` é o número de descartes por idempotência.

---

## 7. Configuração do app

O app lê apenas **duas** variáveis, injetadas em tempo de compilação via
`--dart-define-from-file=env.beta.json`:

| Variável | Conteúdo | É segredo? |
|---|---|---|
| `WHATSAPP_BRIDGE_ENDPOINT` | URL pública da função | **Não** |
| `WHATSAPP_BRIDGE_KEY` | `BRIDGE_API_KEY` (64 hex) | **Sim** |

Lidas por `String.fromEnvironment` em
`lib/features/whatsapp/providers/whatsapp_bridge_config_provider.dart`, expostas
por `WhatsAppBridgeConfig`:

```dart
bool get isConfigured => endpoint.isNotEmpty && apiKey.isNotEmpty;
```

Sem configuração, o app falha de forma **determinística e silenciosa para o
usuário** (fallback), sem jamais cair para uma chave hardcoded.

**Referência versionada:** `env.beta.json.example` documenta as duas chaves (com
valores vazios para a chave secreta). O `env.beta.json` real é **gitignored**.

**Fluxo oficial de execução:** `scripts/run_beta_macos.sh`, que adiciona
`--dart-define-from-file=env.beta.json` quando o arquivo existe e avisa quando
não existe.

> ⚠️ **Nota de segurança operacional:** `--dart-define-from-file` materializa os
> valores como **argumentos de linha de comando** do processo de build
> (`-DWHATSAPP_BRIDGE_KEY=...`). Eles são portanto visíveis a `ps`/`pgrep -l`
> na máquina local durante o build. Isso já causou uma exposição real (ver §12).
> Não executar `ps aux`/`pgrep -l` durante builds com segredos.

---

## 8. Estado atual da Meta

> ⚠️ **SUPERSEDIDO em 15/10/2026 por §18.** Os IDs `1037221512554919` (WABA) e
> `1360672767125860` (Phone Number ID) registrados abaixo **não existem mais** na
> Meta. Valores correntes confirmados: WABA `1804723044302346` e Phone Number ID
> `1287165577816965`. A tabela permanece como registro histórico de 09/2026.

Levantamento read-only via Graph API:

| Item | Valor | Situação |
|---|---|---|
| Business Portfolio | `2272243830260561` — *Eventpro* | ✅ |
| WABA | `1037221512554919` — *Eventpro* | ✅ Localizada |
| App | `1061129130067263` — *EventPRO* | ✅ Pertence ao portfólio |
| Phone Number ID | `1360672767125860` | ⚠️ Bloqueado |
| Número | `+55 67 9257-2033` | ⚠️ |
| App inscrito na WABA | `subscribed_apps` retorna o App | ✅ **Corrigido** |
| `platform_type` | **`ON_PREMISE`** | ❌ Bloqueador |
| `is_on_biz_app` | **`true`** | ❌ Bloqueador |
| `code_verification_status` | `NOT_VERIFIED` | ⚠️ |
| "Ativos conectados" (Business Suite) | *Nenhum ativo conectado* | ℹ️ Cosmético — **não** é a causa |

**Sobre "Ativos conectados: Nenhum":** verificado que **não** é a causa raiz.
Reflete apenas que o vínculo App↔WABA não foi criado pelo onboarding visual da
Meta (API Setup / Embedded Signup). O vínculo programático correto
(`POST /{WABA_ID}/subscribed_apps`, já executado com sucesso) é o que a Meta
documenta para webhooks e é suficiente para o Cloud API. A Meta não expõe
endpoint Graph API equivalente àquele conceito de UI.

---

## 9. Bloqueio `ON_PREMISE` → `CLOUD_API`

**Sintoma:** a chamada `POST /{PHONE_NUMBER_ID}/register` retorna:

```json
{ "error": { "code": 100,
  "message": "Register endpoint is not available for SMB businesses." } }
```

**Causa confirmada:** o número está **em uso no WhatsApp Business App**
(`is_on_biz_app: true`) e provisionado como `platform_type: ON_PREMISE`. Números
SMB nesse estado **não** podem ser registrados via `/register`.

**Rotas oficiais da Meta — apenas duas:**

| Rota | Natureza | Aplicável aqui |
|---|---|---|
| *Delete my account* (no Business App) | **Destrutiva** | ❌ Proibida |
| *Onboarding via parceiro* (Embedded Signup / Tech Provider) | Não destrutiva | Requer parceiro |
| Coexistence (Embedded Signup v4) | Não destrutiva | Requer Tech Provider |

**Conclusão:** **não existe caminho self-serve, oficial e não destrutivo** para
mover este número de `ON_PREMISE`/Business App para 100% Cloud API. As
alternativas exigem intervenção da Meta (suporte) ou de um Tech Provider.

**Caminho de suporte escolhido:** abrir caso pelo **WhatsApp Business App do
celular** (*Configurações → Ajuda → Fale conosco*), canal oficial para números
SMB. O *Direct Support* do Business Suite **não está habilitado** para este
portfólio (retorna 404) por ser uma conta self-serve, não parceira/enterprise.

---

## 10. O que já foi homologado

| Etapa | Evidência |
|---|---|
| Migration aplicada | `supabase db push` executado no projeto `wgexpqutirvviwotzqum` |
| Tabelas + RLS | `whatsapp_conversations` / `whatsapp_messages` criadas, RLS sem policies |
| Edge Function deployada | `supabase functions deploy whatsapp-bridge` → `ACTIVE` |
| Secrets configurados | 5 secrets presentes (`secrets list`); `BRIDGE_API_KEY` rotacionado |
| Testes Flutter | **44/44 aprovados** em `test/features/whatsapp/` |
| Testes da função | `whatsapp-bridge_test.ts` (store em memória) |
| Commit do D1 | `dea88cf` (commit cirúrgico, sem misturar outras mudanças) |
| **Validação runtime (Fase 2)** | App Beta abriu; tela WhatsApp renderizou **sem** "WhatsApp não configurado neste build" |
| **`isConfigured == true` em runtime** | Confirmado na instância viva do processo: endpoint preenchido + chave de 64 chars |
| **Comunicação app↔bridge real** | `GET /inbox` do app → HTTP 200, `fetched=0`, `lastErrorMessage = null` |
| Autenticação por bearer | Chave válida → `200`; chave inválida → `401` |

**Importante:** a homologação cobre o caminho **app ↔ bridge** (o que o EventPRO
controla). O caminho **Meta ↔ bridge** ainda não pôde ser exercitado de ponta a
ponta, pois depende do desbloqueio do número (§9).

---

## 11. O que depende da Meta

Nada abaixo pode ser concluído enquanto o número permanecer `ON_PREMISE`:

1. Receber um webhook real (`POST /`) assinado pela Meta.
2. Enviar uma resposta real via `POST /reply` → Graph API → cliente.
3. Configurar a Callback URL da Meta apontando para a Edge Function.
4. Validar `X-Hub-Signature-256` contra um payload genuíno da Meta.
5. Verificar `code_verification_status` → `VERIFIED`.
6. Confirmar `platform_type` → `CLOUD_API`.

---

## 12. Regras de segurança

**Segredos (nunca versionados, nunca logados, nunca devolvidos):**

| Secret | Uso |
|---|---|
| `WHATSAPP_VERIFY_TOKEN` | Verificação do webhook (`hub.verify_token`) |
| `WHATSAPP_APP_SECRET` | HMAC-SHA256 do webhook (`X-Hub-Signature-256`) |
| `WHATSAPP_ACCESS_TOKEN` | Bearer nas chamadas à Graph API |
| `WHATSAPP_PHONE_NUMBER_ID` | ID do número no envio |
| `BRIDGE_API_KEY` | Bearer app → bridge |
| `WHATSAPP_CORS_ORIGINS` | (opcional) allowlist de origem |

**Invariantes:**

- O app Flutter **jamais** recebe `WHATSAPP_ACCESS_TOKEN` nem a `service_role`.
- `BRIDGE_API_KEY` nunca entra em arquivo rastreado pelo Git.
- `env.beta.json` é gitignored; o `env.beta.json.example` **não** carrega valor
  de segredo.
- Compare sempre em tempo constante; nunca autorize pela mera presença de header.
- Respostas de erro não ecoam detalhes internos; logs mascaram telefone.

**Incidente já ocorrido e tratado (10/09/2026):** o `BRIDGE_API_KEY` foi exposto
no terminal porque `pgrep -fl` imprimiu a linha de comando do
`flutter run --dart-define-from-file`, que continha `-DWHATSAPP_BRIDGE_KEY=...`.
O segredo foi **rotacionado** (novo valor gravado no Supabase + `env.beta.json`,
validado por digest SHA-256) e o antigo deve ser considerado comprometido. Lição
registrada em §7.

---

## 13. Operações proibidas

🚫 **NUNCA executar sem aprovação explícita do Product Owner:**

| Operação | Motivo |
|---|---|
| `POST /{PHONE_NUMBER_ID}/register` | Bloqueado para SMB; e é um passo de migração |
| `DELETE /{PHONE_NUMBER_ID}` | Destrutivo — perde o número |
| `POST /{PHONE_NUMBER_ID}/deregister` | Destrutivo |
| "Apagar minha conta" no Business App | **Destrutivo** — rota oficial porém irreversível |
| Remover/excluir WABA, App ou Business Portfolio | Destrutivo |
| Alterar secrets sem autorização | Quebra a integração silenciosamente |
| `db push` / deploy / migrations | Alteração remota |

Qualquer tela de suporte que sugira **exclusão, remoção, migração irreversível,
perda de histórico ou cobrança** deve ser **interrompida e escalada** — não
prosseguir.

---

## 14. Próximos passos

**Bloqueante (fora do controle do EventPRO):**

1. ⏳ Aguardar retorno do caso aberto no **WhatsApp Business App** (canal SMB),
   solicitando a reparação do provisionamento do número
   (`is_on_biz_app=true` + `platform_type=ON_PREMISE`).
2. ⏳ Reportar protocolo e resposta da Meta para definir a rota
   (coexistence vs. migração 100%) com um Tech Provider, se necessário.
3. ⏳ Após desbloqueio: configurar a Callback URL na Meta e validar
   webhook + `/reply` de ponta a ponta.

**Higiene técnica (não bloqueante):**

4. ✅ **Fase 3 (concluída nesta etapa):** `env.beta.json.example` documentado,
   `supabase/config.toml` e `test/features/whatsapp/**` preparados para
   versionamento, documentação criada e `TASKS.md` atualizado. **Sem commit**
   por decisão do PO.
5. ⏳ **Pendência da Fase D0:** versionar `supabase/functions/djproai-model/**`
   para eliminar a referência pendente no `supabase/config.toml` (ver §2).
6. ✅ **Fase 1 (concluída nesta etapa):** `metaMessagesUrl` atualizado de
   `v20.0` para `v26.0`, com a asserção correspondente em
   `whatsapp-bridge_test.ts`. Motivo: a Meta **remove a v20.0 em 24/09/2026**
   e a v26.0 (lançada em 29/07/2026) é a versão corrente. Sem alteração de
   rotas, payload, HMAC, CORS, store ou tratamento de erros.
7. ✅ `.whatsapp-verify-token` adicionado ao `.gitignore` (Fase 3) — o arquivo
   contém um segredo real e estava exposto a um `git add -A`.
8. Documentar no onboarding de devs o alerta sobre `--dart-define-from-file`
   e `ps`/`pgrep` (ver §7).

---

## Recomendação de commit (Fase 3)

Conjunto sugerido — **um checkpoint por commit**, sem misturar outras mudanças
da working tree:

```text
env.beta.json.example
supabase/config.toml
test/features/whatsapp/**
docs/tasks/D1-WHATSAPP-BRIDGE.md
TASKS.md
.gitignore
```

Mensagem sugerida:

```text
docs(whatsapp): documentar D1 e preparar versionamento do bridge
```


---

## 15. Revisão de execução — 15/10/2026

Revisão orientada a executar os testes e corrigir bloqueios locais, sem deploy,
sem segredos novos, sem commit.

### 15.1 Bloqueios locais de código corrigidos

O `deno test` do bridge **não rodava**: o type check falhava com 5 erros, o que
também faria `supabase functions deploy` falhar. Todos corrigidos em
`supabase/functions/whatsapp-bridge/`:

| Origem | Defeito | Correção |
|---|---|---|
| `index.ts` (4×) | `store` é `WhatsappStore \| undefined`, mas os handlers exigem `store` obrigatório | guard determinístico: sem store → `503 not_configured` antes de chamar o handler, o que **também** estreita o tipo |
| `whatsapp-bridge_test.ts` (1×) | `apiKey: string \| null = env.BRIDGE_API_KEY` (o env é `string \| undefined`) | assinatura passou a aceitar `undefined` |
| `index.ts` (latente) | `handleInbox` não aceita `now`, mas o call site passava `{ store, now }` | removido o `now` do call site (o handler não o usa) |

O guard de `store` **melhora o comportamento real**: antes, um backend deployado
sem `SUPABASE_URL`/`SUPABASE_SERVICE_ROLE_KEY` respondia um `500` opaco (TypeError
de `undefined`); agora responde `503 not_configured`, que é exatamente o que o
app já mapeia para `WhatsAppBridgeFailure.notConfigured`. A verificação do
webhook (`GET /`) **não** exige store e continua respondendo `200`.

Cobertura adicionada (5 testes novos em `whatsapp-bridge_test.ts`): `503` para
`webhook POST`, `inbox`, `reply` e `processed` sem store; e `200` para a
verificação do webhook sem store. Antes **nenhum** teste cobria o caso sem store —
foi por isso que o defeito passou.

### 15.2 Testes executados

```
deno check  supabase/functions/whatsapp-bridge/         → 0 erros
deno test   supabase/functions/whatsapp-bridge/         → 31 passed | 0 failed
                                                          (26 + 5 novos, com type check)
deno test   supabase/functions/djproai-image/           → 44 passed | 0 failed
flutter test test/features/whatsapp/                    → 59 passed | 0 failed
```

O `env.beta.json` real está **configurado** localmente (endpoint + chave de 64
chars preenchidos), então o app reconhece a configuração.

### 15.3 Achado fora do escopo (não corrigido aqui)

`supabase/functions/djproai-model/` está **sem versionamento** (pendência da
Fase D0) e, verificado de passagem, tem hoje:

- **3 erros de tipo** em `djproai-model_test.ts` — chamada dupla
  `upstreamOk()()` (`upstreamOk` já devolve o `fetch`; o segundo `()` chama o
  fetch sem argumentos). Impede o type check (e o `deno test` normal).
- **2 testes falhando** (11 passed | 2 failed) quando rodado com `--no-check`.

Não faz parte do D1/WhatsApp e **não foi tocado** nesta etapa — corrigir depende
de autorização, por ser código fora do escopo da tarefa.

### 15.4 Bloqueio que permanece

O bloqueio do D1 continua sendo o **externo** (§9): o número permanece
`is_on_biz_app: true` + `platform_type: ON_PREMISE`, então `POST /register` segue
recusado e o caminho **Meta ↔ bridge** não pode ser exercitado de ponta a ponta.
Nada no código do EventPRO bloqueia o recebimento.

---

## 16. Validação isolada do recebimento (15/10/2026, sem o celular)

Objetivo: provar o caminho **webhook → HMAC → persistência → `/inbox` → cliente**
sem depender do número bloqueado e sem tocar nada de produção.

### 16.1 O que rodou de verdade

`Docker` **não está instalado** nesta máquina, então `supabase start` e
`supabase functions serve` (que exigem container) **não puderam ser usados**.
Em vez disso, a função foi executada **no seu runtime real (Deno)** e exposta por
um socket HTTP de verdade, com `Deno.serve` em porta efêmera — o mesmo runtime do
Supabase, sem o invólucro Docker.

Novo arquivo: `supabase/functions/whatsapp-bridge/whatsapp-bridge_integration_test.ts`
(13 testes, todos passando). Ele sobe o **bridge real** e um **mock local da
Meta**, ambos em `127.0.0.1`, e dirige tudo por `fetch` de verdade.

### 16.2 Como o isolamento é garantido (e provado)

| Garantia | Mecanismo | Prova |
|---|---|---|
| Nenhuma escrita no banco de produção | store **em memória** injetado | `ISOLATED_ENV` não tem `SUPABASE_URL`/`SUPABASE_SERVICE_ROLE_KEY`; teste dedicado |
| O store de produção é inalcançável | `createSupabaseStore(ISOLATED_ENV)` **lança** | `assert` em teste próprio |
| Nenhuma mensagem sai da máquina | `fetchImpl` **verifica o host** (`graph.facebook.com`) e só então redireciona para o mock local | teste do relé completo |
| Credenciais descartáveis | todos os valores são `*-isolated` (verify token, app secret, access token, phone id, bridge key) | fixtures do arquivo |

O `fetchImpl` merece destaque: ele **afirma** que o bridge mirou
`https://graph.facebook.com/v26.0/<phone_number_id>/messages` antes de trocar o
destino. O teste do relé completo verifica isso explicitamente
(`h.intendedUrls[0]`), então o mock é comprovadamente um *redirect* e não uma
simulação — se o bridge deixasse de apontar para a Meta, o teste falharia.

### 16.3 A sequência validada de ponta a ponta

1. `GET /?hub.mode=subscribe&hub.verify_token=…&hub.challenge=…` → **200** + challenge.
2. `POST /` com **HMAC-SHA256 válido** sobre o corpo cru → **200**, `{"ok":true,"accepted":1}`.
3. Persistência no store injetado: `wamid`, `direction=inbound`, `status=pending`, conteúdo íntegro.
4. `GET /inbox` com bearer → **200**, `count=1`, mensagem legível.
5. `POST /reply` com bearer → **200**, `{"ok":true,"sent":true}`; o mock recebeu `messaging_product`, `to`, `type=text` e o corpo exato; o envio foi gravado como `outbound/sent`.
6. `POST /processed` → **200**; o inbox **drena** (`count=0`) e o registro vira `processed`.

Rejeições cobertas no mesmo socket: HMAC inválida → **401 e zero escritas**;
corpo adulterado com assinatura do original → **401**; bearer inválido →
**401**; redelivery da Meta (mesmo `wamid`) → **não duplica**; evento de status
(não-mensagem) → **200 sem persistir**; verify token errado → **403**; Meta
401/429/500 → **502** com `invalid_token`/`rate_limited`/`provider_error` e
**sem** registrar envio; destinatário inválido → **400 antes de tocar a Meta**.

### 16.4 Contrato real app ↔ bridge (leitura pelo cliente Flutter)

O teste Dart existente alimentava o cliente com JSON **escrito à mão** — ou seja,
verificava o parser contra o que o autor *imaginou* que o servidor devolve. As
respostas reais foram capturadas da execução acima e passaram a alimentar um
teste novo, `test/features/whatsapp/data/whatsapp_bridge_client_real_contract_test.dart`
(4 testes): as strings são a resposta do servidor byte a byte, sem edição.

Isso fechou a lacuna: se o handler renomear um campo, agora o teste Dart quebra.

### 16.5 Achado: comentário do código afirmava mascaramento que não existe

A captura real revelou que `GET /inbox` devolve o telefone **completo**
(`"from":"5511999998888"`). O comentário em `index.ts` (§ "Supabase store")
afirmava que *"the app and the inbox route mask them on the way out"* — **falso**.

O **comportamento está certo**: o `from` é exatamente o destinatário que o app
precisa passar ao `/reply`; mascarar ali quebraria a resposta. Apenas os **logs**
são mascarados (`maskPhone` → `55****8888`, confirmado no output real). Portanto
a correção foi no comentário, não no comportamento — e o teste novo
("o número chega completo, porque é ele que permite responder") impede que uma
futura "melhoria de privacidade" quebre o envio em silêncio.

Risco residual, declarado: quem tiver o bearer do app lê telefones completos no
`/inbox`. É a mesma limitação de segredo compartilhado já registrada em §12.

### 16.6 Verificação desta etapa

```
deno check  supabase/functions/whatsapp-bridge/                              → 0 erros
deno test   supabase/functions/whatsapp-bridge/                              → 44 passed | 0 failed
              (31 unitários + 13 de integração, com type check)
flutter test test/features/whatsapp/                                         → 63 passed | 0 failed
              (59 anteriores + 4 de contrato real)
flutter analyze                                                              → 0 avisos nos arquivos alterados
```

Nenhum deploy, nenhum segredo novo, nenhuma mensagem real, `/register` e
`/deregister` não executados, banco oficial intocado, sem commit/push/merge.
`djproai-image` (congelado) e `djproai-model` não foram alterados.

### 16.7 Checklist para retomar com o celular (almoço)

1. **Estado do número na Meta** — conferir `is_on_biz_app` e `platform_type` do
   Phone Number ID `1360672767125860` via Graph API (leitura apenas, sem
   `/register`): o esperado é `is_on_biz_app: false` e `platform_type: CLOUD_API`.
2. **Chamado na Meta** — confirmar se o caso aberto pelo WhatsApp Business App
   (*Configurações → Ajuda → Fale conosco*) já foi respondido; guardar o protocolo.
3. **Acesso ao WhatsApp Business** — confirmar que o app abre no celular e que o
   número em uso é o `+55 67 9257-2033`; **não** tocar em "Apagar minha conta".
4. **Decidir a rota oficial de provisionamento** — com a resposta da Meta:
   *Coexistence* (Embedded Signup v4, não destrutivo, requer Tech Provider) ou
   migração 100% Cloud API. Registrar a decisão antes de agir.
5. **Só depois** — configurar a Callback URL apontando para o bridge, validar o
   webhook real e então **pedir autorização explícita** antes de qualquer envio
   real (`/reply`) a um cliente.

O item 5 é o único que envia mensagem a terceiros: **exige autorização
explícita** e não deve ser antecipado.

---

## 17. Re-verificação — 15/10/2026 (segunda passagem, sem o celular)

Reconfirmação de que testes e implementação continuam válidos antes de retomar
com o celular. **Nenhuma alteração de código, nenhum deploy, nenhum secret
alterado, nenhuma mensagem enviada.**

### 17.1 Testes re-executados

| Verificação | Resultado |
|---|---|
| `deno check supabase/functions/whatsapp-bridge/` | **0 erros** (3 módulos) |
| `deno test` (bridge: 31 unitários + 13 integração) | **44 passed · 0 failed** |
| `flutter test test/features/whatsapp/` | **63 passed · 0 failed** |

Idêntico a §16.6 — os números registrados anteriormente se confirmam.

Comandos exatos (runner em §17.2; flags em §17.3):

```bash
npx deno check supabase/functions/whatsapp-bridge/
npx deno test --allow-env --allow-net=0.0.0.0:8000,127.0.0.1 \
  supabase/functions/whatsapp-bridge/     # 44 passed | 0 failed
flutter test test/features/whatsapp/      # 63 passed | 0 failed
```

### 17.2 Achado de ambiente: o `deno` do PATH não roda nesta máquina (use `npx deno`)

`~/.deno/bin/deno` é um binário **arm64**; esta máquina é um **MacBookPro16,1
(Intel, i9-9980HK)**. Qualquer execução falha com:

```text
$ deno --version
bad CPU type in executable: deno
```

O defeito **não** é do bridge: é o runner instalado. **A correção é não usar o
PATH** — o `deno` x86_64 já existe na máquina, no cache do `npx`:

```text
npx deno --version  →  deno 2.9.6 (stable, release, x86_64-apple-darwin)
```

Isso também **explica as execuções de §15 e §16**: elas usaram `npx deno` (2.9.6
x86_64), o que é consistente com `~/Library/Caches/deno/latest.txt` registrar
`2.9.6` como versão corrente. Os números então registrados são legítimos.

```bash
# caminho oficial (não requer instalação nem sudo)
npx deno --version
```

> Não é necessária instalação, Homebrew nem troca de binário. Se um dia se
> quiser `deno` no PATH sem prefixo, aí sim seria preciso instalar a build
> **x86_64** — mas isso é conveniência, **não** um bloqueio.

### 17.3 Achado de comando: as flags de permissão são obrigatórias

`deno test supabase/functions/whatsapp-bridge/`, como escrito em §15.2 e §16.6,
**falha** com `NotCapable: Requires net access to "0.0.0.0:8000"` — `index.ts`
sobe o `Deno.serve` no topo do módulo. O comando correto restringe a rede ao
loopback, o que também *reforça* o isolamento de §16.2:

```bash
npx deno test --allow-env --allow-net=0.0.0.0:8000,127.0.0.1 \
  supabase/functions/whatsapp-bridge/
```

### 17.4 Local × implantado: delta conhecido e **não bloqueante**

O `whatsapp-bridge` publicado está **ACTIVE**, versão **10**, atualizado em
**14/09/2026 10:17**. O código local tem 25 linhas a mais — exatamente as
correções de §15.1:

| Delta | Local | Implantado |
|---|---|---|
| guard `503 not_configured` (`notConfigured`) | presente | ausente |
| `handleInbox` recebendo `now` no call site | removido | presente |
| comentário sobre mascaramento no `/inbox` | corrigido | desatualizado |
| `graph.facebook.com/v26.0` | ✅ | ✅ (**já em produção**) |

**Por que não bloqueia o teste com mensagem real:** em produção `SUPABASE_URL` e
`SUPABASE_SERVICE_ROLE_KEY` existem (confirmado por `secrets list`), então o
`store` nunca é nulo e o guard não é exercitado. A diferença só apareceria num
deploy **mal configurado** — 500 opaco em vez de 503 determinístico. O deploy
dessas correções **não** foi feito (§13 exige autorização).

Evidência: `~/OPPERAI-OFICIAL/D1-WHATSAPP-EVIDENCIAS/deployed-vs-local.patch`.

### 17.5 Estado remoto confirmado (somente leitura)

| Item | Valor |
|---|---|
| Projeto | `wgexpqutirvviwotzqum` — EventPRO, `ACTIVE_HEALTHY` |
| Função `whatsapp-bridge` | `ACTIVE`, versão 10, `verify_jwt: false` |
| Migration D1 `20260827170000` | local e remoto **alinhados** |
| Secrets | `WHATSAPP_VERIFY_TOKEN`, `WHATSAPP_APP_SECRET`, `WHATSAPP_ACCESS_TOKEN`, `WHATSAPP_PHONE_NUMBER_ID`, `BRIDGE_API_KEY` — todos presentes |

**Caminho app ↔ bridge exercitado contra a produção** (chamadas read-only):

| Chamada | Resultado |
|---|---|
| `GET /inbox?limit=5` com a chave do app | **200**, `count: 0`, `messages: []` |
| `GET /inbox` com chave inválida | **401** `unauthorized` |
| `GET /?hub.verify_token=<token local>` | **200** e devolve o `challenge` exato |
| `GET /?hub.verify_token=errado` | **403** |

O último item importa: **o `WHATSAPP_VERIFY_TOKEN` do bridge implantado confere
com o registrado localmente**, então o handshake de verificação da Callback URL
vai passar no primeiro attempt quando a Meta for configurada.

### 17.6 Checklist para retomar com o celular

`WHATSAPP_ACCESS_TOKEN` **não é recuperável pelo CLI** (`secrets list` devolve
apenas digest SHA-256). A conferência do número é feita no painel da Meta.

1. **Chamado da Meta** — no celular, WhatsApp Business App → *Configurações →
   Ajuda → Fale conosco*: verificar se o caso foi respondido e anotar o
   protocolo. **Não** tocar em "Apagar minha conta".
2. **Confirmar o aparelho** — o número ativo deve ser o `+55 67 9257-2033`
   (mesmo do Phone Number ID `1360672767125860`).
3. **Estado do número — leitura apenas, sem `/register`** — no painel da Meta,
   ou `GET /{PHONE_NUMBER_ID}?fields=platform_type,is_on_biz_app,code_verification_status`.
   Desbloqueado = `is_on_biz_app: false` + `platform_type: CLOUD_API`.
4. **Decidir a rota oficial** — com a resposta da Meta: *Coexistence* (Embedded
   Signup v4, não destrutivo, exige Tech Provider) ou migração 100% Cloud API.
   Registrar a decisão **antes** de agir.
5. **Configurar a Callback URL** — `https://wgexpqutirvviwotzqum.supabase.co/functions/v1/whatsapp-bridge`
   com o `WHATSAPP_VERIFY_TOKEN`. O `GET` de verificação já responde 200 (§17.5).
6. **Validar recebimento real** — enviar uma mensagem do **próprio celular** para
   o número e conferir em `GET /inbox` pelo app. Sem responder ao cliente.
7. **Só então** — exercitar `/reply` **com um número de teste próprio**. Enviar a
   um cliente exige autorização explícita e não deve ser antecipado.

---

## 18. Re-verificação do estado na Meta (15/10/2026, somente leitura)

**Método:** leitura direta em Meta Business Suite, WhatsApp Manager e Meta for
Developers, na sessão de navegador **já autenticada** do PO. Nenhum token foi
solicitado ou colado, nenhuma credencial digitada e nenhum campo salvo. Não houve
`/register`, `/deregister`, exclusão, migração, envio de mensagem, alteração de
secret, deploy ou escrita em banco. As bases Oficial, Beta 100, Homolog 107 e
Pro 108 e os builds permaneceram **intocados**.

**Objetivo:** responder qual Business Portfolio contém App, WABA e número, e qual
é o estado real de provisionamento — **sem** presumir que fosse *Eventpro*.

### 18.1 Onde estão os ativos — confirmado

| Negócio | Business ID | Ativos WhatsApp | Páginas |
|---|---|---|---|
| **Dj Marcelo Pp** | `3486531448192340` | **nenhum** — "Nenhuma conta do WhatsApp adicionada" | 1 |
| **Eventpro** | `2272243830260561` | **1 conta** ("Eventpro") + o número | 0 |

- **App** `1061129130067263` — *EventPRO*: sob o portfólio **Eventpro** (a Meta
  injeta `business_id=2272243830260561` ao abrir o painel do app).
- **WABA** e **número**: em **Eventpro**.
- *Dj Marcelo Pp* é o portfólio antigo (Página do Facebook) e **não** possui
  ativo de WhatsApp. A hipótese de que App/WABA estivessem no outro negócio está
  **descartada**.

### 18.2 Divergência de IDs — bloqueante para envio

| Item | §8 (09/2026) | **Observado em 15/10/2026** |
|---|---|---|
| Business Portfolio | `2272243830260561` — Eventpro | `2272243830260561` — Eventpro ✅ |
| WABA | `1037221512554919` | **`1804723044302346`** ❌ |
| App | `1061129130067263` — EventPRO | `1061129130067263` — EventPRO ✅ |
| Phone Number ID | `1360672767125860` | **`1287165577816965`** ❌ |
| Número | `+55 67 9257-2033` | `+55 67 9257-2033` ✅ |
| `code_verification_status` | `NOT_VERIFIED` | "Não verificado" ✅ coerente |

Os IDs `1037221512554919` e `1360672767125860` **não aparecem em nenhuma tela**
do Business Suite atual. O ID do número foi lido no próprio painel
(*"Identificação do número de telefone: 1287165577816965"*).

**Consequência:** o secret `WHATSAPP_PHONE_NUMBER_ID` (documentado como
`1360672767125860` em §17.5 e no `TASKS.md`) aponta para um ID que **não
corresponde ao número real**, o que invalida silenciosamente `POST /reply`.
**A correção do secret não foi autorizada** nesta etapa — decisão do PO em
15/10/2026: apenas documentar.

### 18.3 Estado do número

WhatsApp Manager → Telefones (WABA `1804723044302346`):

| Campo | Valor |
|---|---|
| Número | `+55 67 9257-2033` 🇧🇷 |
| Nome exibido | **EventPRO** |
| ID do número | `1287165577816965` |
| Status | **Não verificado** |
| Classificação de qualidade | **Não verificado** |
| Insights 17/09–14/10/2026 | 0 enviadas · 0 entregues · 0 recebidas |
| Qualidade nos últimos 30 dias | "Não há dados para mostrar" |
| Cobrança total aproximada | US$ 0,00 |

O número **existe na WABA**, mas **não consta como registrado/verificado** para a
Cloud API.

### 18.4 Estado da configuração do app

Painel do app → *Casos de uso → Conectar no WhatsApp → Etapa 2. Configuração de
produção*:

| Item | Estado observado |
|---|---|
| Configurar webhooks | ✅ **já configurado** — Callback URL `https://wgexpqutirvviwotzqum.supabase.co/functions/v1/whatsapp-bridge`, Verify token definido, tabela de campos em **v26.0**, botão "Remover assinatura" presente (existe assinatura ativa) |
| Registre seu número de telefone | ⏳ pendente — o item apenas aponta para o WhatsApp Manager |
| Adicionar informações de pagamento | ⏳ pendente |
| Enviar mensagem | ⏳ pendente |
| Verificação da empresa (Etapa 3) | ⏳ pendente — "Começar" |

**Isto corrige parcialmente o item 5 de §17.6:** a Callback URL **já está
configurada** apontando para o bridge e o `GET /` de verificação já responde 200
(§17.5). O que falta é a **assinatura da WABA corrente** e o **registro do
número**.

### 18.5 Chamado de suporte

Não existe chamado visível na web: o *Direct Support* do Business Suite retorna
404 para este portfólio (conta self-serve — §9). O caso foi aberto **no WhatsApp
Business App do celular** (`Configurações → Ajuda → Fale conosco`) e **só é
visível no aparelho**. A resposta, se houver, está lá.

O bloqueio `is_on_biz_app: true` + `platform_type: ON_PREMISE` de §9
**provavelmente persiste**, já que o número voltou para o WhatsApp Business App.
Leitura em tempo real de `platform_type` / `is_on_biz_app` exige Graph API
(token) e **não** foi executada.

### 18.6 Nomes renomeáveis para OPPER PRO

| Onde | Valor atual | Renomeável | Afeta IDs / número / webhook? |
|---|---|---|---|
| Nome exibido do número WhatsApp | **EventPRO** | ✅ (passa por análise da Meta; derruba "verificado" até reaprovar) | **Não** |
| Nome do App (developers) | EventPRO | ✅ App Settings → Básico | **Não** (App ID intacto) |
| Nome da WABA | Eventpro | ✅ Business Settings → Contas do WhatsApp | **Não** (WABA ID intacto) |
| Nome do portfólio | Eventpro | ✅ Business Info (se verificado, pode exigir nova verificação) | **Não** (Business ID intacto) |
| Número | `+55 67 9257-2033` | ❌ imutável | — |
| IDs (App / WABA / Phone / Business) | — | ❌ imutáveis | — |

Renomear rótulos é **reversível** e não altera permissões, webhook, número nem
IDs. Único item com custo: o **display name do número** entra em revisão da Meta.

### 18.7 Material para a decisão de rota (não decidida)

Decisão adiada pelo PO em 15/10/2026 ("decidir depois"). Comparativo para quando a
decisão for tomada:

| Rota | Natureza | Mantém o WhatsApp Business no celular? | Depende de |
|---|---|---|---|
| **Coexistence** (Embedded Signup v4) | Não destrutiva | **Sim** | Tech Provider / Solution Partner |
| **Migração 100% Cloud API** | Não destrutiva, porém definitiva | **Não** — o número sai do app | Onboarding Cloud API |
| **Aguardar resposta do chamado SMB** | Nenhuma ação | Sim | Resposta da Meta no celular |
| *Delete my account* no Business App | **Destrutiva** | — | ❌ proibida |

### 18.8 Checklist revisado (supersede §17.6)

1. Confirmar no celular a resposta do chamado SMB (item 1 de §17.6).
2. Corrigir `WHATSAPP_PHONE_NUMBER_ID` para `1287165577816965` — **requer
   autorização** (não autorizado em 15/10/2026).
3. Confirmar/refazer a assinatura do App na WABA **corrente**
   (`1804723044302346`) — *a confirmar*: a assinatura registrada em §8 foi feita
   na WABA antiga.
4. Decidir a rota oficial (§18.7) e registrar a decisão **antes** de agir.
5. Provisionar o número (registro) e **só então** validar recebimento real
   (item 6 de §17.6) e `/reply` com número de teste próprio (item 7).
6. Renomear os rótulos conforme §18.6 — independente da rota escolhida.

**Estado do D1 em 15/10/2026: NÃO concluído.** O número não está provisionado e o
webhook nunca recebeu payload genuíno da Meta.

---

## 19. Assinatura do app na WABA — causa raiz confirmada (16/10/2026)

**Método:** consulta somente de leitura no Explorador da Graph API, executada pelo
PO com a própria sessão. A resposta foi transcrita pelo PO; o agente **não** gerou,
leu ou armazenou token. Nenhuma escrita em Meta, secret, deploy, banco ou número.

### 19.1 Resultado

```http
GET /v26.0/1804723044302346/subscribed_apps
```

```json
{ "data": [] }
```

**Interpretação:** o app `1061129130067263` (*EventPRO*) **não está inscrito** na
WABA `1804723044302346`. A lista vazia é *ausência* de assinatura — não um erro.

> A própria referência da Meta usa exatamente `{"data": [], "paging": {}}` como
> exemplo de resposta. Lista vazia é um resultado **legítimo e esperado** para uma
> WABA sem apps inscritos.

### 19.2 Consequência — fecha a lacuna de §17.5

O webhook **nunca entregaria** nada para esta WABA. Detalhe decisivo: o bridge
está `ACTIVE`, o `GET /` responde `200` com o `challenge` correto (§17.5) e 44
testes Deno + 63 Flutter passam — **nada disso importa** se a Meta não tem o app
inscrito na WABA. Os testes provam o *handler*; não provam *roteamento*, que é
estado da Meta.

Explica de forma completa por que nunca houve mensagem real recebida **nem**
enviada, apesar de todo o código estar pronto e homologado.

### 19.3 Modelo de duas camadas — só uma estava configurada

| Camada | Objeto | Chamada | Estado |
|---|---|---|---|
| App | `1061129130067263` | `POST /{APP_ID}/subscriptions` (callback URL + verify token + campos) | ✅ **feito** — Callback URL e campos v26.0 na Etapa 2 |
| **WABA** | `1804723044302346` | **`POST /{WABA_ID}/subscribed_apps`** | ❌ **AUSENTE** — `data: []` |

A camada de app estava configurada; a de WABA **não**. Só a segunda faz a Meta
**entregar** os eventos daquela WABA. É o elo faltante.

### 19.4 Requisitos e efeitos do `POST /{WABA_ID}/subscribed_apps`

Referência oficial (Graph API v26.0, *Whats App Business Account Subscribed Apps*):

| Item | Valor documentado |
|---|---|
| Efeito | cria um vínculo `WhatsAppApplication` na WABA |
| Caminho | somente `/{whats_app_business_account_id}/subscribed_apps` |
| Parâmetros | `override_callback_uri` — *"Required if overriding the callback URL"* |
| | `verify_token` — *"Required if overriding the callback URL"* |
| Retorno | `Struct { success: bool }` |
| `read-after-write` | suportado — o nó é relido após o POST |
| Atualizar | **"Não é possível executar esta operação neste ponto de extremidade"** |
| Remover | `DELETE /{WABA_ID}/subscribed_apps` — desassocia (reversível) |
| Permissão | `whatsapp_business_management`; código de erro **200 — Permissions error** |
| Outros erros | `190` token inválido · `2200` *subscription validation failed* · `2201` *received an invalid hub.challenge while validating endpoint* · `80008` rate limit |

**Ponto prático:** como a Callback URL **não** será sobrescrita, os dois
parâmetros são **omitidos** — o POST é apenas o caminho com o Bearer token. A
configuração de app existente (URL + verify token + campos) passa a valer para a
WABA.

**Os erros `2200`/`2201` indicam validação do endpoint no POST.** O bridge já
responde `200` com o `challenge` correto (§17.5), então esse passo deve passar.
É *hipótese* que a validação ocorra sempre; os códigos existem, mas não afirmo
quando são disparados.

### 19.5 Assinatura antes do provisionamento — pode

**FATO:** `subscribed_apps` é uma aresta da **WABA**, não do número. A referência
não lista nenhuma pré-condição de número registrado, e o estado do vínculo é
independente do `platform_type`/`is_on_biz_app` que bloqueiam `/register` (§9).

**FATO (verificado no código):** o bridge **não** valida o `phone_number_id` de
entrada. `parseInboundMessages` compara apenas
`root["object"] !== "whatsapp_business_account"` e percorre
`entry[].changes[].value.messages[]`. O `WHATSAPP_PHONE_NUMBER_ID` é usado
**somente** no caminho de envio (`/reply`, linha ~573).

**Consequência para a ordem — fato:** receber é **independente** do secret
desatualizado. Assinar a WABA antes de corrigir o secret e antes de provisionar o
número funciona. Corrigir o secret primeiro não desbloqueia recebimento nenhum.

**HIPÓTESE:** eventos de mensagem só fluirão quando o número estiver ativo;
antes disso, chegam apenas eventos de conta (`account_update`, etc.).

### 19.6 Efeito colateral a considerar antes de autorizar

Assinar faz a Meta **começar a entregar webhooks reais** ao bridge, que persiste
o inbox nas tabelas de relé do Supabase (`whatsapp_messages`). É o desenho
previsto (§1) e **não** toca dados de ERP — mas é **escrita real em produção** e
deve ser autorizada conscientemente.

### 19.7 Comando preparado — NÃO executado

```bash
# NÃO executar sem autorização explícita do PO
curl -X POST \
  "https://graph.facebook.com/v26.0/1804723044302346/subscribed_apps" \
  -H "Authorization: Bearer $WHATSAPP_ACCESS_TOKEN"
```

Sem `override_callback_uri` e sem `verify_token`: em branco de propósito, para
**preservar** a Callback URL e o verify token já configurados.

Conferência após execução (deve sair de `[]`):

```bash
curl -s -G "https://graph.facebook.com/v26.0/1804723044302346/subscribed_apps" \
  -H "Authorization: Bearer $WHATSAPP_ACCESS_TOKEN"
```

**Permissões do token:** `whatsapp_business_management`. Para token de Usuário do
Sistema durável, exige **Full Control** no app **e** na WABA. Indício favorável:
o `GET` que devolveu `[]` **não** retornou erro `200`, logo o token já carrega a
permissão necessária — *hipótese* razoável para o `POST`, a confirmar na execução.

### 19.8 Correção de registro

O §18.2 afirmou que o secret contém `1360672767125860` **antes** de a prova por
digest existir. A prova foi feita depois (16/10/2026) e **confirmou** o valor:
digest `6b2bd742ca5243c7c3ddcc9b…` = SHA-256 de `1360672767125860`. O conteúdo
estava correto; a ordem narrativa era imprecisa. Registrado para rastreabilidade.

### 19.9 Fatos × hipóteses

| # | Afirmação | Status |
|---|---|---|
| 1 | App não inscrito na WABA (`data: []`), conforme transcrição do PO | **FATO** |
| 2 | `data: []` é resposta legítima documentada | **FATO** (ref. oficial) |
| 3 | `POST` cria vínculo; `DELETE` desassocia; não há update | **FATO** (ref. oficial) |
| 4 | Parâmetros de callback são opcionais se não houver override | **FATO** (ref. oficial) |
| 5 | Permissão `whatsapp_business_management`; erro `200` = Permissions error | **FATO** |
| 6 | Bridge não valida `phone_number_id` de entrada | **FATO** (código) |
| 7 | Assinatura é aresta da WABA, independente de número registrado | **FATO** |
| 8 | O token atual já tem a permissão para o POST | **HIPÓTESE** |
| 9 | A Meta sempre valida o endpoint no POST | **HIPÓTESE** |
| 10 | Mensagens só fluirão após o número estar ativo | **HIPÓTESE** |
| 11 | A assinatura ativa de §8 foi feita na WABA antiga | **HIPÓTESE** — permanece |

### 19.10 Ação que exige autorização

Um único ato: o `POST` de §19.7 — **escrita** na configuração da Meta.
Reversível por `DELETE`. Não toca número, não registra, não migra, não envia
mensagem, não altera secret.

---

## 20. Assinatura executada — app inscrito na WABA (16/10/2026)

**Autorização:** explícita e por escrito do PO, limitada ao `POST` de assinatura da
WABA `1804723044302346`, com proibição de `DELETE`, alteração de secret, deploy,
registro/migração do número, envio de mensagens e mudança de outros ativos.

**Mecanismo:** a chamada foi feita no **Explorador da Graph API**, na sessão já
autenticada do PO. O token permaneceu dentro da página da Meta — **não** foi
extraído, copiado, gravado em arquivo, passado como argumento de processo ou
inserido na documentação. Essa escolha foi deliberada: um `curl` com
`Authorization: Bearer $TOKEN` colocaria o token nos argumentos do processo,
exposto a `ps`/`pgrep` — exatamente a classe de vazamento registrada em §7.

### 20.1 O que foi executado

**Passo único — POST** (sem `override_callback_uri` e sem `verify_token`, para
preservar a Callback URL e o verify token existentes):

```http
POST /v26.0/1804723044302346/subscribed_apps
```

Resposta (1255 ms):

```json
{ "success": true }
```

### 20.2 Verificação GET (read-only)

```http
GET /v26.0/1804723044302346/subscribed_apps
```

Resposta (911 ms):

```json
{
  "data": [
    {
      "whatsapp_business_api_data": {
        "link": "https://www.facebook.com/games/?app_id=1061129130067263",
        "name": "EventPRO",
        "id": "1061129130067263"
      }
    }
  ]
}
```

**Antes:** `{ "data": [] }` (§19.1). **Depois:** `data` contém **um** nó
`WhatsAppApplication` com `id: 1061129130067263` — o app **EventPRO** esperado.

**Fato:** o app `1061129130067263` está agora **inscrito** na WABA
`1804723044302346`. As duas camadas de §19.3 estão configuradas.

### 20.3 Consequências

| Item | Estado |
|---|---|
| Camada de app (callback URL + campos) | ✅ já configurada (§18.4) |
| Camada de WABA (`subscribed_apps`) | ✅ **criada neste passo** |
| Callback URL e verify token | ✅ **inalterados** — nenhum parâmetro de override foi enviado |
| Ação reversível | ✅ `DELETE /{WABA_ID}/subscribed_apps` |
| Entrega de eventos reais ao bridge | ⏳ **habilitada** — pode começar a chegar `account_update` e afins |

**HIPÓTESE:** com o número ainda **não registrado** (`is_on_biz_app` /
`platform_type` de §9 não relidos), espera-se **apenas** evento de conta, não
mensagem. A confirmação exige observar `/inbox` ou o Registro de atividades após
o próximo evento.

### 20.4 O que NÃO foi feito

Nenhum secret alterado, nenhum deploy, nenhum `/register` ou `/deregister`,
nenhuma migração, nenhuma mensagem real, nenhuma permissão alterada, nenhuma
escrita em banco. Bases Oficial, Beta 100, Homolog 107 e Pro 108 intactas.
Testes já aprovados não foram repetidos.

### 20.5 Pendências de segurança

1. **O valor do token de acesso foi exposto** ao agente por meio do *snapshot* de
   acessibilidade da página do Explorer (a árvore de acessibilidade inclui
   `value` de `<input>`). O valor **não** foi reproduzido, gravado ou
   documentado, mas **deve ser tratado como comprometido** e rotacionado
   (o token do Explorer é de usuário e de curta duração; ainda assim, rotacionar).
2. Tokens de produção devem usar **Usuário do Sistema** com `whatsapp_business_management`
   + `whatsapp_business_messaging`, sem depender de sessão de navegador.

### 20.6 Estado do D1 após este passo

**Ainda NÃO concluído.** Assinatura ≠ provisionamento. Continuam pendentes:

1. Corrigir `WHATSAPP_PHONE_NUMBER_ID` → `1287165577816965` (§18.2, §19.8) —
   **não autorizado** até agora.
2. Destravar o registro do número (rota de §18.7).
3. Validar webhook real ponta a ponta e então `/reply` com número de teste.
4. Verificação da empresa (Etapa 3 do painel do app).

---

## 21. Secret `WHATSAPP_PHONE_NUMBER_ID` corrigido (16/10/2026)

**Autorização:** explícita do PO, limitada ao secret `WHATSAPP_PHONE_NUMBER_ID` do
projeto `wgexpqutirvviwotzqum`.

### 21.1 Ambiente confirmado antes de agir

| Verificação | Evidência |
|---|---|
| Projeto linkado localmente | `supabase/.temp/linked-project.json` → ref `wgexpqutirvviwotzqum`, nome **EventPRO** |
| Callback URL registrada na Meta | `https://wgexpqutirvviwotzqum.supabase.co/functions/v1/whatsapp-bridge` |
| Função no projeto | `whatsapp-bridge` **ACTIVE**, versão **10**, `verify_jwt: false` |

**Fato:** o projeto do secret é exatamente o que a Meta chama no webhook — não há
risco de ter corrigido o ambiente errado.

### 21.2 Alteração aplicada

```bash
supabase secrets set WHATSAPP_PHONE_NUMBER_ID=1287165577816965 \
  --project-ref wgexpqutirvviwotzqum
```

Retorno: `{"project_ref":"wgexpqutirvviwotzqum","count":1,"message":"Finished supabase secrets set."}`
— `count: 1`, ou seja **um** secret alterado.

### 21.3 Confirmação por digest (sem revelar credenciais)

| Momento | Digest | Corresponde a |
|---|---|---|
| Antes | `6b2bd742ca5243c7…` | SHA-256 de `1360672767125860` ✅ |
| Depois | `695fc010ce1f0eb8…` | **SHA-256 de `1287165577816965`** ✅ |

`updated_at` passou a `2026-10-16T04:38:25.675Z`. Total de secrets no projeto:
**14**, inalterado. Os `updated_at` dos outros 13 permanecem os originais — nenhum
outro secret foi tocado.

### 21.4 Efeito

`POST /reply` (§ "Phone Number ID" no envio, linha ~573 de `index.ts`) passa a
mirar `https://graph.facebook.com/v26.0/1287165577816965/messages` — o número
**real** da WABA `1804723044302346`.

**FATO:** a Supabase aplica secrets sem exigir redeploy, e o bridge lê
`Deno.env.get` **dentro do handler, a cada requisição** — logo o novo valor passa a
valer na próxima invocação, sem deploy. **Nenhum deploy foi feito.**

**HIPÓTESE:** o envio passa a funcionar assim que o número estiver registrado
(rota de §18.7). A correção é **condição necessária, não suficiente**.

### 21.5 O que NÃO foi feito

Nenhum deploy · nenhum outro secret alterado · nenhum `/register`/`/deregister`
· nenhuma migração · nenhuma mensagem real · nenhuma permissão ou ativo alterado
· nenhuma escrita em banco. Bases Oficial, Beta 100, Homolog 107 e Pro 108
intactas. Testes já aprovados não repetidos.

### 21.6 Pendência de segurança aberta (§20.5)

O token de usuário exposto pelo *snapshot* de §20.5 **não foi reutilizado** nesta
etapa — a alteração de secret usou a autenticação do CLI da Supabase, não aquele
token. Continua pendente **revogar/rotacionar** o token do Explorer.

### 21.7 Estado do D1 após este passo

**Ainda NÃO concluído.** Duas camadas de configuração ✅ (§20) e secret ✅ (§21).
Pendente:

1. **Destravar o registro do número** — rota de §18.7; depende da Meta (chamado
   SMB) ou de Tech Provider. É o **único bloqueio funcional** restante.
2. Validar webhook real ponta a ponta e então `/reply` com número de teste.
3. Verificação da empresa (Etapa 3 do painel do app).

---

## 22. Coexistence: lacunas do bridge fechadas localmente (16/10/2026, trabalho noturno)

**Escopo desta etapa:** tornar o bridge **tecnicamente capaz de digerir** os
webhooks de Coexistence **antes** de a Meta liberar o onboarding, para que a
retomada pela manhã seja apenas configuração — não implementação.

**Proibições respeitadas:** nenhum `POST /register`, nenhum `DELETE /deregister`,
nenhuma remoção/migração do número ou da WABA, nenhuma alteração de painel,
permissão, ativo Meta, secret ou termos, nenhum deploy/push/commit/merge, nenhuma
mensagem real, nenhuma escrita em banco real, IMG-1 intocado. Bases Oficial,
Beta 100, Homolog 107 e Pro 108 intactas.

### 22.1 Requisitos oficiais (fonte: doc Meta, lida nesta etapa)

Documento: [Como integrar usuários do app WhatsApp Business](https://developers.facebook.com/documentation/business-messaging/whatsapp/embedded-signup/onboarding-business-app-users)
(antigo `docs/whatsapp/embedded-signup/coexistence` → **404**; a URL mudou).

Requisitos declarados:

1. App WhatsApp Business **≥ 2.24.17** no aparelho.
2. Ser **Parceiro de Soluções ou Provedor de Tecnologia**.
3. Saber usar a Cloud API.
4. **O callback do webhook deve aceitar e processar** os payloads dos campos
   extras — `history`, `smb_app_state_sync`, `smb_message_echoes`.
5. **Embedded Signup com registro de sessão** (`sessionInfoVersion: "3"` e
   `featureType: "whatsapp_business_app_onboarding"`).

Limitações e fatos relevantes:

| Fato | Detalhe |
|---|---|
| Vazão | Número em Coexistence fica fixo em **20 mps** |
| Janela | Mensagens enviadas pelo app do celular **não** abrem/estendem a janela de 24 h |
| Histórico | Até **180 dias**; fase 0 (d0–d1), 1 (d1–d90), 2 (d90–d180); um único webhook pode descrever **milhares** de mensagens |
| Sincronização | `POST /{PHONE_ID}/smb_app_data` pode ser chamado **uma única vez** por onboarding |
| Prazo | 24 h após o onboarding para sincronizar, senão é preciso *offboard* e refazer |
| Offboarding | `DELETE /deregister` **não** funciona com o número no app; só pelo celular em *Configurações → Conta → Plataforma Business → Desconectar* (dispara `account_update` com `PARTNER_REMOVED`) |
| Suporte | Topic `WABiz: Onboarding` + `TechProvider: Onboarding` / Request Type `Embedded Signup - Coexistence Onboarding` |

### 22.2 Estado real × requisitos (somente leitura)

| # | Requisito | Estado verificado | Evidência |
|---|---|---|---|
| 1 | App WhatsApp Business ≥ 2.24.17 | ❓ **não verificável daqui** | só no aparelho |
| 2 | Tech Provider / Solution Partner | ❌ **não iniciado** | §22.2.1 |
| 3 | Cloud API | ✅ | bridge ativo, Graph v26.0 |
| 4 | Callback digere os campos extras | ⚠️ **era falso até esta etapa** | §22.3 |
| 5 | Embedded Signup com sessão | ❌ **inexistente no repositório** | `featureType`, `sessionInfoVersion`, `whatsapp_business_app_onboarding`, `FINISH_WHATSAPP*`, `smb_app_data`: **0 ocorrências** em `lib/` e `supabase/` |

#### 22.2.1 Verificação da empresa × Tech Provider

O **Portal Business** reporta a verificação da empresa como **bem-sucedida**
(informado pelo PO em 16/10/2026). O agente **não** reconfirmou isso nesta
execução: o acesso de leitura ao painel da Meta foi bloqueado pela revisão de
segurança, e não foi escalado para aprovação por não ser necessário. Tratar como
**relato do PO**, não como fato verificado.

O que **já foi verificado** nesta sessão (leitura no painel do app, 16/10):
o checklist "Torne-se um Provedor de Tecnologia" mostrava **"1. Verificação da
empresa"** e **"2. Análise do app"** com status *incompleto*, e o app estava
**Não publicado**, com o aviso *"Torne-se um Provedor de Tecnologia para enviar
apps para análise do app… Você precisará concluir a verificação de acesso."*
Logo, o requisito 2 segue pendente — provavelmente só o passo 1 foi satisfeito
pela verificação empresarial relatada, restando a **Análise do app**.

#### 22.2.2 Campos de webhook assinados na WABA `1804723044302346`

| Campo | Assinado? |
|---|---|
| `messages` | ✅ |
| `account_update` | ✅ |
| `message_template_status_update` | ✅ |
| `phone_number_name_update` | ✅ |
| `phone_number_quality_update` | ✅ |
| `security` | ✅ |
| **`history`** | ❌ **Cancelou a assinatura** |
| **`smb_app_state_sync`** | ❌ **Cancelou a assinatura** |
| **`smb_message_echoes`** | ❌ **Cancelou a assinatura** |

Assinar os três é **ação no painel da Meta** — proibida nesta etapa (§3).

### 22.3 Lacuna crítica encontrada e corrigida

**O bridge descartava silenciosamente os cinco campos de Coexistence.** Como
`parseInboundMessages` só olhava `value.messages[]`, qualquer payload de `history`,
`smb_message_echoes`, `smb_app_state_sync` ou `account_update` era respondido com
`{"ok":true,"accepted":0}` — 200, sem persistir nada. Isso já é o pior caso? **Não.**

**O risco real é de segurança, não de perda de dados.** Nos campos `history` e
`smb_message_echoes`, o `from` é o **próprio número do negócio**, e o interlocutor
está em `to`. A implementação ingênua — reaproveitar o mesmo laço de `messages`
para esses arrays — classificaria o eco como mensagem **recebida** e faria o
OPPER PRO **responder a si mesmo**: em produção, um laço de mensagens reais para
clientes reais.

A correção implementa a invariante explícita:

> **Somente o campo `messages` pode produzir linha `pending` (respondível).**

| Campo | Classificação | Persistência | Respondível? |
|---|---|---|---|
| `messages` | inbound novo | `direction=inbound`, `status=pending` | ✅ **sim** |
| `smb_message_echoes` | enviado pelo negócio | `outbound`, `status=sent`, contato = `to` | ❌ nunca |
| `history` (inbound) | histórico | `inbound`, `status=processed` | ❌ nunca |
| `history` (eco / `from` = negócio) | histórico | `outbound`, `status=sent` | ❌ nunca |
| `smb_app_state_sync` | catálogo de contatos | tabela nova `whatsapp_contacts` | ❌ n/a |
| `account_update` | evento de conta | apenas log mascarado | ❌ n/a |

A garantia é **estrutural**, não uma checagem a mais: `listPendingMessages` filtra
`direction='inbound' AND status='pending'`. Histórico entra como `processed`, eco
como `sent`. **Nenhuma mudança de schema foi necessária** para isso — a `CHECK`
existente (`pending|processed|sent|failed`) já cobria os dois valores.

Detalhes de implementação que valem registro:

- **Classificação por forma de `value`**, não por `change.field`. As chaves
  (`messages`, `message_echoes`, `history`, `state_sync`, `event`) são
  inequívocas; assim um rename do rótulo `field` pela Meta não quebra o parser.
- **Direção do histórico** usa dois sinais, na ordem em que a doc os apresenta:
  presença de `to` (sinal de eco do SMB) e, na ausência dele, comparação
  dígito-a-dígito de `from` com `metadata.display_phone_number`.
- **Idempotência por `wamid` estendida a todos os campos**, não só a `messages`.
  Sem isso, um *retry* da Meta bateria na `unique` de `wamid` e devolveria 500.
- **A sincronização de contatos é deliberadamente não-fatal**: se ela falhar, o
  webhook continua 200. Acoplar a ingestão de mensagem de cliente ao catálogo de
  contatos seria um péssimo negócio — a Meta reenviaria o lote inteiro e um
  endpoint "não saudável" pode ter a inscrição desabilitada.

### 22.4 Arquivos alterados

| Arquivo | Natureza | Motivo |
|---|---|---|
| `supabase/functions/whatsapp-bridge/index.ts` | modificado | Parser por campo + classificação de direção + persistência de eco/histórico/contato + log mascarado de `account_update`; `syncContact` no store; `DELETE` no helper REST; corpo da resposta de sucesso da Meta liberado |
| `supabase/functions/whatsapp-bridge/whatsapp-bridge_test.ts` | modificado | 10 testes novos de Coexistence; `FakeStore` com `syncContact` e busca de `wamid` nos dois lados; `process` lido via `globalThis` (TS2580) |
| `supabase/functions/whatsapp-bridge/whatsapp-bridge_integration_test.ts` | modificado | 1 teste de eco ponta a ponta; `discard()` nos 4 testes que vazavam corpo de resposta; `InMemoryStore` com `syncContact` |
| `supabase/migrations/20261016093000_whatsapp_coexistence.sql` | **novo** | Tabela `whatsapp_contacts` (RLS ligada, **sem** policies: só `service_role`). Único campo que exige storage próprio |

**A migration não foi aplicada.** Não houve `supabase db push`, `migration up`
nem qualquer escrita em banco. O arquivo é local, para entrar junto com o deploy
autorizado.

### 22.5 Testes executados e resultados

| Comando | Antes | Depois |
|---|---|---|
| `deno check supabase/functions/whatsapp-bridge/` | **2 erros** (TS2580 `process`) | **0 erros** (3 módulos) |
| `deno test --allow-net --allow-env supabase/functions/whatsapp-bridge/` | 40 passed / **4 failed** | **55 passed / 0 failed** |
| `node supabase/functions/whatsapp-bridge/whatsapp-bridge_test.ts` | 31/31 | **41/41** |

Testes novos (10 unitários + 1 de integração):

1. `smb_message_echoes` → outbound, nunca pendente, idempotente
2. `history` compartilhado → terminal, nunca pendente (não é respondido)
3. `history` compartilhado: redelivery do chunk inteiro não duplica
4. `history` declinado → 200 e nada persistido
5. `smb_app_state_sync`: `add` cria contato, `remove` apaga
6. falha na sincronização de contatos **não** derruba o webhook
7. `account_update` (`PARTNER_REMOVED`) → 200, sem persistir mensagem
8. payload misto (5 campos) → **só** `messages` fica pendente
9. `parseWebhook` classifica por forma de `value`, sem `change.field`
10. `parseWebhook` com objeto estranho / não-WABA não inventa eventos
11. (integração) eco do celular nunca vira pendente, ponta a ponta, e não chama a Meta

### 22.6 Problemas pré-existentes corrigidos no caminho

1. **`deno check` quebrado por TS2580.** Duas referências diretas a `process`
   faziam o type check do bridge falhar desde `dea88cf`. Um type check que sempre
   falha deixa de ser sinal: erros reais passariam despercebidos. Corrigido lendo
   `process` por `globalThis`, preservando a semântica dual Deno/Node.
2. **4 testes de integração falhando por vazamento de corpo de resposta.** A
   suíte reportava `Leaks detected` em vez do resultado da asserção. Corrigido
   com `discard()` nos testes que só checam status.
3. **Corpo da resposta de sucesso da Meta nunca liberado** (`handleReply`). Era a
   causa do vazamento real acima — um recurso/ conexão pendurada a cada envio
   bem-sucedido. Agora é liberado explicitamente.

### 22.7 Decisões abertas (PO) — não inventadas aqui

1. **Privacidade e retenção de `whatsapp_contacts`.** A tabela espelha a agenda do
   telefone, que pode conter pessoas sem relação com o ERP. Nada lê a tabela
   hoje. Decidir: manter, expurgar por idade, ou não espelhar.
2. **Política de ingestão do histórico.** Aceitar até 180 dias de conversas no
   relay é uma decisão de dados, não técnica. O número é do próprio negócio
   (consentimento trivial hoje), mas a política deve ser explícita antes de
   virar multiempresa.
3. **Escala do `history`.** A doc avisa que um webhook pode trazer milhares de
   mensagens e recomenda "capturar e processar de forma assíncrona". A
   implementação atual **processa sequencialmente**, sem teto e sem fila: a
   idempotência por `wamid` torna o *retry* da Meta convergente, mas um lote
   grande pode estourar o tempo de execução. Fila/`pg_cron` é trabalho à parte.
4. **Exibir eco e histórico no app.** A Meta exige que esses campos sejam
   "digeridos e exibidos no histórico da conversa" no app. O bridge agora os
   **persiste** e os separa corretamente, mas o lado Flutter **ainda não os
   mostra**: `lib/features/whatsapp/**` só consome `GET /inbox` (pendentes).
   Não há tela, nem consulta, nem contrato para o trail outbound/histórico — e
   decidir a UX disso (e se `whatsapp_contacts` chega à UI) é decisão de produto.

**Verificado e sem lacuna:** o resolvedor determinístico
(`WhatsAppClientResolver`) já normaliza telefone para dígitos
(`_onlyDigits`) antes de casar com `whatsappDigits`/`phoneDigits` do cadastro.
Como todos os contatos que o bridge grava agora também são somente-dígitos, o
contrato telefone → cliente → orçamento **permanece alinhado**; nada foi
alterado no lado Flutter deste checkpoint.

### 22.8 Checklist do que ainda depende da Meta ou do Marcelo

**Exige ação no painel da Meta (proibida nesta etapa):**

1. **Assinar** os campos `history`, `smb_app_state_sync` e `smb_message_echoes`
   na WABA `1804723044302346`.
2. Concluir o **Tech Provider**: *Análise do app* (a verificação da empresa foi
   relatada como concluída pelo PO).
3. Implementar/instalar o **Embedded Signup** com `sessionInfoVersion: "3"` e
   `featureType: "whatsapp_business_app_onboarding"` — **não existe no código**.
4. Rodar o onboarding de Coexistence e chamar
   `POST /{PHONE_ID}/smb_app_data` **uma vez, em até 24 h**.

**Exige decisão do Marcelo:**

5. As três decisões abertas de §22.7.
6. Revogar/rotacionar o token de usuário exposto (§20.5) — **ainda pendente**.
7. Autorizar o deploy do bridge + a aplicação da migration `20261016093000`
   (juntos; o código de contatos tolera a tabela ausente, mas não faz sentido
   separar).

### 22.9 Estado do D1 após esta etapa

**Ainda NÃO concluído**, e nada aqui autoriza dizer o contrário: não houve
onboarding, não houve número provisionado, **nunca chegou payload genuíno da Meta**
e nada foi implantado. O que mudou é que o bridge **deixou de ser um bloqueio**:
quando a Meta liberar o caminho, o recebimento e a separação com/sem resposta já
estão implementados e cobertos por 55 testes.

Bloqueio funcional remanescente: **o mesmo de §21.7** — provisionar o número
(Tech Provider/Coexistence), que depende da Meta.

---

## 23. Estado real do número na Graph API (16/10/2026, somente leitura)

**Método:** `GET` no Explorador da Graph API, na sessão autenticada do PO, com o app
*EventPRO* e a permissão `whatsapp_business_management` já selecionados. **Somente
leitura:** nenhum POST, nenhum DELETE, nenhuma alteração de configuração, nenhum
registro/migração, nenhum deploy.

### 23.1 Resposta literal

```http
GET /v26.0/1287165577816965?fields=platform_type,is_on_biz_app,code_verification_status,name_status
```

```json
{
  "platform_type": "NOT_APPLICABLE",
  "is_on_biz_app": false,
  "code_verification_status": "EXPIRED",
  "name_status": "AVAILABLE_WITHOUT_REVIEW",
  "id": "1287165577816965"
}
```

### 23.2 Leitura campo a campo

| Campo | Valor | Significado |
|---|---|---|
| `platform_type` | `NOT_APPLICABLE` | O número **não está** na Cloud API (seria `CLOUD_API`) nem em On-Premise. Sem plataforma atribuída. |
| `is_on_biz_app` | **`false`** | **Mudança material:** o número **não está** marcado como em uso no app WhatsApp Business. Isto **contraria** o bloqueio histórico de §9/§18.5 (`is_on_biz_app: true` + `ON_PREMISE`). |
| `code_verification_status` | `EXPIRED` | Houve **tentativa de verificação** cujo código **expirou**. Não está `VERIFIED`. |
| `name_status` | `AVAILABLE_WITHOUT_REVIEW` | Nome exibido **disponível sem análise** da Meta. Não é bloqueio. |
| `id` | `1287165577816965` | Confere com o secret corrigido em §21. |

### 23.3 O que isto muda

1. **O bloqueio histórico caiu.** O `is_on_biz_app: true` / `ON_PREMISE` que
   justificava *"Register endpoint is not available for SMB businesses"* **não
   aparece mais**. É **FATO** lido da API, não inferência.
2. **Continua NÃO apto a enviar.** `platform_type: NOT_APPLICABLE` ⇒ não há
   plataforma atribuída, logo **não está provisionado** para a Cloud API. Falta o
   registro.
3. **`EXPIRED` é informativo, não erro.** Indica que uma verificação foi iniciada
   e o código expirou — o caminho de registro já foi tocado alguma vez.

### 23.4 Divergência a resolver antes de agir (não concluída)

O PO informa que o número **segue em uso no WhatsApp Business App no celular**;
a API diz `is_on_biz_app: false`. As duas coisas **não podem** ser ambas verdadeiras
do ponto de vista da Meta. Hipóteses, **não verificadas**:

- o objeto do número foi recriado/religado e perdeu a associação com o app;
- o app do celular está conectado a **outro** número ou a outra conta;
- a associação existe no dispositivo mas não é refletida nesta consulta.

**Consequência prática:** `is_on_biz_app: false` é precisamente a **pré-condição
ausente** de Coexistence (que exige o número **ativo** no app, §22.1). Ou seja: a
consulta **não** confirma que Coexistence está viável — ao contrário, sugere que
agora o caminho viável é o **registro Cloud API** (§18.7, rota 2), que **remove o
número do app**.

Como a rota 1 (Coexistence) preserva o app e a rota 2 não, **a decisão de §18.7
continua sendo do PO** e ficou mais urgente, não mais simples.

### 23.5 Pendência de segurança reincidente (agravamento de §20.5)

O *snapshot* de acessibilidade do Explorador **voltou a incluir o valor do token
de acesso** (o campo `value` do `<input>`). O valor **não** foi reproduzido,
copiado, gravado em arquivo nem reutilizado, e nenhuma chamada foi feita com ele
(o `GET` acima usou a sessão do próprio Explorador).

Isto **reabre e agrava** §20.5: o token já era considerado comprometido e
**continua sem rotação**. Qualquer nova sessão no Explorador repete a exposição.
**Enquanto o token não for rotacionado, o uso do Explorador deve ser evitado.**

---

## 24. `/reply` honesto + pendências da revisão de segurança (16/10/2026)

### 24.1 Problema (evidência)

`handleReply` tratava qualquer `2xx` da Meta como prova de envio: descartava o
corpo, gravava `status: 'sent'` e respondia `{sent:true}`. Um `200` sem `messages[]`
— ou com corpo não-JSON — era registrado como **enviado**, exibindo no app uma
entrega que nunca foi confirmada.

### 24.2 Correção

O corpo da resposta passa a ser lido e o `wamid` exigido:

| Resposta da Meta | Antes | Agora |
|---|---|---|
| `2xx` com `messages[0].id` = `wamid.…` | `sent` | ✅ `sent`, grava o **wamid real** |
| `2xx` sem `wamid` utilizável | ❌ `sent` | `unconfirmed`, grava `failed`, resposta `sent:false` |
| Erro HTTP (4xx/5xx) | 502 | 502 (inalterado) |

O `wamid` real substitui o placeholder local `out-…`, o que também habilita o
casamento com webhooks de status futuros. A checagem exige o prefixo `wamid.` de
propósito: um **falso negativo** (dizer "não confirmado" para um envio que
funcionou) é visível e **não é reenviado automaticamente**, enquanto um **falso
positivo** mostraria uma entrega inexistente. O código de erro `unconfirmed`
chega ao app porque a resposta é `200` com `sent:false` — o cliente Flutter já
lê `error.code` nesse caminho.

### 24.3 Outras pendências fechadas na mesma revisão

1. **Vazamento de corpo nas chamadas ao Supabase.** `createSupabaseStore.request`
   lançava **antes** de consumir a resposta, deixando o stream aberto em toda
   chamada falha. O corpo agora é lido primeiro.
2. **Ordem `503` × assinatura.** O webhook respondia `503 not_configured` a um
   chamador **sem assinatura**, revelando se o backend tem credenciais Supabase.
   A verificação HMAC passou a ocorrer antes de qualquer checagem de configuração.

### 24.4 Testes

`deno check` **0 erros** · `deno test` **61 passed / 0 failed** · `node` **46/46**.
Novos: sucesso confirmado com wamid real; `200` sem wamid; corpo não-JSON; 9
formas degeneradas em laço; erro HTTP (400/401/429/500/503) nunca grava `sent`;
contrato de `extractConfirmedWamid`; e a versão não confirmada sobre HTTP real.

### 24.5 Pendência

Nenhuma dentro deste escopo. O `/reply` **ainda não foi exercitado contra a Meta
real** — o número não está provisionado (§25). Testes locais não são homologação.

---

## 25. Caminho oficial para habilitar Coexistence neste número (16/10/2026)

**Método:** leitura da doc oficial *Onboarding business app users* (Coexistence),
atualizada em 08/12/2025. Nenhuma escrita na Meta.

### 25.1 Critério oficial, e onde estamos

A própria Meta define o critério de sucesso (§ *Check onboarding status*):

> Se `is_on_biz_app` for `true` **e** `platform_type` for `CLOUD_API`, o número
> pode usar Cloud API **e** o app WhatsApp Business.

| Campo | Nosso valor (§23) | Critério |
|---|---|---|
| `is_on_biz_app` | `false` | precisa ser `true` |
| `platform_type` | `NOT_APPLICABLE` | precisa ser `CLOUD_API` |

**Fato:** pelos critérios da própria Meta, o número **não** está habilitado para
Coexistence nem para Cloud API. O `is_on_biz_app: false` **não bloqueia o
onboarding** — não consta da lista de requisitos —, e o fluxo é justamente
**iniciado dentro do app do celular** (*Conectar à Plataforma Business*), o que
(re)estabelece o vínculo. Ou seja: a divergência de §23.4 é um fato a esclarecer,
mas **não é o bloqueio**.

### 25.2 O bloqueio real: ser Provedor de Tecnologia ou Parceiro de Soluções

Lista de requisitos oficial (íntegra): app WhatsApp Business **≥ 2.24.17** · país
suportado · **"você já deve ser um Parceiro de Soluções ou Provedor de
Tecnologia"** · saber usar a Cloud API · callback capaz de digerir webhooks ·
**Embedded Signup com registro de sessão**.

**Portanto há dois caminhos oficiais, e só dois:**

| Rota | O que exige | Esforço | Preserva o app no celular? |
|---|---|---|---|
| **A — Provedor de Tecnologia** | Concluir o checklist ("Verificação da empresa" + **Análise do app**) e **implementar o Embedded Signup** (`featureType: whatsapp_business_app_onboarding`, `sessionInfoVersion: "3"`) | Alto: código + revisão da Meta | ✅ sim |
| **B — Parceiro de Soluções** | Onboarding **por meio de um BSP/parceiro existente**, sem construir o Embedded Signup | Médio: processo comercial, sem código | ✅ sim |

Não existe atalho: nada na documentação permite habilitar Coexistence por API
sem uma das duas condições.

### 25.3 Sequência exata do fluxo (fato documentado)

1. Configurar o Embedded Signup e **confirmar que a feature está ativa**: a tela
   de seleção de WABA é substituída pela opção de conectar a conta existente.
2. No celular: o cliente entra com o **número do app**, recebe um **código de
   verificação** e toca *Conectar à Plataforma Business*.
3. O cliente **confirma o compartilhamento do histórico** de conversas.
4. Conclusão → a janela recebe os asset IDs, o token de troca e o evento
   **`FINISH_WHATSAPP_BUSINESS_APP_ONBOARDING`** com `version: 3`.
5. Onboardar o cliente **como de costume, mas PULANDO o registro do número** —
   *"o número já está registrado"*. **Não chamar `/register`.**
6. **Em até 24 h**: `POST /{PHONE_ID}/smb_app_data` (contatos) e o pedido de
   histórico. Passado o prazo, é preciso *offboard* e refazer o fluxo.
7. Verificar com `is_on_biz_app` + `platform_type`.

**Consequência direta para o `code_verification_status: EXPIRED`:** o código é
gerado **pelo próprio fluxo**. O `EXPIRED` de hoje é resíduo de uma tentativa
anterior e **será substituído** por um código novo no próximo Embedded Signup.
Nada a corrigir antes.

### 25.4 Risco documentado a considerar antes de escolher a rota

A própria doc alerta: se o cliente **já trabalhou com um parceiro e ainda
compartilha a linha de crédito anterior**, pode receber erro ao migrar para um
novo parceiro. Dado o histórico deste número (§8/§9 — IDs anteriores e estado
`ON_PREMISE`), **é um risco real** e deve ser checado antes do passo 5.

### 25.5 Suporte oficial para destravar

Topic `WABiz: Onboarding` + `TechProvider: Onboarding`, Request Type
**`Embedded Signup - Coexistence Onboarding`** — exatamente o caso deste projeto.

### 25.6 Responsável e próximo passo

| Item | Responsável | Ação |
|---|---|---|
| Escolher entre rota A (Provedor de Tecnologia) e B (Parceiro de Soluções) | **Marcelo** | decisão de negócio; a rota B não exige código |
| Concluir a **Análise do app** | Marcelo | painel da Meta (rota A) |
| Assinar `history`, `smb_app_state_sync`, `smb_message_echoes` | Marcelo | painel da Meta |
| Implementar o Embedded Signup | dev | **não iniciado** — explicitamente fora do escopo das etapas noturnas |
| Rotacionar o token do Explorer (§20.5, §23.5) | Marcelo | pendência aberta e reincidente |

**Estado do D1: NÃO concluído.** Sem provisionamento, sem payload genuíno, sem
envio real autorizado.

---

## 26. Fechamento de L2/L3 e execução real dos testes (16/10/2026)

**Método:** revisão de código e **execução local** das suítes. Nenhuma escrita na
Meta, nenhum secret, nenhuma migration aplicada, nenhum deploy.

### 26.1 O que estava errado na revisão anterior (L1)

A revisão anterior (relatório de 16/10, 17:17) afirmou que a suíte de integração
era **inexecutável** por depender de `jsr:@std/assert`. **O diagnóstico estava
errado.** A causa real era apenas a **ausência do binário do Deno** no ambiente —
não uma incompatibilidade. O Deno é obtível via `npx`, sem instalação global e
**sem alterar um único arquivo**:

```bash
npx --yes deno test --allow-env --allow-net \
  supabase/functions/whatsapp-bridge/whatsapp-bridge_test.ts \
  supabase/functions/whatsapp-bridge/whatsapp-bridge_integration_test.ts
```

Reescrever a suíte para Node foi **rejeitado**: exigiria trocar `Deno.serve` por
`http.createServer` e reimplementar a conversão `Request`/`Response`, criando
divergência entre o harness e o runtime de produção (Edge Function = Deno). O
`node` continua servindo para a suíte unitária (é type-stripped e roda igual).

### 26.2 L2 — falha de envio deixa rastro

**Antes:** em `!upstream.ok` e na exceção de `fetch`, `handleReply` devolvia 502
**sem persistir nada** — a falha existia só em `console.log`. Apenas o caso
`unconfirmed` gravava linha.

**Agora:** novo `recordFailedReply()` grava uma linha outbound com
`status: "failed"`. O **status HTTP (502) e o `error.code` não mudaram** — o
contrato consumido pelo app é o mesmo. `GET /inbox` continua ignorando essas
linhas por construção (filtra `direction=inbound&status=pending`).

Persistência é *best-effort*: se o store estiver fora, a falha é registrada no
log e a resposta honesta de 502 é preservada (não se troca um erro por outro).

### 26.3 L3 — idempotência sob redelivery concorrente

**Antes:** `whatsapp_messages.wamid` é `UNIQUE`, mas os inserts eram POST simples.
Duas entregas concorrentes passavam ambas pelo `findMessageByWamid`, o INSERT
perdedor recebia **409**, `request` lançava e o webhook devolvia **500** — fazendo
a Meta reenviar algo que já estava gravado. Corrida idêntica em
`whatsapp_conversations.contact_identifier`.

**Agora:**
- `request()` ganhou um parâmetro `prefer` opcional; os inserts passam
  `resolution=ignore-duplicates`, então o INSERT perdedor é **no-op**, não 409.
- `createConversationIfMissing` detecta representação **vazia** (conflito
  ignorado) e **re-lê** para devolver o `id` do vencedor, em vez de inventar um
  segundo id.

**Decisão de design preservada de propósito:** o tratamento de conflito é
**por-INSERT**, não um `try/catch` genérico. Erro real de escrita (rede,
permissão) **continua lançando** → 5xx → Meta reenvia. Blindar tudo trocaria
"500 ocasional" por "mensagem de cliente perdida em silêncio", que é pior. Há
teste dedicado fixando essa garantia.

### 26.4 Testes

**Asserções ajustadas (3) — declaradas antes da implementação e aprovadas:**

| Teste | Antes | Agora |
|---|---|---|
| unit `reply: erro HTTP da Meta nunca registra envio como enviado` | `outbound.length === 0` | `=== 1` e `status === "failed"` |
| integração `Meta responde 500 → 502 provider_error, sem registrar envio` | `outbound.length === 0` | `=== 1` e `status === "failed"` |
| idem (nome do teste) | "sem registrar envio" | "com envio gravado como `failed`" |

A intenção documentada nos próprios nomes/comentários já era *"nunca registra
como **enviado**"* / *"must not be recorded as a **successful** outbound"*. A
asserção `length === 0` era **mais estrita que a intenção**; L2 vive exatamente
nessa diferença.

**Novos (+5):**

- `store: INSERT de mensagem pede resolution=ignore-duplicates` (inbound e outbound)
- `store: INSERT ignorado por conflito NÃO lança (evita 500)`
- `store: corrida na criação de conversa devolve o id do vencedor`
- `store: falha real de escrita continua lançando (Meta deve reenviar)`
- integração `redelivery CONCORRENTE do mesmo wamid → 200 nas duas e uma só linha`
  (usa `RacingWamidStore`, que força as duas entregas a passarem pelo pré-check e
  absorve o INSERT duplicado como o adaptador real agora faz)

**Resultados reais (executados, não estimados):**

| Comando | Resultado |
|---|---|
| `npx deno test` (unit + integração) | **66 passed / 0 failed** (era 61) |
| `node …/whatsapp-bridge_test.ts` | **50/50** (era 46) |
| `npx deno check …/index.ts` | **0 erros** |

### 26.5 Pendências que permanecem

1. **Migration `whatsapp_contacts` não aplicada** — `smb_app_state_sync` cai no
   `catch` não-fatal; nada quebra, mas a sincronização de contatos não acontece.
2. **Paridade de deploy não verificável localmente** — o local está à frente da
   versão em produção; confirmar o que está no ar exige rede para o Supabase.
3. **Token do Explorador sem rotação** (§23.5) — segue bloqueando o uso do
   Explorador.
4. **Registro do número** — bloqueio funcional final; depende de Meta/Tech Provider.

---

## Arquivos

**Versionados (commit `dea88cf`):**

- `supabase/functions/whatsapp-bridge/index.ts`
- `supabase/functions/whatsapp-bridge/whatsapp-bridge_test.ts`
- `supabase/migrations/20260827170000_whatsapp_bridge.sql`

**Preparados para versionamento (Fase 3, sem commit):**

- `supabase/config.toml`
- `test/features/whatsapp/**` (8 arquivos)
- `env.beta.json.example`
- `docs/tasks/D1-WHATSAPP-BRIDGE.md`
- `TASKS.md`
- `.gitignore` (passou a ignorar `.whatsapp-verify-token`)

**Ainda fora do versionamento (pendência da Fase D0):**

- `supabase/functions/djproai-model/**`

**Criados/alterados no trabalho de 16/10/2026 (§22), sem commit:**

- `supabase/migrations/20261016093000_whatsapp_coexistence.sql` — **novo**,
  **não aplicado**
- `supabase/functions/whatsapp-bridge/index.ts` — campos de Coexistence
- `supabase/functions/whatsapp-bridge/whatsapp-bridge_test.ts` — +10 testes
- `supabase/functions/whatsapp-bridge/whatsapp-bridge_integration_test.ts` —
  +1 teste, correção de vazamento de corpo

**Alterados no fechamento de L2/L3 (§26), sem commit:**

- `supabase/functions/whatsapp-bridge/index.ts` — `recordFailedReply()`,
  parâmetro `prefer` em `request()`, `resolution=ignore-duplicates` nos inserts,
  re-leitura do `id` em `createConversationIfMissing`
- `supabase/functions/whatsapp-bridge/whatsapp-bridge_test.ts` — 3 asserções
  ajustadas, +4 testes de adaptador
- `supabase/functions/whatsapp-bridge/whatsapp-bridge_integration_test.ts` —
  `startHarness`/`withHarness` aceitam store injetável, `RacingWamidStore`,
  +1 teste de concorrência, 1 asserção ajustada

**App (working tree):**

- `lib/features/whatsapp/**`
- `lib/core/database/tables.dart`, `app_database.dart`, `daos/whatsapp_interactions_dao.dart`
- `lib/app/router/app_router.dart`
