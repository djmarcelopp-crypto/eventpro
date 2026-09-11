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

**App (working tree):**

- `lib/features/whatsapp/**`
- `lib/core/database/tables.dart`, `app_database.dart`, `daos/whatsapp_interactions_dao.dart`
- `lib/app/router/app_router.dart`
