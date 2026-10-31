# Conflitos e referências sem aprovação formal

> Nada aqui foi promovido. Cada item abaixo **requer decisão do Product Owner**.

## C-01 — Prancha mobile  ✅ ENCERRADO (25/10/2026 22:36)

**Ratificado pelo Product Owner:** `~/Desktop/Painel Premium do Opper Pro.png`
(md5 `65665bd1…`) é o **MASTER MOBILE/TABLET** de iPhone, Android, iPad e
tablets Android — estrutura, identidade, navegação, proporções, hierarquia,
cores e estilo.

A classificação anterior (“é um painel desktop, não uma prancha mobile”) estava
**errada**. A prancha contém **5 telas de celular em retrato**, ≈285×584 px cada
(proporção 0,488, medido por detecção de bordas).

O que está dentro da prancha e o que não é legível está em `DIRETRIZ.md` §2.

**Substituído por:** P-01 (definir os 5 destinos da barra inferior).

## C-02 — Visão Geral: mockup vs. composição implementada

`Dashboard premium de eventos em ouro e carvão.png` mostra menu lateral, gráfico de
ocupação, donut “Receita por tipo de evento”, tabela de próximos eventos e card do
DJ PRO AI. O app usa composição **full-bleed sem menu lateral**, com grade de módulos
e resumo do dia.

O código registra que a ausência do menu na referência “serviu apenas para isolar o
conteúdo central” — mas a arte **não** foi declarada master formal.

**Decisão necessária:** (a) promover a arte a master e convergir a tela, ou (b) declarar
a composição atual como master e arquivar a arte como estudo.

## C-03 — Duas famílias de marca com md5 diferentes

| Arquivo | Dimensão | md5 | Situação |
|---|---|---|---|
| `Logo corporativo OPPER PRO em metal e ouro.png` (Mesa) | 2172×724 | `26562182…` | **embarcado no app** |
| `01_OPPER_PRO_LOGO_MASTER.png.png` (biblioteca) | 2172×724 | `ca66ea07…` | variante não embarcada |
| `OPPER_PRO_icone_oficial.png` (Mesa) | 1024×1024 | `2f3061a6…` | **embarcado no app** |
| `02_OPPER_PRO_ICONE_MASTER.png.png` (biblioteca) | 1254×1254 | `606ee8d9…` | variante não embarcada |

**Decisão necessária:** qual arquivo é o master oficial da marca. Hoje o app usa os da
Mesa (mais recentes). Os “_MASTER” da biblioteca não estão em uso.

## C-04 — Quatro variações de Agenda, uma só master

| Arquivo | Dimensão | Status atribuído |
|---|---|---|
| `Mockup da Agenda OPPER PRO.png` | 1586×992 | **MASTER VIGENTE** (medido em 26/10: clima 294px + 3 cards) |
| `Agenda Inteligente em Preto e Dourado.png` | 1584×993 | VARIANTE (versão anterior) |
| `Agenda Premium OPPER PRO em Destaque.png` | 1585×992 | VARIANTE |
| `agenda opperai.png` | 1586×992 | VARIANTE |

As variantes não têm registro de aprovação. Só o `Mockup` está referenciado como master
no código (`agenda_screen.dart` / testes de composição).

**Resolução em 26/10/2026 — a composição implementada foi CONFRONTADA com o `Mockup`:**

| Elemento | Mockup (medido) | Implementação (medido) |
|---|---|---|
| Coluna de contexto | x32→466 · y137→970 | x32→466 · y137→970 |
| Clima | y466→760 (34,6% da coluna) | 464,9→753,0 (34,6%) |
| Próximos eventos | y763→970 (207px) com **3 cards** de 48px (passo 54) | y761→970 (209px) com **3 cards** de 48px (passo 54) |
| Folha do dia | y119→970 | y119→970 |

A implementação estava com cards de 58px (herdados da RE-BASELINE 5) e mostrava apenas **dois**
cards. Corrigido para a medida do `Mockup`. O golden de gate foi re-ancorado
(`ref_master_vigente_2510_3cards.png`) e o anterior foi **preservado** em
`docs/evidence/f4/agenda-conformidade/golden_gate_0808_rebaseline5.png`. Prova estrutural
independente: `test/features/agenda/agenda_master_geometry_conformance_test.dart`.
Relatório completo: `docs/evidence/f4/agenda-conformidade/RELATORIO.md`.

## C-05 — Marca PPX ONE dentro do acervo OPPER PRO

`ícone PPX ONE.png` e `ppx_one_logo_master..png` são de **outra marca**. Nenhum registro
de que pertençam ao escopo. Pendente de descarte ou de confirmação de escopo.

## C-06 — Módulos sem nenhuma referência visual

| Módulo | Situação |
|---|---|
| Splash e Login | Só a arte da splash; **Login sem referência** |
| Equipe | nenhuma imagem |
| Operações e Logística | nenhuma imagem |
| Relatórios | nenhuma imagem dedicada |
| Configurações | nenhuma imagem |
| iPhone / Android | ✅ ratificado — ver C-01 / `DIRETRIZ.md` |
| Windows | nenhuma imagem |
| Tablets | ✅ mesma prancha, adaptação responsiva |

## C-07 — Play do DJ PRO AI sem captura comparável

`C5.6 — UX FINAL DO PLAY : CHAT FULLSCREEN.png` é master do Play, mas não existe
captura do modo fullscreen para comparação 1:1. Pendente de evidência.

---

# Pendências abertas pela diretriz de 25/10/2026

## P-01 — Destinos da barra inferior (5 itens)  ✅ RESOLVIDO em 26/10/2026

A prancha master mostra barra inferior com **5 itens** e 1 ativo realçado, mas os
rótulos são microtexto sintético do render e não são transcrevíveis (testado até
9× com autocontraste e unsharp mask).

O app tem **15 destinos** em gaveta/rail
(`lib/core/navigation/app_shell_destination.dart`). A barra inferior foi
implementada com **rotas que já existem**, sem módulo novo:

| # | Destino | Rota |
|---|---|---|
| 1 | Visão Geral | `/dashboard` |
| 2 | Agenda | `/agenda` |
| 3 | Orçamentos | `/quotes` |
| 4 | Financeiro | `/financial` |
| 5 | DJ PRO AI | `/assistant` |

A gaveta permanece como índice completo. A barra aparece apenas em **retrato** e
em rotas-raiz; em paisagem e em telas empilhadas o shell mantém o padrão
anterior. Detalhes e justificativas em
`docs/evidence/f4/mobile-shell/RELATORIO.md`.

## P-02 — MASTER MAC e MASTER WINDOWS não atribuíveis  ⛔ bloqueia desktop

A Mesa tem **uma única** arte com janela desktop em paisagem
(`OPPERPRO_ Gestão de Eventos em Todos os Dispositivos.png`). A outra
(`OPPER PRO_ Inteligência para Eventos.png`) é composta de telas em **retrato**,
portanto orientação mobile.

Com 1 arquivo de desktop não é possível preencher “principal + adicional Mac +
adicional PC”.

**Decisão necessária:** qual arquivo é MASTER MAC, qual é MASTER WINDOWS e quais
são as duas adicionais.

## P-03 — Arquivo sumiu da Mesa

`Painel OPPER PRO em Múltiplas Plataformas.png` (md5 `daca06ed9aa4…`) constava do
inventário gerado às 22:28. Às 22:32 a Mesa mudou e o arquivo não está mais lá
(`~/.Trash` vazio). Inventário: 41 → 40.

**Decisão necessária:** confirmar se a remoção foi intencional.

## P-04 — Identidade das telas 3, 4 e 5 da prancha

Estrutura legível, módulo exato não. Leitura provável: 3 = agenda/dia ou
clientes; 4 = grade de módulos/catálogo; 5 = orçamentos/financeiro.

**Decisão necessária:** confirmar o mapeamento antes de usar como gate visual.

## P-05 — DJ PRO AI: copy e semântica dos atalhos  ⚠️ aguarda PO

A referência `REF-19 · DJ PRO IA.png` mostra o estado inicial como
**“Olá, <nome>” + “Como posso ajudar hoje?”** com quatro **chips de prompt**
(“Abrir Agenda”, “Novo Orçamento”, “Consultar Financeiro”, “Ver Estoque”).

O código em HEAD (`e417745`) entrega outra composição, resultado das decisões
C5.5/C5.6 já registradas: saudação contextual (`Bom dia! 👋 Sou o DJ PRO AI…`)
e quatro **cartões de módulo** que navegam (AGENDA, ORÇAMENTOS, OPERAÇÃO,
ANÁLISE).

Nada foi alterado: a referência e o código divergem em **copy** e em
**semântica do atalho** (prompt × navegação), e escolher uma das duas é decisão
de produto, não de engenharia.

**Decisão necessária:** manter a versão C5.5/C5.6 (comportamento atual) ou
realinhar o estado inicial à REF-19 (copy + chips de prompt).

Evidência das quatro apresentações: `docs/evidence/f4/dj-pro-ai/`.
