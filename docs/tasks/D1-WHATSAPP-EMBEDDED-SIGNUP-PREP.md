# D1.2 — WhatsApp Embedded Signup: revisão e preparo para o `config_id`

**Data:** 25/10/2026
**Branch:** `feature/whatsapp-aprovacao-embedded-signup`
**Commits:** `6added7` (aprovação manual + signup isolado) · `daeaf47` (UI)
**Checkpoint:** `.backups_eventpro/whatsapp_aprovacao_embedded_20261025/` (8 arquivos + SHA-256)
**Estado:** preparação concluída. Nenhum deploy, migration, secret, REGISTER ou mensagem real.

---

## 1. Resultado da revisão

| # | Achado | Gravidade | Evidência | Situação |
|---|---|---|---|---|
| F1 | `redirect_uri` existe no modelo mas **nunca era preenchido**: a URL de autorização saía sem ele | **Alta** — o diálogo OAuth da Meta recusa sem `redirect_uri` | `whatsapp_signup_config.dart:54` + providers sem `redirectUri` | **corrigido** nesta revisão: `WHATSAPP_SIGNUP_REDIRECT_URI` |
| F2 | `session_info` é lido da query string, mas a Meta **não o envia por redirect** — só por `window.postMessage` do JS SDK | **Alta** — bloqueia o fim do fluxo mesmo com `config_id` | `loopback_signup_launcher.dart:123` | **aberto** (B2) |
| F3 | A URL de retorno precisa da porta efêmera do loopback, mas `begin()` roda **antes** do `bind()` | Média — parte do desenho da página hospedada | `whatsapp_onboarding_controller.dart` (`start`) | **aberto** (B3, com desenho pronto) |
| F4 | Falha em `requestPlan` sempre reporta `invalidSession`, qualquer que seja a causa real | Baixa — mensagem imprecisa na tela | `whatsapp_onboarding_controller.dart` | registrado, não corrigido |
| F5 | `WhatsAppOnboardingClient` trata `dryRun` como `true` quando a resposta de erro não traz o campo | Baixa — só afeta o rótulo | `data/whatsapp_onboarding_client.dart` | registrado |

Nenhum achado afeta o **D1.1** (aprovação manual): aquele fluxo está fechado e testado.

---

## 2. Bloqueios técnicos restantes

### B1 — `redirect_uri` (RESOLVIDO)
`WHATSAPP_SIGNUP_REDIRECT_URI` agora alimenta o modelo. Ainda precisa de um valor real,
que só existe depois que a página de retorno existir.

### B2 — `session_info` não chega por redirect (BLOQUEIA O FIM DO FLUXO)

O Embedded Signup entrega dois objetos por caminhos diferentes:

| Dado | Como chega | Temos? |
|---|---|---|
| `code` | redirect ou callback do `FB.login` | sim |
| `session_info` (`waba_id`, `phone_number_id`, `is_on_biz_app`) | `window.postMessage` (`WA_EMBEDDED_SIGNUP`, `sessionInfoVersion: "3"`) | **não** |

Consequência: no caminho atual (navegador do sistema + loopback), o `code` chega e o
`session_info` não. O fluxo recusa em `invalidSession` — corretamente, porque sem
`waba_id`/`phone_number_id` não há como montar o onboarding.

**Existe teste que comprova essa recusa:** `sessionInfo truncado não chama o servidor`.

### B3 — porta do loopback no `state` (consequência de B2)

A página hospedada precisa saber para onde devolver. Desenho recomendado, **não
implementado** (depende de aprovação, pois muda a interface do launcher):

1. `launcher.prepare()` → faz o `bind` e devolve a porta;
2. `flow.begin(loopbackPort: port)` → o `state` passa a ser `base64url({"n":"<nonce 32>","p":<porta>})`;
3. `launcher.launch(url)` → a página hospedada recebe o `state` opaco e o devolve intacto;
4. `flow.complete()` → decodifica o `state`, compara **só o nonce** e aceita a resposta.

O nonce continua imprevisível e de uso único; a porta não é segredo. O ganho é que a
página hospedada não precisa de configuração prévia por instalação.

### O que B2/B3 **não** são
Não são bloqueios da Meta, não dependem do `config_id` e não exigem nenhuma conta nova.
São trabalho nosso, estimado em ~1 dia, mais a hospedagem de uma página estática HTTPS.

---

## 3. Checklist para receber o `config_id`

Ordem importa: os itens 1–3 são pré-requisito dos demais.

| # | Item | Onde | Valor esperado |
|---|---|---|---|
| 1 | **App em modo Live** | App Dashboard → topo | `Live` (não `Development`) |
| 2 | **Verificação da empresa** | Business Suite → Central de Segurança | já concluída em 24/10 — **reconfirmar** |
| 3 | **Tech Provider** | App Dashboard → caso de uso WhatsApp → Tech Provider | onboarding concluído |
| 4 | **App Review — permissões** | App Dashboard → App Review | `whatsapp_business_messaging`, `whatsapp_business_management`, `business_management` com **acesso avançado** |
| 5 | **Login do Facebook para Empresas** | App Dashboard → Produtos → *Login do Facebook para Empresas* | produto adicionado |
| 6 | **Configuração de login** | idem → *Configurações* → **Criar configuração** → tipo **WhatsApp Embedded Signup** | gera o `config_id` |
| 7 | **Ativos na configuração** | dentro da configuração criada | WhatsApp Business Account habilitada; as 3 permissões do item 4 |
| 8 | **Valid OAuth Redirect URIs** | App Dashboard → Login do Facebook → Configurações | URL **HTTPS** da página de retorno (B2) |
| 9 | **App Domains** | App Dashboard → Configurações básicas | domínio da página de retorno |
| 10 | **Privacy Policy URL** | Configurações básicas | obrigatória para o app sair de Development |
| 11 | **`config_id`** | tela da configuração (item 6) | sequência numérica |

> Só o item 11 é segredo de ninguém — `config_id` e `app_id` são públicos. **O `app_secret`
> continua exclusivamente no servidor** e não deve ser colado em chat, arquivo ou define.

### Defines que passam a existir

```bash
--dart-define=WHATSAPP_SIGNUP_APP_ID=1061129130067263
--dart-define=WHATSAPP_SIGNUP_CONFIG_ID=<config_id do item 11>
--dart-define=WHATSAPP_SIGNUP_REDIRECT_URI=<URL HTTPS da página de retorno>
--dart-define=WHATSAPP_ONBOARDING_ENDPOINT=<url da function, após deploy>
--dart-define=WHATSAPP_ONBOARDING_KEY=<chave, após deploy>
--dart-define=WHATSAPP_PHONE_NUMBER_ID=1287165577816965   # trava do registro
```

`WHATSAPP_ALLOW_REGISTER` **não entra** nesta etapa.

---

## 4. Checklist de validação quando o `config_id` chegar

Executar em build de homolog, sem deploy e sem `WHATSAPP_ALLOW_REGISTER`.

| # | Passo | Esperado |
|---|---|---|
| 1 | Abrir WhatsApp → ícone de link no cabeçalho | tela "Conectar WhatsApp" |
| 2 | Conferir o card de status | "Não iniciado" |
| 3 | Clicar em "Abrir diálogo da Meta" | navegador abre com `client_id`, `config_id`, `extras.featureType=whatsapp_business_app_onboarding`, `sessionInfoVersion=3`, `state` de 32 chars, `redirect_uri` |
| 4 | Cancelar o diálogo na Meta | app mostra "O diálogo foi cancelado ou não devolveu o código" — **nunca** "pronto" |
| 5 | Reabrir e concluir com o número `+55 67 9257-2033` | card "Ativos autorizados" com WABA `1804723044302346` e número `1287165577816965` |
| 6 | Verificar "WhatsApp Business App" | `sim` — se vier `não`, o app interrompe de propósito |
| 7 | Clicar em "Ver plano" com PIN de 6 dígitos | lista de etapas; **nada** é registrado |
| 8 | Inspecionar a resposta no log do bridge | `dryRun: true`, sem `access_token`, telefone mascarado |
| 9 | Tentar "Registrar número" | **desabilitado**, com aviso de build bloqueado |
| 10 | Reabrir a tela | tentativa anterior descartada (`autoDispose`) |

Os passos 1–3 e 9 já estão cobertos por teste automatizado. Os passos 4–8 dependem da
Meta e só podem ser verificados manualmente.

---

## 5. O que permanece proibido nesta fase

Deploy · migration · secrets · REGISTER · onboarding real · mensagens · merge · promoção.
O número deve continuar exatamente em `is_on_biz_app: true` / `platform_type: ON_PREMISE`.

---

## 6. Próximo passo recomendado

**Implementar B2 + B3** (página de retorno + porta no `state`), que é o único trabalho
restante que **não** depende da Meta. Depois disso, `config_id` + URL hospedada fecham o
fluxo de ponta a ponta sem tocar no número.

---

## 7. Checkpoint seguinte — B2 + B3 (implementado)

O trabalho descrito na seção 6 está concluído: página estática HTTPS de retorno,
`state` com nonce + porta do loopback e ciclo `prepare → begin → launch`.
Detalhes, hospedagem e limitações em
[`D1.3-WHATSAPP-RETORNO-HTTPS.md`](D1.3-WHATSAPP-RETORNO-HTTPS.md).
