# Refinamento final da Agenda OPPER PRO

**Data:** 21/10/2026
**Branch:** `recovery/eventpro-congelado-aprovado`
**Referência:** `EVENTPRO_MASTER_VISUAL_REFERENCE/Mockup da Agenda OPPER PRO.png`
**Escopo:** refinamento visual pontual (clima, próximos eventos, encadernação).
Sem reformulação, sem regra de negócio nova, sem migração, sem commit/push.

---

## 1. Clima — cartão condensado

O cartão reservava uma faixa altíssima da coluna de contexto para entregar pouca
informação (em especial quando não há fonte de previsão). A altura passou a ser
**determinística e compacta**, e o corpo fica centrado na área disponível.

| Janela | Altura antes | Altura agora | Redução |
|---|---|---|---|
| 1584 × 993 | 206,6 px | **136 px** | −34% |
| 1512 × 982 | 195,6 px | **136 px** | −31% |
| 1728 × 1117 | 306 px (teto antigo) | **136 px** | −56% |
| 1280 × 800 (coluna rolável) | 190 px (piso antigo) | **126 px** (altura natural) | −34% |

O que mudou na anatomia (sem remover informação essencial):

- recuos 18/14/16 → 16/12/12 e data/local em 11,5px;
- temperatura atual 38px → **30px**; condição 13px → 12,5px; máx/mín 10,5px → 10px;
- faixa horária (8 horas) em uma única linha densa: glifo 11px, hora 8,5px,
  temperatura 10,5px, respiro vertical 10 → 5px;
- indicadores (chuva/vento/UV) com glifo 10px, valor 11,5px e rótulo 9px;
- a faixa horária só é montada quando há altura para ela INTEIRA
  (`>= 104px` de corpo) — nunca é cortada.

**Honestidade de dados preservada:** sem porta de clima configurada
(`agendaWeatherPortProvider == null`), o cartão continua exibindo `--°` +
“Clima indisponível” + “Nenhuma fonte de previsão configurada. A Agenda não
exibe clima estimado.”. Nenhum número é fabricado. Com leitura real, a coluna
reserva `readingHeight` (176px) em vez de `compactHeight` (136px) — a faixa
horária e os indicadores voltam, sem apertar o conteúdo.

Arquivo: `lib/features/agenda/widgets/agenda_weather_card.dart`.

---

## 2. Próximos eventos — usa a sobra e não corta card

O painel deixou de ter teto fixo de três cards. A altura que o clima liberou é
devolvida ao bloco, e o número de cards é **derivado da área real**:

- `rowsThatFit(alturaDoCorpo)` → `floor((corpo + 8 + 0,5) / 66)`;
- cards sempre INTEIROS: a viewport da lista tem exatamente
  `rows × 58 + (rows − 1) × 8`, então o recorte acontece na fronteira do card;
- quando há mais compromissos do que cabem, a lista rola por dentro (barra
  discreta de 3px) — nada é escondido nem cortado;
- legenda, status (horário na cor semântica, título, local), “Ver todos →” e o
  toque que abre o detalhe existente continuam iguais.

| Janela | Altura do painel antes | Agora | Cards visíveis antes | Agora |
|---|---|---|---|---|
| 1584 × 993 | 246 px | **320,6 px** | 3 | **4** |
| 1512 × 982 | 246 px | **309,6 px** | 3 | **4** |
| 1728 × 1117 | 270,6 px | **444,6 px** | 3 | **5 (todos)** |
| 1280 × 800 (coluna rolável) | 246 px | **243 px** | 3 | 3 |

O espaçamento entre clima e painel passou de 12 → 8px e o recuo inferior do
painel de 12 → 10px; `chromeHeight` foi corrigido para a medida REAL (52px:
10 + 28 + 4 + 10). Antes a constante (56px) superestimava o chassi e o cálculo
“perdia” o quarto card por 1px.

Arquivo: `lib/features/agenda/widgets/agenda_upcoming_events_card.dart`.

---

## 3. Encadernação — argolas menores, finas e uniformes

`_SpinePainter` (`lib/features/agenda/widgets/agenda_notebook_day_panel.dart`):

| Propriedade | Antes | Agora |
|---|---|---|
| Diâmetro da argola | 20 × 11 px | **15 × 7,4 px** |
| Espessura do arame | 2,1 px | **1,55 px** |
| Véu de luz | 4,4 px · 16% · blur 2,4 | **2,2 px · 10% · blur 1,4** |
| Gradiente | topo quase branco (`#F6E27A`) | **`#EBD9A0 → #D2B155 → #9A7C2A → #C4A34E`** |
| Furo prensado | 7 × 9 px, blur 1,2 | **5,2 × 6,6 px, blur 0,9** |
| Passo | 58 px | **46 px** (mais argolas, todas iguais) |

Resultado: arame de caderno executivo — brilho contido, sem “botão dourado”,
sem ponto de luz estourado. As argolas continuam dentro da lombada
(`spineWidth = 30px`, centro em 52% da lombada) e o conteúdo da folha segue
recuado em `spineWidth + 10` — a timeline não é invadida.

Evidência comparativa:
`docs/evidence/agenda-refino-20261021/encadernacao_antes_depois.png`.

---

## 4. Restrições preservadas

- Layout, paleta, tipografia e componentes da referência aprovada: inalterados
  fora dos três pontos acima.
- Nenhum elemento, logo, texto ou funcionalidade inventados.
- Regras de negócio da Agenda intocadas (`agenda_calendar_builder`,
  `agenda_upcoming_events`, sobreposição, fonte OPERAÇÃO/LIFE).
- **Banco oficial não foi aberto, migrado nem escrito.**
- Builds e backups anteriores não foram sobrescritos; o master anterior do
  golden está em `.backups_eventpro/agenda_refino_20261021/`.
- Sem commit, sem push, sem promoção para produção.

---

## 5. Testes

- `flutter analyze` (projeto): **0 erros** (186 infos/warnings pré-existentes,
  nenhum nos arquivos tocados); `flutter analyze lib/features/agenda
  test/features/agenda`: **No issues found**.
- `flutter test test/features/agenda`: **312 testes, todos verdes**.
- `flutter test` (suíte completa): **6737 passaram, 26 skipped, 2 falhas
  PRÉ-EXISTENTES e sem relação com a Agenda** —
  `test/homologation/quote_identity_real_database_test.dart` (identidade de
  orçamento sobre o banco real: “já existe orçamento para esta proposta
  (ORC-2026-0014)” e “Too many elements”). Reproduzidas isoladamente; dependem
  do estado do banco, não do código tocado.
- Golden de conformidade (`visual_play021_ref_master_goldens_test.dart`):
  re-baselinado para o refinamento aprovado — antes da regravação a divergência
  era **9,61%**, acima do limite de 6%; depois, **0,00%**.
- Contrato de composição atualizado em `agenda_master_composition_test.dart`:
  “PRÓXIMOS EVENTOS aproveita o espaço liberado pelo clima e nenhum card
  aparece cortado” (≥ 4 cards inteiros, rodapé de cada card dentro do painel,
  clima na altura compacta).

---

## 6. Arquivos alterados

| Arquivo | Alteração |
|---|---|
| `lib/features/agenda/widgets/agenda_weather_card.dart` | cartão compacto (136px / 176px com leitura), corpo centrado, fontes e respiros reduzidos, faixa horária condicional |
| `lib/features/agenda/widgets/agenda_upcoming_events_card.dart` | altura explícita, `rowsThatFit`, viewport em múltiplos do card, `chromeHeight` real, sem teto de 3 cards |
| `lib/features/agenda/agenda_screen.dart` | orçamento da coluna: clima fixo/compacto, sobra para próximos eventos, gap 8px, import do provider de clima |
| `lib/features/agenda/widgets/agenda_notebook_day_panel.dart` | argolas menores/finas, gradiente e halo contidos, furo menor, passo 46px |
| `test/features/agenda/agenda_master_composition_test.dart` | contrato do refinamento (4 cards inteiros, clima compacto) |
| `test/features/agenda/visual_play021_ref_master_goldens_test.dart` | registro do RE-BASELINE 5 |
| `test/features/agenda/p022_goldens/ref_tela_completa_08_08_3_cards_master.png` | master regravado (anterior preservado em backup) |
| `test/features/agenda/zz_evidence/*.png` | renders dos 4 modos regravados |
| `docs/evidence/agenda-refino-20261021/` | evidências desta entrega |

---

## 7. Evidências e homologação

Renders harness (mesma árvore de widgets e mesmas fontes do app — Inter/Playfair):

- `01_dia_1584.png` … `04_lista_1584.png`, `05_semana_vazia_1584.png`
- `06_dia_1280.png` … `09_lista_1280.png`
- `encadernacao_antes_depois.png` — comparação do arame antes/depois

Homologação no app real:

- `scripts/run_agenda_visual_homolog.sh` → build debug com bundle
  `com.example.eventpro.agendahml` e **banco cópia** (nunca o oficial).
- `00-app-real-dia-1792x1120.png` — captura do app REAL (render do engine via
  VM service, 1792×1120 em tela cheia): clima compacto, quatro compromissos
  inteiros em PRÓXIMOS EVENTOS e argolas finas na folha do dia.
- **Banco oficial conferido depois da homologação:** `user_version = 36`,
  17 registros em `agenda_blocks`, SHA-256
  `7306b6dec85947d8ab30c3b69700f31e26e02acc3858f29a35dcb509a533203a`
  (inalterado, mtime 13:38).
- App encerrado ao final; nenhum processo de homologação ficou rodando.

---

## 8. Pendências / observações

- **Captura app-real de Semana/Mês/Lista:** a janela de homologação abriu em
  tela cheia (Space próprio) e a sessão atual não tem permissão de
  Acessibilidade para automação de janela; a captura de janela fora do Space
  ativo é recusada pelo macOS. Os três modos foram validados pelos renders do
  harness (`02_semana_1584.png`, `03_mes_1584.png`, `04_lista_1584.png`) e pela
  suíte `agenda_modes_navigation_test.dart` (verde).
- Em janelas baixas (ex.: 1280×800) a coluna de contexto continua rolando
  inteira, como já era o comportamento aprovado; nesse cenário o painel mantém
  3 cards inteiros (não sobra altura para o quarto).
- O cartão de clima real (com leitura) ficou em 176px e a faixa horária entra
  somente quando há corpo suficiente — não há fonte de clima configurada no
  produto hoje, então a tela em produção usa o estado indisponível (136px).
- Nenhuma promoção para produção e nenhum commit foram feitos.
