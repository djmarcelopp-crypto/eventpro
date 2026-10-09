# OPPER PRO — Candidatos de identidade visual (preparação isolada)

> **Status:** candidatos preparados — **nenhuma alteração de app**
> **Data:** 09/10/2026
> **Identidade vigente:** PPX ONE (preservada)
> **Identidade candidata:** **OPPER PRO** — *"INTELIGÊNCIA PARA EVENTOS"*
> **Decisão de marca:** pendente — disponibilidade jurídica **não confirmada** (PO)

Ver também: [`OPPERAI-INVESTIGACAO.md`](OPPERAI-INVESTIGACAO.md) (risco marcário do radical "OPPER"),
`EVENTPRO_MASTER_VISUAL_REFERENCE/` (referências) e
`docs/visual-ai-premium/` (direção visual do PLAY).

---

## 1. Objetivo desta etapa

Examinar as novas referências visuais, identificar logo e ícone candidatos e **preparar
ativos e documentação em área isolada** — sem rebranding, sem tocar no aplicativo
funcional, no ícone instalado, no instalador ou na versão Official. Conforme diretriz
do PO: **a marca é candidata; a aplicação depende de aprovação explícita.**

---

## 2. Referências examinadas (masters — não modificados)

| Referência | Dimensões | Alpha | sha256 (16) |
|---|---|---|---|
| `EVENTPRO_MASTER_VISUAL_REFERENCE/01_OPPER_PRO_LOGO_MASTER.png.png` | 2172×724 | não (RGB) | `8ed45afcfe5e5894` |
| `EVENTPRO_MASTER_VISUAL_REFERENCE/02_OPPER_PRO_ICONE_MASTER.png.png` | 1254×1254 | não (RGB) | `ba190714edd8c56f` |

- **Logo/lockup** — wordmark horizontal sobre preto, ouro + prata, com a assinatura
  *"INTELIGÊNCIA PARA EVENTOS"*.
- **Ícone** — tile quadrado preto com emblema dourado/prateado central (sem cantos
  arredondados e sem transparência no master; a máscara precisa ser derivada).

**Direção visual medida** (confirmada, não estimada): preto `#000000`/`#020101`,
ouro `#E8D7B0`/`#EACB83`, bronze `#815624`/`#895933`, prata `#A1978D`.
Luminância média 30–46/255 → identidade **dark-first**, acentos em H 25–42°.
**Praticamente idêntica em cor ao PPX ONE** — o rebranding é troca de nome/forma, não de paleta.

---

## 3. Área isolada com os candidatos

**Local exato:** `~/OPPERAI-BRANDING/OPPER_PRO-CANDIDATOS/`

Fora do aplicativo e fora de `assets/`. Contém:

| Pasta | Conteúdo |
|---|---|
| `ORIGINAIS/` | cópias fiéis dos 2 masters + `SHA256.txt` |
| `LOGO/` | lockup em 400/800/1200/1600/2172 px |
| `ICONE/full_bleed/` | ícone 16→1024 px, fiel ao master (quadrado preto) |
| `ICONE/macos_masked/` | ícone 16→1024 px + `Contents.json`, canvas transparente com **squircle macOS** |
| `ICONE/web/` | favicon 16/32, apple-touch 180, 192, 512 |
| `PALETA/` | amostras e hex medidos |
| `MANIFEST.md` | proveniência, decisões, limites e roteiro de aplicação |
| `CHECKSUMS.txt` | sha256 de toda a área |

---

## 4. Garantias desta etapa

| Verificação | Resultado |
|---|---|
| `assets/` do app | **intocado** |
| `pubspec.yaml` | **intocado** |
| `macos/Runner/Info.plist` / `AppIcon.appiconset` | **intocado** |
| Ícone instalado / app Official | **intocado** |
| Bundle ID / package Dart / Supabase | **intocado** |
| `EVENTPRO_MASTER_VISUAL_REFERENCE/` (masters) | **intocado** |
| Git (commit / push / tag) | **nenhum** |
| Banco de dados real | **não acessado** |

---

## 5. Pendências e próximos passos (dependem do PO)

1. **Verificação marcária formal** no INPI (classes 9/35/42) — bloqueia a decisão.
2. Decisão entre **OPPER PRO** e variação (o radical "OPPER" tem risco alto documentado).
3. Aprovação visual dos candidatos (logo, ícone, máscara macOS, prata vs. ouro).
4. Só então: **Fase A** (identidade visual) + **Fase B** (identidade do app em todas as
   plataformas — hoje o PPX ONE só foi aplicado no macOS).
5. **Fase C** (bundle ID / package / containers / banco): projeto separado — trocar o
   bundle ID **move o banco** (`~/Library/Containers/com.example.eventpro`).

> Nenhuma dessas etapas foi iniciada. Este documento apenas registra que a preparação
> técnica dos ativos **está pronta e isolada**, aguardando decisão de marca.
