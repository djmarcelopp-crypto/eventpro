# OPPER PRO — Checklist documental da FASE A (Identidade Visual)

> **Status:** **CHECKLIST DOCUMENTAL — nada aplicado.**
> **Data:** 09/10/2026 · **Branch:** `recovery/eventpro-congelado-aprovado` · HEAD `32cf3a8`
> **Natureza:** preparação. **Nenhum** ativo do aplicativo, `assets/`, `pubspec.yaml`,
> `Info.plist` ou `AppIcon.appiconset` foi tocado.
> **Bloqueio vigente:** a Fase A **não deve ser executada** antes da verificação marcária
> formal no INPI (classes 9/35/42) — ver `OPPERAI-INVESTIGACAO.md` §10 e §"Recomendação".
> **Marca:** OPPER PRO **não** é marca juridicamente liberada.

---

## 1. Pré-condições de entrada (bloqueiam o início)

| # | Pré-condição | Estado |
|---|---|---|
| 1 | Verificação marcária formal no INPI (Nice 9/35/42) | ⛔ **não realizada** |
| 2 | Aprovação explícita do PO para aplicar identidade | ⛔ pendente |
| 3 | Candidatos visuais congelados (logo, ícone, paleta) | ✅ `~/OPPERAI-BRANDING/OPPER_PRO-CANDIDATOS/` |
| 4 | Backup do estado atual antes de qualquer substituição | ⛔ não feito (só após 1 e 2) |
| 5 | Beta isolado para validar a identidade sem tocar o Official | ✅ prática já usada (+5…+11) |

**Regra:** nenhum item abaixo avança com as pré-condições 1 ou 2 em aberto.

---

## 2. Inventário de ativos de origem (já existentes — não recriar)

| Ativo | Caminho | Dimensão |
|---|---|---|
| Logo master | `ORIGINAIS/01_OPPER_PRO_LOGO_MASTER.png` | 2172×724 RGB |
| Ícone master | `ORIGINAIS/02_OPPER_PRO_ICONE_MASTER.png` | 1254×1254 RGB |
| Logo derivada | `LOGO/opper_pro_logo_{400,800,1200,1600,2172}.png` | escalas |
| Ícone full-bleed | `ICONE/full_bleed/app_icon_{16…1024}.png` | 7 tamanhos |
| Ícone macOS (squircle) | `ICONE/macos_masked/app_icon_{16…1024}.png` + `Contents.json` | 7 tamanhos |
| Favicon/web | `ICONE/web/` (16, 32, 180, 192, 512) | 5 tamanhos |
| Paleta | `PALETA/paleta_candidata.{png,txt}` | hex medidos |
| Prancha | `PREVIEW/prancha_candidatos.png` | revisão |

Paleta medida: preto `#000000`/`#020101` · ouro `#E8D7B0`/`#EACB83` · bronze `#815624`/`#895933` · prata `#A1978D`.

---

## 3. Checklist de aplicação — FASE A

> Cada linha é uma alteração **futura**. Nenhuma foi executada.

### 3.1 Aplicativo macOS

| # | Item | Arquivo-alvo | Ação | Esforço | Feito |
|---|---|---|---|---|---|
| A1 | Ícone do app | `macos/Runner/Assets.xcassets/AppIcon.appiconset/` | substituir 7 PNGs (16→1024) | médio | ☐ |
| A2 | `Contents.json` | idem | validar tamanhos/escalas | baixo | ☐ |
| A3 | Nome exibido | `macos/Runner/Info.plist` (`CFBundleName`) | → OPPER PRO (**Fase B**, não A) | baixo | ☐ |

### 3.2 Wordmark / logo in-app

| # | Item | Arquivo-alvo | Ação | Esforço | Feito |
|---|---|---|---|---|---|
| A4 | Assets de marca | `assets/branding/` (novo) | incluir logo derivada | baixo | ☐ |
| A5 | Splash | tela de abertura | trocar wordmark | baixo | ☐ |
| A6 | Sidebar / shell | `app_shell_destination.dart`, `app_shell` | trocar wordmark | médio | ☐ |
| A7 | Headers de página | ~11 telas com header | trocar wordmark | médio | ☐ |
| A8 | Legado | `eventpro_logo.png`, `logo_eventpro_v2.png` | remover do `pubspec.yaml` (**só com aprovação**) | baixo | ☐ |

### 3.3 Web / PWA

| # | Item | Arquivo-alvo | Ação | Esforço | Feito |
|---|---|---|---|---|---|
| A9 | Favicon | `web/favicon.png` | substituir | baixo | ☐ |
| A10 | Manifesto | `web/manifest.json` | ícones 192/512 | baixo | ☐ |
| A11 | Título | `web/index.html` | título/`apple-touch-icon` | baixo | ☐ |

### 3.4 PDFs

| # | Item | Arquivo-alvo | Ação | Esforço | Feito |
|---|---|---|---|---|---|
| A12 | Orçamento | `quote_pdf_logo_loader_service.dart` | logo de marca | médio | ☐ |
| A13 | Contrato | `contract_pdf_document_builder.dart` | logo de marca | médio | ☐ |
| A14 | Checklist operacional | `operational_checklist_pdf_document_builder.dart` | logo de marca | médio | ☐ |

### 3.5 Tema

| # | Item | Arquivo-alvo | Ação | Esforço | Feito |
|---|---|---|---|---|---|
| A15 | Paleta | `lib/core/theme/app_colors.dart` | verificar compatibilidade ouro/preto | baixo | ☐ |

> **Nota:** a paleta do app já é ouro/preto — a investigação classificou o tema como
> esforço **🟢 mínimo**. A Fase A não deve reescrever o tema, apenas conferir contraste.

---

## 4. Itens explicitamente FORA da Fase A

| Item | Fase | Motivo |
|---|---|---|
| `CFBundleIdentifier` (`com.example.eventpro`) | **C** 🚫 | quebra App Store, notarização, keychain e o container do banco |
| Nomes de tabela/pacote Dart/Supabase | **C** 🚫 | decisão futura; risco de migração destrutiva |
| Store listing | **B** | "Opper" já ocupado nas duas lojas |
| Android/iOS/Linux/Windows labels | **B** | o rebranding anterior foi só macOS |

---

## 5. Validação exigida ao final da Fase A (quando for executada)

1. `flutter analyze` → **0 erro**.
2. `flutter test` → suíte completa verde.
3. Beta isolado aberto e inspecionado (ícone no Dock/Finder + telas + PDF).
4. Confirmar que **`assets/`, `pubspec.yaml`, `Info.plist`, bundle ID e Supabase**
   permaneceram corretos.
5. Banco real **intocado** (mesmo sha256 de antes).

---

## 6. Estado atual

**Nada aplicado.** Este documento é apenas o mapa de execução futura. O aplicativo
Official (`0.3.8+10`), os Betas anteriores, o banco real e os ativos candidatos
permanecem exatamente como estavam.
