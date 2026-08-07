# EventPro — Design System

## 1. Introdução

Este documento define o padrão visual oficial do EventPro. Ele serve como referência para manter consistência, legibilidade e identidade profissional em todas as telas do sistema.

O EventPro utiliza o conceito **Premium Dark**, com uma paleta baseada em **preto, dourado e branco**. A interface é construída sobre **Material 3**, com tokens centralizados em `lib/core/theme/` e componentes reutilizáveis em `lib/core/widgets/`.

### Princípios visuais

- **Sofisticado e profissional** — visual limpo, escuro e elegante.
- **Consistente** — mesmas cores, tipografia e componentes em todo o app.
- **Legível** — contraste adequado entre texto e fundo.
- **Centralizado** — features nunca definem estilos próprios; sempre consomem tokens oficiais.

### Regra principal

> Sempre usar tokens de `core/theme/` e componentes de `core/widgets/`. Nunca aplicar cores, tamanhos ou estilos hardcoded dentro das features.

---

## 2. Paleta de cores

Todas as cores oficiais estão definidas em `lib/core/theme/app_colors.dart`.

| Token | Hex | Uso |
|---|---|---|
| `background` | `#121212` | Fundo principal da aplicação (scaffold) |
| `surface` | `#1E1E1E` | Cards, painéis e containers elevados |
| `surfaceVariant` | `#242424` | Inputs, áreas secundárias e preenchimentos |
| `primary` | `#D4AF37` | Ações principais, destaques e foco (dourado) |
| `white` | `#FFFFFF` | Texto principal e ícones ativos |
| `mutedWhite` | `#EAEAEA` | Corpo de texto em destaque |
| `secondaryText` | `#BEBEBE` | Texto secundário, labels e hints |
| `border` | `#2A2A2A` | Bordas, divisores e contornos |
| `success` | `#2E8B57` | Feedback positivo e confirmações |
| `warning` | `#FFC107` | Alertas e avisos |
| `error` | `#CF6679` | Erros e validações |

### Regras de uso

- **Fundo da tela:** sempre `background`.
- **Cards e painéis:** sempre `surface` com borda `border`.
- **Ações primárias:** botões e elementos interativos principais usam `primary` (dourado).
- **Texto:** `white` para títulos e labels; `mutedWhite` para corpo; `secondaryText` para informações auxiliares.
- **Feedback:** usar `success`, `warning` ou `error` conforme o contexto — nunca inventar novas cores de status.
- **Contraste:** texto claro sobre fundos escuros; texto escuro (`background`) sobre botões dourados (`primary`).

---

## 3. Tipografia

Todos os estilos oficiais estão definidos em `lib/core/theme/app_text_styles.dart` e mapeados no `TextTheme` de `app_theme.dart`.

| Estilo | Tamanho | Peso | Cor | Uso |
|---|---|---|---|---|
| `displayLarge` | 34px | Bold (700) | `white` | Títulos de destaque, branding |
| `headlineMedium` | 24px | SemiBold (600) | `white` | Títulos de seção e páginas |
| `titleMedium` | 18px | SemiBold (600) | `white` | Subtítulos e cabeçalhos de card |
| `titleSmall` | 14px | Medium (500) | `white` | Labels de card e itens de lista |
| `bodyLarge` | 16px | Regular (400) | `mutedWhite` | Texto principal, parágrafos |
| `bodyMedium` | 14px | Regular (400) | `secondaryText` | Texto secundário, descrições |
| `labelLarge` | 15px | SemiBold (600) | `white` | Labels de botões e ações |
| `caption` | 12px | Regular (400) | `secondaryText` | Metadados, timestamps, hints |

### Regras de uso

- Preferir `Theme.of(context).textTheme` nas telas.
- Usar `AppTextStyles` diretamente apenas quando o contexto do tema não estiver disponível.
- Nunca criar `TextStyle` inline com tamanhos ou cores customizados.
- `displayLarge` possui `letterSpacing: 1.2` — reservado para títulos de impacto visual.
- `bodyLarge` e `bodyMedium` possuem `height` (line-height) definido — manter para legibilidade.

---

## 4. Espaçamento e layout

A escala de espaçamento segue múltiplos de **4px**, com valores padrão já adotados no tema.

| Token | Valor | Uso |
|---|---|---|
| `xs` | 4px | Espaçamento mínimo entre elementos inline |
| `sm` | 8px | Gap entre ícones e texto |
| `md` | 16px | Padding interno de inputs, margens internas |
| `lg` | 24px | Padding de cards, padding horizontal de botões |
| `xl` | 32px | Margens entre seções |
| `xxl` | 48px | Altura mínima de botões |

### Valores já aplicados no tema

- **Card padding:** `24px` (todos os lados)
- **Input padding:** `16px` horizontal, `14px` vertical
- **Botão padding:** `24px` horizontal, `14px` vertical
- **Altura mínima de botão:** `48px`

### Regras de uso

- Manter respiro visual — evitar elementos colados nas bordas.
- Usar a escala definida; não inventar valores arbitrários (ex.: 13px, 27px).
- Conteúdo de formulários e listas deve respeitar padding lateral consistente.

---

## 5. Bordas e cantos arredondados

| Elemento | Border radius | Borda |
|---|---|---|
| Cards (`AppCard`) | `20px` | `1px solid border` |
| Botões (`PrimaryButton`) | `12px` | nenhuma |
| Inputs (`InputDecorationTheme`) | `12px` | `1px solid border` |
| Divisores | — | cor `border` |

### Regras de uso

- Cantos arredondados suaves — nunca usar `BorderRadius.zero` em componentes interativos.
- Borda de foco em inputs: cor `primary` (dourado).
- Borda padrão em inputs e cards: cor `border`.

---

## 6. Componentes base

Componentes oficiais ficam em `lib/core/widgets/`. Features devem reutilizá-los — nunca recriar variações locais.

### PrimaryButton

**Arquivo:** `lib/core/widgets/primary_button.dart`

| Propriedade | Valor |
|---|---|
| Largura | Total (`double.infinity`) |
| Altura mínima | `48px` |
| Fundo | `primary` (dourado) |
| Texto | `background` (preto), estilo `labelLarge` |
| Border radius | `12px` |

**Quando usar:** ação principal de uma tela ou formulário (salvar, confirmar, criar).

**Quando não usar:** ações secundárias, links ou ações destrutivas — esses terão componentes próprios quando necessário.

---

### AppCard

**Arquivo:** `lib/core/widgets/app_card.dart`

| Propriedade | Valor |
|---|---|
| Fundo | `surface` |
| Padding | `24px` |
| Border radius | `20px` |
| Borda | `1px solid border` |

**Quando usar:** agrupar conteúdo relacionado — formulários, resumos, listas, painéis informativos.

**Quando não usar:** como wrapper genérico de tela inteira — o scaffold já provê o fundo `background`.

---

### AppTextField (previsto)

**Arquivo:** `lib/core/widgets/app_text_field.dart` *(ainda não implementado)*

O padrão visual já está definido em `app_theme.dart` via `InputDecorationTheme`:

| Propriedade | Valor |
|---|---|
| Preenchimento | `filled: true`, cor `surfaceVariant` |
| Padding | `16px` horizontal, `14px` vertical |
| Border radius | `12px` |
| Borda padrão | `1px solid border` |
| Borda focada | `1px solid primary` |
| Label e hint | estilo `bodyMedium`, cor `secondaryText` |

**Quando implementado:** todo campo de texto do MVP deve usar `AppTextField`, nunca `TextField` com decoração customizada.

---

## 7. Tema global

O tema da aplicação é montado em `lib/core/theme/app_theme.dart` via `AppTheme.darkTheme`.

Configurações principais:

- **Material 3** ativado (`useMaterial3: true`)
- **Brightness:** dark
- **ColorScheme:** mapeado a partir de `AppColors`
- **TextTheme:** mapeado a partir de `AppTextStyles`
- **ElevatedButtonTheme:** estilo do `PrimaryButton`
- **InputDecorationTheme:** estilo base dos campos de texto

Todas as telas devem usar `AppTheme.darkTheme` como tema da aplicação. Não criar temas alternativos sem aprovação.

---

## 8. Estados de interface

Estados de carregamento, erro, vazio e sucesso devem ser tratados de forma consistente em todas as features.

### Loading (carregamento)

- Exibir indicador visual durante operações assíncronas.
- Preferir `CircularProgressIndicator` com cor `primary`.
- Desabilitar ações enquanto carrega.

### Erro

- Cor de destaque: `error`.
- Mensagem amigável ao usuário — nunca expor detalhes técnicos.
- Oferecer ação de retry quando aplicável.

### Vazio

- Texto informativo com estilo `bodyMedium`.
- Ícone ou ilustração discreta, se necessário.
- Call-to-action quando fizer sentido (ex.: "Nenhum cliente cadastrado — Adicionar cliente").

### Sucesso

- Cor de destaque: `success`.
- Feedback breve (snackbar ou mensagem inline).
- Retornar ao fluxo normal após confirmação.

---

## 9. Regras de uso

### O que fazer

- Usar `AppColors`, `AppTextStyles` e `AppTheme` como fonte única de estilos.
- Reutilizar componentes de `core/widgets/` em todas as features.
- Criar novos componentes visuais em `core/widgets/` quando houver repetição.
- Atualizar este documento ao adicionar novos tokens ou componentes.
- Manter textos da interface em **português**; nomes de código em **inglês**.

### O que não fazer

- Definir cores, tamanhos ou `TextStyle` inline dentro de features.
- Criar botões, cards ou inputs customizados localmente.
- Usar cores fora da paleta oficial.
- Introduzir temas claros ou variações visuais sem aprovação.
- Duplicar componentes que já existem em `core/`.

---

## 10. Referência de implementação

```
lib/core/theme/
  app_colors.dart       → paleta de cores
  app_text_styles.dart  → estilos tipográficos
  app_theme.dart        → tema Material 3 global

lib/core/widgets/
  primary_button.dart   → botão de ação principal
  app_card.dart         → container padrão
  app_text_field.dart   → campo de texto (previsto)
```

Este documento e os arquivos acima são a fonte oficial do padrão visual do EventPro. Qualquer alteração visual deve ser refletida em ambos.

---

## 11. Tokens do PDF de orçamento — `QuotePdfFinish`

O editor de PDF de orçamento possui identidade própria, independente da paleta da aplicação (que define `AppColors`). Os tokens ficam centralizados em:

```
lib/features/quotes/pdf/theme/quote_pdf_theme.dart
  QuotePdfFinish  → paleta/tokens por acabamento (finish)
  QuotePdfTheme   → estilos tipográficos e layout do documento
```

O acabamento é selecionado a partir de `QuotePdfBackgroundType` (enum em `lib/features/quotes/pdf/models/quote_pdf_background_type.dart`) via `QuotePdfFinish.forBackground(type)`:

| `QuotePdfBackgroundType` | `QuotePdfFinish` | Uso |
|---|---|---|
| `white` | `light` | Branco, sóbrio e clássico |
| `darkPremium` | `vip` | **Premium VIP** (fundo escuro, acento ciano) |
| `letterhead` | `goldFinish` | Papel timbrado (champagne/dourado) |
| `executive` | `executive` | Executivo (claro, editorial) |

### Tokens do Premium VIP (`QuotePdfFinish.vip`)

O **Premium** é o template de referência do produto. Visual escuro com acento **ciano** reservado exclusivamente a destaques (títulos, ícones, linhas, realces), botão de ação **verde** e QR Code sobre **fundo branco**.

| Papel | Cor | Hex | Uso |
|---|---|---|---|
| `pageBackground` | Grafite | `#10131B` | Fundo escuro do documento |
| `darkPanel` / `panel` | Grafite suave | `#161B24` | Cards, gavetas e painéis |
| `textPrimary` | Branco-gelo | `#F4F6FA` | Títulos e texto de força |
| `textSecondary` | Cinza-azulado | `#9AA6B6` | Corpo de texto, labels e rodapé |
| `gold` (acento) | Ciano | `#4FB3E8` | Somente destaques (títulos, ícones, linhas) |
| `border` | Cinza-azulada | `#232B38` | Bordas e divisores |
| `zebraBase` | Cinza escuro | `#1D2530` | Linhas alternadas da tabela (zebra) |
| `actionColor` | Verde | `#1B7A44` | Botão primário "Aprovar & Confirmar Reserva" (contraste AA ≥ 4.5:1 com texto branco) |
| `onDark` | Branco | `#FFFFFF` | Texto sobre fundos escuros de marca |
| `onAccent` | Azul-escuro | `#04222E` | Texto sobre o acento ciano (ícones) |

### Regras de uso do Premium

- **Hierarquia de identidade (regra oficial de todos os PDFs do EventPRO)**: o documento é **autoral da plataforma EventPRO**. A marca EventPRO é fixa, imutável e **sempre a identidade principal** de todo e qualquer documento. A **empresa usuária** (ex.: Marcelo PP) apenas **personaliza a plataforma** — ela **nunca substitui** nem ocupa o espaço institucional da EventPRO.
  - **Premium**: a EventPRO é exibida no topo do hero via `eventProLogoBytes` (asset `assets/branding/eventpro_logo.png`); a emissora aparece só na identificação do rodapé.
  - **Branco / Timbrado / Executive**: todo cabeçalho (`_buildFullCompanyHeader`) começa com o **bloco institucional EventPRO** (`_buildBrandIdentityBlock`: logo + "PRODUZIDO POR EVENTPRO"), e a empresa aparece **abaixo** como personalização secundária.
  - **Rodapé** de todos os estilos encerra com a linha fina "Produzido por EventPRO", reforçando a autoria da plataforma.
  - Conceito análogo: "o documento continua sendo do EventPRO, mesmo que a empresa seja a Coca-Cola".
- **Carregamento distinto**: `logoBytes` no coordenador carrega **somente a logo da emissora** (`loadIssuerOnly`, sem fallback); `eventProLogoBytes` carrega **sempre a EventPRO** (`loadEventProOfficial`).
- **Tratamento automático de logo**: `BoxFit.contain`, dimensões controladas, leve opacidade e ausência de container/card de fundo — integra a logo ao layout sem distorção, sem perda de proporção e sem fundo branco/preto aparente.

- **Ciano** (`gold` / `#4FB3E8`) apenas em destaques pontuais; nunca em corpo de texto descritivo, nem em fundo de cabeçalho de tabela.
- **Botão de aprovação** sempre verde (`actionColor`, `#1B7A44` via `finish.action` no Premium), nunca ciano. O branco do texto sobre ele atende **contraste AA (5.37:1)**.
- **QR Code** sempre sobre superfície branca para preservar a leitura (o padrão em tons escuros degradaria o escaneamento). No Premium o card do QR usa radius e padding maiores para um CTA mais convidativo.
- **Fundo**: gradiente grafite sutil (`#10131B → #191F2B`, `topLeft → bottomRight`) em `_buildPaper` para o `darkPremium`, com filigrana de borda ciano leve (`alpha 0.16`). O degradê **não deve disputar atenção** com o conteúdo.
- **Hero Premium** (`_buildPremiumHero`): não exibe "PROPOSTA COMERCIAL". Ordem visual: logo EventPRO (identidade, discreta/translúcida) → "Welcome to" (rótulo discreto) → **nome do cliente** (headline grande) → **evento** (subtítulo) → linha ciano fina → metadados únicos (Nº Proposta · Data · Validade). **Sem valor** em destaque na primeira página (reservado à área de fechamento financeiro).
- **Header da tabela de itens**: no Premium, fundo **grafite-azulado** (`#1A2230`) com títulos brancos (contraste AA), substituindo o texto branco sobre ciano (que falhava em 2.35:1). O subtotal das linhas usa texto primário (mais claro) para leitura.
- **Logo**: fundo transparente (nunca container/card branco atrás), `BoxFit.contain`, proporção preservada, com leve opacidade opcional para integrar ao grafite. Fallback oficial: `assets/branding/eventpro_logo.png`.
- **Área de aprovação**: única, na última página (`_buildCtaSection`), com botão verde + QR Code lado a lado. O botão usa `finish.action` (token) no template Premium; os templates claros mantêm o verde WhatsApp `#25D366`.
- **Logos opacas ou de baixa resolução não distorcem; ao não haver logo customizada, usa-se apenas a identidade EventPRO.**
- **Rodapé sóbrio** com a marca emissora (ex.: Marcelo PP) e contatos em texto discreto, sem cápsulas.
- **Grid**: respeitar a escala de 4px nos paddings e espaçamentos do template.

### Fonte de verdade

O **código-fonte** (`quote_pdf_theme.dart` + `quote_pdf_generator_service.dart`) prevalece sobre este documento. Divergências reportadas devem ser corrigidas na fonte, não aqui.

