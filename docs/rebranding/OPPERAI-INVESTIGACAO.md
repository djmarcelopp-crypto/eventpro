# OPPERAI — INVESTIGAÇÃO E PLANO DE REBRANDING

> **Status:** investigação concluída — **nenhuma alteração de código realizada**
> **Data:** 25/09/2026
> **Identidade vigente:** PPX ONE (preservada)
> **Identidade candidata:** OPPERAI — *Inteligência para Eventos*
> **Escopo desta etapa:** investigar · documentar · planejar (sem implementar)

---

## Índice

1. [Situação da marca](#1-situação-da-marca)
2. [Conflitos encontrados](#2-conflitos-encontrados)
3. [OPPER AI — análise específica](#3-opper-ai--análise-específica)
4. [INPI](#4-inpi)
5. [App Store](#5-app-store)
6. [Google Play](#6-google-play)
7. [Mercado de eventos](#7-mercado-de-eventos)
8. [Domínios](#8-domínios)
9. [Ocorrências PPX ONE no projeto](#9-ocorrências-ppx-one-no-projeto)
10. [Mapa completo do futuro rebranding](#10-mapa-completo-do-futuro-rebranding)
11. [Preservação do projeto](#11-preservação-do-projeto)
12. [Riscos](#12-riscos)
13. [Próximo passo](#13-próximo-passo)

---

## 1. Situação da marca

### 1.1 Arquivos MASTER VISUAL — confirmados

> ⚠️ **Divergência de nomenclatura:** a pasta não se chama `MASTER VISUAL REFERENCIA/`, e sim
> **`EVENTPRO_MASTER_VISUAL_REFERENCE/`** (a mesma dos visuais anteriores). O ícone também está
> grafado `Icone Opperai.png` (I maiúsculo), não `icone opperai.png`.
> Os arquivos existem e **não foram modificados**.

| Arquivo | Caminho exato | Dimensões | Formato | Tamanho | SHA-256 |
|---|---|---|---|---|---|
| Opperai.png | `/Users/marcelodj/eventpro/EVENTPRO_MASTER_VISUAL_REFERENCE/Opperai.png` | **1536 × 1024** | PNG, 8-bit RGB, **sem alpha** | 1.524.685 B (1,45 MB) | `e14af34f996323de56336e2a0b5993d9298a3bd1c07b70b3170862c55c8e293d` |
| Icone Opperai.png | `/Users/marcelodj/eventpro/EVENTPRO_MASTER_VISUAL_REFERENCE/Icone Opperai.png` | **1254 × 1254** | PNG, 8-bit RGB, **sem alpha** | 1.172.941 B (1,11 MB) | `d483da14eea4eb675ee3b7845d2ea40cad98b0e6fb543e63adc44eacc32c9b9e` |

**Leitura da identidade (medida, não estimada):**

- Luminância média **23/255** (lockup) e **46/255** (ícone) → identidade **dark-first**
- Acentos concentrados em **H 30–60° (âmbar/ouro/bronze)**:
  `#E3B746` (ouro) · `#AC6A11` / `#8E591A` (bronze) · `#FEF280` (ouro claro)
- Fundo `#000000`–`#020202`
- **Observação estratégica:** cromaticamente é **quase idêntica ao PPX ONE** (ouro sobre preto).
  O rebranding é, em essência, **troca de nome/forma, não de paleta** — reduz muito o esforço de tema.

### 1.2 Leitura honesta do nome

`OPPER` (operação/gestão, do inglês *operate*) + `AI`. É um **nome genérico-descritivo** em inglês,
construído sobre um radical que já existe como palavra.

- **A favor:** memorável, curto, pronunciável em PT-BR.
- **Contra:** "Opper" **não é um neologismo** — já é palavra/sobrenome e **já é marca em uso ativo
  por ao menos 5 entidades distintas**. Nomes genéricos têm proteção marcária **estruturalmente mais frágil**.

---

## 2. Conflitos encontrados

| # | Entidade | País | Segmento | Onde | Relevância |
|---|---|---|---|---|---|
| 1 | **Opper Technology AB** ("Opper AI") | 🇸🇪 Suécia | Gateway de LLM / infra de agentes IA | `opper.ai`, GitHub, PyPI, npm | 🔴 **crítica** |
| 2 | **Opper AI** (provável entidade distinta) | (n/d) | Captura de conhecimento industrial, integra **ERP/MES** | `opper-ai.com` | 🟠 **alta** |
| 3 | **Opper** (PinWout Venture Corp.) | (n/d) | App de produtividade com IA/ML | App Store + Google Play | 🟠 **alta** |
| 4 | **OPPER INC.** | EUA | App NIL (patrocínio universitário) | App Store | 🟡 média |
| 5 | **Opper Construction** | (n/d) | Gestão de obra/**orçamentos** | Google Play | 🟡 média |
| 6 | Opper Cosméticos Ltda | 🇧🇷 Brasil | Cosméticos — **BAIXADA** (encerrada) | Diadema/SP | 🟢 baixa |

---

## 3. OPPER AI — análise específica

### 3.1 Quem é

**Opper Technology AB** — Enebyberg/Estocolmo, Suécia. Fundada **2023**. ~5–11 funcionários.
Captou **US$ 5,29M** (Luminar Ventures, Emblem/Paris, Greens Ventures). Site `opper.ai`.

**Produto:** infraestrutura de IA para desenvolvedores — gateway de LLM (700+ modelos),
control plane de agentes, observabilidade, SDK de agentes. Hospedagem EU/GDPR.

### 3.2 🔴 O achado mais grave da investigação

A empresa **publica software com o nome exato `opperai`**:

| Pacote | Registro | Nome |
|---|---|---|
| Python | PyPI | **`opperai`** |
| TypeScript | npm | **`opperai`** |
| CLI | npm | `@opperai/cli` |
| Agentes | npm | `@opperai/agents` |
| Repositório | GitHub | `opper-ai/opper-sdks` |

Isso é qualitativamente pior que "nome parecido": é **o string `opperai` já estabelecido como
identificador de produto de software de IA**, com `pip install opperai` / `npm install opperai`
documentados publicamente.

### 3.3 Avaliação concreta do risco

**Fatores que AGRAVAM:**

- Mesmo radical, mesma ordem, mesma leitura fonética
- **Mesmo setor amplo:** software, SaaS, IA
- **Nosso produto tem IA de verdade** (ONE IA) — a semelhança não é casual
- A entidade #2 (`opper-ai.com`) integra **ERP** — nosso produto **é** um ERP
- Uso comercial contínuo e documentado → base para oposição/reivindicação

**Fatores que ATENUAM:**

- **Geografia:** Suécia/EU vs Brasil — proteção marcária é **territorial**
- **Público:** devs/builders de IA vs gestores de eventos
- **Produto:** infraestrutura de inferência vs ERP vertical de eventos
- **Nenhum produto OPPER de gestão de eventos foi encontrado** (seção 7) — nosso nicho exato está livre

**Classificação: 🔴 MUITO ALTO** para uso internacional; **🟠 ALTO** se o escopo for estritamente Brasil.

> **Motivo:** não é confusão de consumidor final, é **conflito de sinalização no mesmo setor
> (tech/IA/software)** com antecedência de uso documentada e software publicado sob o nome idêntico.

### 3.4 Riscos secundários

- **`opper-ai.com`** declara "AI Know … integra **MES ou ERP**". Um ERP de eventos com IA chamado
  OPPERAI é **descritivamente vizinho** desse produto.
- **App "Opper"** (to-do com ML, US$ 21,99) está **nas duas lojas** — afeta Fase B (store listing).

---

## 4. INPI

### 4.1 O que consegui fazer

Localizei e acessei a **API oficial** do novo portal do INPI:

```
https://api-servicos.busca.inpi.gov.br/api/trademarks/search   → existe (POST; GET = 405)
https://api-servicos.busca.inpi.gov.br/api/{patents,software,industrial-designs,tech-transfer}
```

Também reconstruí o contrato de busca a partir do bundle (`mark_name`, `process_number`,
`holders.name`, `classification_code`, `specifications.nice_class_code`, `status`, etc.).

### 4.2 Limitação — leia com atenção

A API **responde 200 mas ignora o corpo da consulta** e devolve sempre a mesma página default
(testados **12 formatos** de body: `search_fields`, `query`, `text`, `term`, `search`, `values[]`,
`pre_search_filters` — todos idênticos). O endpoint exige o contrato completo da sessão do SPA.

**Portanto: NÃO é possível declarar situação marcária no INPI por esta via.**
Não foram obtidos número de processo, titular, classe nem situação.

### 4.3 O que É verificável (e foi verificado)

| Consulta | Fonte oficial | Resultado |
|---|---|---|
| `opperai.com.br` | Registro.br (exact match) | ✅ **sem registro** (`% No match`) |
| `opperai.app.br` | Registro.br | ✅ **sem registro** |
| `opper.com.br` | Registro.br | ❌ registrado — FTS Artigos do Vestuário Ltda (exp. 15/07/2026) |
| `oppera.com.br` | Registro.br | ❌ registrado — Toweb Brasil Ltda EPP (exp. 20/09/2027) |
| Opper Cosméticos Ltda | Receita Federal | situação **BAIXADA** |

### 4.4 Classificação de risco marcário

| Termo | Risco | Motivo |
|---|---|---|
| **OPPERAI** | 🔴 **muito alto** | Radical em uso ativo por múltiplas entidades tech; semelhança com `opperai` (software) e `Opper AI` (ERP/infra IA) |
| **OPPER AI** | 🔴 **muito alto** | Colide quase literalmente com **duas** empresas ativas de IA |
| **OPPERA** | 🟠 alto | Domínio `.com.br` já tomado; derivado direto de radical ocupado |
| **OPPER** | 🟠 alto | Radical puro; usado por 5+ entidades, incl. 2 apps nas lojas |

> **Recomendação de método:** a verificação definitiva exige consulta ao **portal oficial**
> (`servicos.busca.inpi.gov.br`, busca por radical nas classes de Nice **9, 35, 42**),
> idealmente por **agente de PI**. Fazer **antes** de qualquer decisão de rebranding.

---

## 5. App Store

| App | Desenvolvedor | Categoria | Finalidade | Proximidade |
|---|---|---|---|---|
| **Opper** (`id6743496949`) | PinWout Venture Corp. | Produtividade | To-do inteligente com **ML**, boards, colaboração, **US$ 21,99** | 🔴 **alta** |
| **OPPER: NIL Sponsorships** (`id6444435567`) | OPPER INC. | Esportes/Negócios | Conecta atletas universitários a patrocinadores | 🟡 média |

---

## 6. Google Play

| App | Package | Categoria | Finalidade | Proximidade |
|---|---|---|---|---|
| **Opper** | `opper.pinwout.com` | Produtividade | Mesmo to-do inteligente | 🔴 **alta** |
| **Opper Construction** | `com.opperconstruction.projecthubyue` | Negócios | Obra, **orçamentos**, serviços, planejamento | 🟠 **alta** |

> ⚠️ **Impacto na Fase B:** o nome "Opper" já está **ocupado nas duas lojas**. Um `OPPERAI` na
> App Store/Play conviveria com apps homônimos na mesma categoria — risco de ASO e de questionamento.

---

## 7. Mercado de eventos

**Resultado: nenhum produto de gestão de eventos chamado OPPER/OPPERAI foi encontrado.**

A Opper AI (Suécia) é infraestrutura de IA — não tem inscrições, bilhetes, agenda, participantes
ou fornecedores.

**Conclusão:** o **nicho vertical (ERP de eventos) está desocupado** sob o nome OPPER.
O conflito é **horizontal (tech/IA/software)**, não vertical.

---

## 8. Domínios

| Domínio | Situação | Observação |
|---|---|---|
| `opper.ai` | 🔴 **ATIVO** | Opper Technology AB — AWS, site no ar |
| `opperai.com` | 🟡 **registrado, à venda** | Spaceship; criado **14/07/2025**, expira 14/07/2027. Parked ("Domain for sale") — provável investidor especulativo |
| **`opperai.com.br`** | ✅ **sem registro** | Registro.br: `% No match` |
| **`opperai.app.br`** | ✅ **sem registro** | — |
| `oppera.ai` | ✅ sem DNS | provavelmente livre |
| `opperai.app` / `opperai.io` | ✅ sem DNS | provavelmente livres |
| `opper.com.br` | ❌ registrado | FTS Artigos do Vestuário (exp. 07/2026) |
| `oppera.com.br` | ❌ registrado | Toweb Brasil (exp. 09/2027) |

> `opperai.com.br` está livre — é o ativo mais barato e decisivo. Nenhum domínio foi comprado.

---

## 9. Ocorrências PPX ONE no projeto

### 9.1 Números globais

| Padrão | Arquivos | Ocorrências |
|---|---|---|
| `PPX ONE` | **51** | 80 |
| `PPX_ONE` / `PPXONE` | 0 / 1 | 0 / 1 |
| `EventPRO` | 86 | 127 |
| `EVENTPRO` | 30 | 41 |
| `eventpro` | **966** | **4830** |
| `com.example.eventpro` | 8 | 24 |

### 9.2 🔑 Distinção crítica — branding vs estrutura

| Categoria | Volume | Ação no rebranding |
|---|---|---|
| `package:eventpro/` (imports Dart) | **4.576** | 🚫 **NÃO TOCAR** — é o package name |
| Caminhos `eventpro/` (paths) | 4.602 | 🚫 **NÃO TOCAR** — estrutura |
| `name: eventpro` (pubspec) | 1 | 🚫 **NÃO TOCAR** |
| `com.example.eventpro` | 28 | ⚠️ **Fase C** — decisão do PO |
| **Branding visível** (`PPX ONE`) | **~80** | ✅ **Fase A/B** |

Ou seja: **os 4.830 `eventpro` são 99% estrutura**, não marca. O rebranding visível mexe em ~80 pontos.

### 9.3 Tabela de auditoria

| Referência | Arquivo | Tipo | Impacto |
|---|---|---|---|
| `PPX ONE` × 11 | `*_page_header.dart` (catalog, clients, quotes, contracts, billing, financial, logistics, team, equipment, operations) | Flutter/visual | Cabeçalho de página — **alto** |
| `PPX ONE` | `lib/core/navigation/app_shell.dart:111` | Flutter/visual | **Sidebar** — alto |
| `PPX ONE — Plataforma Inteligente para Eventos` | `lib/app/splash_screen.dart:37` | Flutter/visual | **Splash/entrada** — alto |
| `ppx_one_wordmark.png` | `lib/app/splash_screen.dart:40` | Flutter/asset | **Logo** — alto |
| `PPX ONE` | `macos/Runner/Info.plist` (×2) | macOS | Nome no Dock/menu — alto |
| `PPX ONE` | `pubspec.yaml:98` (comentário) | doc | baixo |
| `'Documento gerado por PPX ONE • Plataforma Inteligente…'` | `contract_pdf_document_builder.dart:1078` | **PDF** | Rodapé de contrato — alto |
| `creator/author: 'PPX ONE'` | `contract_pdf_document_builder.dart:54`, `operational_checklist_pdf_document_builder.dart:65-66` | **PDF** | Metadado — médio |
| `PPX ONE • Checklist Operacional • …` | `operational_checklist_pdf_document_builder.dart:163` | **PDF** | Rodapé — alto |
| `quote_pdf_logo_loader_service.dart` (×4 docstrings) | quotes/pdf/services | Flutter/asset | Fallback de logo em PDF — médio |
| `'Olá! Este é o atendimento do PPX ONE.'` | `whatsapp_response_builder.dart:36` | **WhatsApp** | Texto enviado a cliente — alto |
| `'Olá! Sou a ONE IA, a assistente do PPX ONE.'` | `play_local_pipeline.dart:2022` | Flutter/IA | Saudação — alto |
| `'Inteligência integrada à PPX ONE'` | `play_widgets.dart:2657`, `play_page.dart:102` | Flutter/IA | Subtítulo ONE IA — alto |
| `'…nenhuma alteração no PPX ONE'` × ~10 | `local_assistant_*`, `local_play_*` | Flutter/IA | Mensagens do assistente — médio |
| `'Você é o assistente… do PPX ONE, um ERP'` | `local_play_model_request_builder.dart:16,79,82,132` | Flutter/**prompt IA** | Prompt do modelo — médio |
| `'Este compromisso faz parte da demonstração do PPX ONE'` | `agenda_occupancy_detail_sheet.dart:358`, `agenda_screen.dart:194` | Flutter/dados | Texto gravado em **dados** — médio |
| `PPX ONE` | 10 arquivos em `test/` | **teste** | Asserções de marca — médio |
| `EventPRO` | `README.md`, `PROJECT.md`, `TASKS.md`, `ARCHITECTURE.md`, `DESIGN_SYSTEM.md` + 4 relatórios | **documentação** | 🟡 ainda com nome antigo |
| `eventpro` | `macos/Runner/Configs/AppInfo.xcconfig` (`PRODUCT_NAME`, `PRODUCT_BUNDLE_IDENTIFIER`) | macOS/**técnico** | 🚫 Fase C |
| `eventpro` | `android/app/build.gradle.kts` (namespace, applicationId), `AndroidManifest.xml` (`android:label`) | Android | ⚠️ **NÃO foi rebrandado** |
| `Eventpro`/`eventpro` | `ios/Runner/Info.plist` (`CFBundleDisplayName`), `project.pbxproj` | iOS | ⚠️ **NÃO foi rebrandado** |
| `eventpro` | `web/manifest.json`, `web/index.html` | Web | ⚠️ **NÃO foi rebrandado** |
| `eventpro` | `linux/CMakeLists.txt`, `my_application.cc`; `windows/runner/Runner.rc`, `main.cpp` | Linux/Windows | ⚠️ **NÃO foi rebrandado** |
| `eventpro` | `com.example.eventpro` em `.kt`, `.cc`, `.plist`, `.kts` | Bundle ID | 🚫 Fase C |
| `project_id = "djproai"`, `app.eventpro.com.br` (comentários) | `supabase/config.toml` | **Supabase** | 🚫 Fase C |
| `EventPRO` (×4) | `lib/features/whatsapp/` docstrings | Flutter/comentário | baixo |
| `eventpro` | `PlayLocalSpeechPlugin.swift` | macOS/nativo | 🚫 técnico |
| `MASTER-EVENTPRO-DJPROAI-2026-08-23`, `PPX_ONE_PRE_REBRANDING_BASELINE` | tags Git | **Git** | 🚫 preservar |

### 9.4 🔎 Achado: o rebranding PPX ONE foi **só de macOS**

| Plataforma | Nome exibido hoje |
|---|---|
| **macOS** | ✅ `PPX ONE` |
| Android | ❌ `eventpro` |
| iOS | ❌ `Eventpro` |
| Web | ❌ `eventpro` |
| Linux/Windows | ❌ `eventpro` |

Dívida técnica do rebranding anterior — não foi concluído.

### 9.5 Assets

| Arquivo | SHA-256 (16) | Estado |
|---|---|---|
| `assets/branding/ppx_one/ppx_one_logo_master.png` | `69ded73aed7c4233…` | vigente |
| `assets/branding/ppx_one/ppx_one_wordmark.png` | `deb6a699c8e7ac9c…` | vigente (splash) |
| `assets/branding/ppx_one/ppx_one_app_icon.png` | `a651ae02ffbddf2b…` | vigente (ícone) |
| `assets/branding/eventpro_logo.png` | `f3d3072a2d8c045d…` | 🟡 legado — ainda no `pubspec.yaml:97` |
| `assets/images/logo_eventpro_v2.png` | `ea202b797e228a5f…` | 🟡 legado — declarado |

---

## 10. Mapa completo do futuro rebranding

### FASE A — Identidade Visual

| Item | Local | Esforço |
|---|---|---|
| Logo/wordmark | `assets/branding/` (novo) + splash + 11 page headers + sidebar | médio |
| Ícone app | `macos/.../AppIcon.appiconset/` (7 tamanhos, 16→1024) | médio |
| App icon | derivar de `Icone Opperai.png` (1254×1254, **sem alpha** → precisará recorte) | médio |
| Favicon / web | `web/favicon.png`, `manifest.json`, `index.html` | baixo |
| PDFs | `contract_pdf_document_builder`, `operational_checklist_pdf_document_builder`, `quote_pdf_logo_loader_service` | médio |
| Tema | 🟢 **mínimo** — paleta ouro/preto compatível | baixo |
| Legado | remover `eventpro_logo.png`, `logo_eventpro_v2.png` do `pubspec` | baixo |

### FASE B — Identidade do App

| Item | Onde |
|---|---|
| Nome exibido macOS | `macos/Runner/Info.plist` (`CFBundleName`, `CFBundleDisplayName`) |
| Android label | `android/app/src/main/AndroidManifest.xml` (`android:label`) |
| iOS display | `ios/Runner/Info.plist` (`CFBundleDisplayName`) |
| Web | `web/manifest.json` (`name`, `short_name`), `index.html` (`<title>`, `apple-mobile-web-app-title`) |
| Linux/Windows | `my_application.cc` (títulos), `Runner.rc` (`ProductName`, `FileDescription`) |
| Store listing | 🟠 ver seções 5 e 6 — "Opper" já ocupado nas lojas |

### FASE C — Identidade Técnica 🚫 *(NÃO ALTERAR — decisão futura)*

| Item | Valor atual | Risco |
|---|---|---|
| Bundle ID macOS | `com.example.eventpro` (`AppInfo.xcconfig`) | 🔴 quebra: App Store, notarização, keychain, container |
| Android `applicationId`/`namespace` | `com.example.eventpro` | 🔴 quebra: Play Store, assinatura |
| iOS bundle id | `com.example.eventpro` | 🔴 quebra: provisioning, certificados |
| package name Dart | `eventpro` (`pubspec`) | 🔴 quebra: 4.576 imports |
| Supabase `project_id` | `djproai` | 🔴 quebra backend |
| URLs / CORS | `app.eventpro.com.br` (comentários) | 🟠 |
| Deep links / OAuth / notificações | a mapear | 🟠 |
| WhatsApp bridge | `supabase/functions/whatsapp-bridge` | 🟠 |

> **Nota técnica:** `com.example.*` é o namespace de exemplo do Flutter — provavelmente **já precisa**
> ser trocado antes de publicar, independentemente do nome. Container sandbox do macOS =
> `~/Library/Containers/com.example.eventpro/` → **trocar o bundle ID move o banco de lugar**.
> É o risco #1 da Fase C.

### FASE D — Documentação

`README.md`, `PROJECT.md`, `TASKS.md`, `ARCHITECTURE.md`, `DESIGN_SYSTEM.md`, relatórios `EVENTPRO_*`,
`docs/business-rules/*`, `docs/tasks/*`, e **10 arquivos de teste** com asserções de marca.

---

## 11. Preservação do projeto

Verificado **antes** de qualquer trabalho futuro:

| Item | Valor |
|---|---|
| branch | `recovery/eventpro-congelado-aprovado` |
| HEAD | `6b2e14d63e54f4b2ab6e63318e3412647968f47c` |
| HEAD (curto) | `6b2e14d feat(whatsapp): add automatic inbox sync and harden bridge routing` |
| tags | `MASTER-EVENTPRO-DJPROAI-2026-08-23`, `PPX_ONE_PRE_REBRANDING_BASELINE` |
| versão | `0.3.7+1` |
| Flutter | `3.44.6` (stable) |
| package name | `eventpro` |
| banco | `user_version 33`, íntegro (`quick_check ok`) |
| Supabase | intocado |
| git status | 1363 entradas (pré-existentes) |
| staged | 0 linhas |
| remote | `github.com/djmarcelopp-crypto/eventpro.git` |

O rebranding futuro deverá ser **"IDENTITY ONLY"**, sem alteração funcional.

---

## 12. Riscos

| # | Risco | Sev. | Mitigação |
|---|---|---|---|
| 1 | **`opperai` já é produto de software de IA** (PyPI/npm, empresa sueca ativa) | 🔴 | Consulta INPI formal antes de decidir; considerar variação |
| 2 | **`opper-ai.com`** — IA industrial com integração **ERP** | 🟠 | Idem |
| 3 | **"Opper" ocupado nas duas lojas** | 🟠 | ASO/store listing exigirá distinção |
| 4 | **Troca de bundle ID move o banco** (Containers) | 🔴 | Backup + plano de migração; ou manter bundle |
| 5 | **Renomear package `eventpro`** = 4.576 imports | 🔴 | Não fazer; escopo "identidade only" |
| 6 | Nome genérico-descritivo → marca **fraca** | 🟠 | Registrar nas classes 9/35/42 |
| 7 | `opperai.com` na mão de investidor | 🟡 | `.com.br` livre; negociar `.com` se quiser |
| 8 | Rebranding anterior **incompleto** (só macOS) | 🟡 | Incluir Android/iOS/Web/Linux/Windows na Fase B |
| 9 | Textos de marca **gravados em dados** (agenda demo) | 🟡 | Revisar; não migrar dados |
| 10 | Prompts de IA com nome da marca | 🟡 | Atualizar com cuidado; há testes |

---

## 13. Próximo passo

**Nenhuma alteração foi feita.** A decisão do nome **antecede** qualquer código.

1. **Verificação marcária formal** no INPI (classes 9/35/42) — barata e **bloqueia todo o resto**
2. **Registrar `opperai.com.br`** se o nome avançar (livre hoje — é perecível)
3. Decidir entre **OPPERAI** (🔴 risco alto) e uma **variação**
4. Só então: **Fase A + B** ("identidade only"), com backup e sem tocar em Fase C
5. Fase C: **projeto separado**, com plano de migração de bundle ID e do container de banco

---

## Anexo — Reprodução da investigação

**Arquivos MASTER VISUAL (verificação de integridade):**

```bash
shasum -a 256 "EVENTPRO_MASTER_VISUAL_REFERENCE/Opperai.png"
shasum -a 256 "EVENTPRO_MASTER_VISUAL_REFERENCE/Icone Opperai.png"
sips -g pixelWidth -g pixelHeight -g hasAlpha <arquivo>
```

**Domínios (Registro.br / DNS):**

```bash
whois opperai.com.br          # → % No match  (livre)
dig +short opper.ai           # → ativo (AWS)
curl -sI https://opperai.com  # → parked / for sale
```

**INPI (API oficial — requer contrato de sessão do SPA):**

```bash
# a API existe (GET = 405, indica POST):
curl -s -o /dev/null -w "%{http_code}" \
  https://api-servicos.busca.inpi.gov.br/api/trademarks/search
```

> A consulta programática **não honra o corpo** (12 formatos testados).
> Verificação marcária definitiva requer o **portal oficial**.

**Auditoria de marca no projeto:**

```bash
rg -F "PPX ONE" -g '!build/**' -g '!.git/**'
rg -c -F "eventpro" -g '!build/**' -g '!.git/**'
```

---

*Documento gerado como parte da MISSÃO MASTER de investigação do rebranding OPPERAI.
Nenhum código, banco, migration, Supabase, rota, PDF, teste ou configuração foi alterado.*
