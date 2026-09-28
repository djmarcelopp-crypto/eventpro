# Regras de negócio — Agenda Inteligente (pesquisa rápida da Agenda)

## Visão geral

A Agenda oferece uma **pesquisa rápida** em português na faixa compacta do rodapé da coluna direita da `AgendaScreen` ("Pergunte sobre sua agenda..."). É a mesma pergunta de disponibilidade de sempre ("Estou livre sábado?", "O que tenho amanhã?"), agora como **ponto de entrada curto** dentro da própria Agenda.

A pesquisa é **determinística** — Dart puro, sem IA/LLM e sem rede: a mesma frase, com os mesmos dados, produz exatamente a mesma resposta.

Ela **não duplica, não cria e não persiste nada**:

- não altera banco nem schema;
- não cria nem edita eventos, bloqueios ou notas;
- não tem motor próprio — reutiliza a **mesma trilha de leitura do DJ PRO AI** (planejador determinístico sobre o port de consulta modular da Agenda).

O DJ PRO AI completo (avatar, voz, conversa longa, escrita) vive na **tela própria** do assistente (`/assistant`), para onde a pesquisa encaminha sempre que a pergunta ultrapassa uma consulta rápida.

## Fluxo

```text
"Pergunte sobre sua agenda..."
      │
      ▼
LocalPlayQuickAskService                          (decide: responde ou encaminha)
      │
      ├─ LocalPlayDateResolver                    (camada de datas COMPARTILHADA com o DJ PRO AI)
      │        └─ sem data na frase → DIA EM FOCO da Agenda
      │
      ▼
PlayQueryPlanner (C3) → LocalPlayQueryPlannerExecutor → PlayModuleQueryPort (C2)
      │
      ▼
AgendaToolsQueryPort → LocalAgendaTools → AgendaQueryService
      │                                        └─ AgendaAvailabilityAnalyzer (free/partial/busy)
      ▼
resposta PT-BR compacta (até 3 linhas)
      │
      └─ fora do escopo ──► /assistant (tela completa do DJ PRO AI)
```

O relógio é **injetável** e vem do `agendaBlockClockProvider` já existente na Agenda (criado na TASK-025) — nenhum provider de relógio novo.

## O que a pesquisa responde e o que ela encaminha

| Situação | Comportamento |
|---|---|
| Pergunta de leitura da Agenda sobre **um dia** ("O que tenho amanhã?", "O que tenho dia 10?", "Como está minha agenda no dia 20/08?") | Responde com os dados reais do dia |
| Disponibilidade de um dia ("Estou livre sábado?", "Estou livre hoje?") | Responde com o status `free`/`partial`/`busy` do dia |
| Janela de horário dentro do dia ("Tenho evento depois das 20h?") | Responde sobre a janela, ancorada no dia resolvido (ou no dia em foco) |
| Próximo evento ("Qual meu próximo evento?") | Responde com o próximo evento **a partir de agora** |
| Conflitos ("Tenho conflito no sábado?") | Responde com os pares conflitantes do período |
| Frase **sem data** (nenhuma data citada) | Responde sobre o **dia em foco** na Agenda — o dia que está na tela |
| Frase **sem data** e sem dia em foco | Encaminha para a tela do DJ PRO AI |
| Datas **conflitantes** na frase (a camada de datas encontrou duas datas diferentes) | Encaminha — escolher uma seria inventar |
| Período com **mais de um dia** (semana, mês, intervalo) | Encaminha — o resumo multi-dia é da tela completa |
| Pergunta de **outro módulo** (orçamentos, clientes, estoque, financeiro…) | Encaminha |
| **Ação de escrita** (criar/editar/nota rápida, "me lembra de…") | Encaminha — a pesquisa nunca escreve |
| Plano não executável pela caixa ou **leitura que falhou** | Encaminha — uma falha nunca vira "nada na agenda" |

## Status de disponibilidade (`free` / `partial` / `busy`)

Aplicados por `AgendaAvailabilityAnalyzer.analyze` a um único período (dia civil inteiro ou intervalo de horário explícito):

| Status | Condição |
|---|---|
| `free` | Nenhuma ocupação sobrepõe o período consultado |
| `partial` | Ao menos uma ocupação sobrepõe o período, mas resta ao menos um intervalo livre dentro dele |
| `busy` | As ocupações cobrem integralmente o período consultado, sem nenhum intervalo livre |

- **Período padrão:** quando nenhum horário é especificado na frase, o período é o dia civil inteiro (`00:00` até `00:00` do dia seguinte, horário local, sem conversão de fuso).
- **Período com horário explícito:** frases como "depois das 20h" ou "das 20h às 23h" restringem o período a esse intervalo **dentro do dia já resolvido** — a janela só é composta quando a resolução aponta para um único dia; em períodos multi-dia a janela seria ambígua e a pergunta é encaminhada.
- **Ocupações fora do período:** são ignoradas — não entram na contagem, não afetam o status.
- **Bordas de horário:** dois intervalos que apenas se tocam (um termina exatamente quando o outro começa) são tratados como contíguos, nunca como conflito ou lacuna — evita falso `partial` por um "buraco" de zero segundos.
- **Eventos atravessando a meia-noite:** uma ocupação com `start`/`end` cruzando `00:00` é recortada ao período consultado; pode aparecer como `partial` em dois dias civis consecutivos (o dia em que começa e o dia em que termina).

### Limite conhecido: período com mais de um dia

A análise por ferramenta (`LocalAgendaTools`) monta o intervalo pedido, mas consulta a Agenda **apenas no primeiro dia civil do intervalo** — em uma pergunta como "Quais dias desta semana estão livres?", o status devolvido reflete só o dia inicial, ainda que o rótulo cubra a semana.

Por isso a pesquisa rápida **encaminha** qualquer período com mais de um dia para a tela do DJ PRO AI, em vez de responder com um resumo que não leu. A correção do caminho multi-dia está registrada como task pendente (ver `TASKS.md` / `docs/tasks/`), com plano e aprovação próprios.

## Conflitos

Um conflito é um par de `AgendaOccupancy` cujos intervalos se sobrepõem (`AgendaOverlapChecker`, já existente desde a TASK-025 — regra "half-open": `firstStart < secondEnd && secondStart < firstEnd`). A pesquisa **não recalcula** essa regra: apenas reporta os pares encontrados dentro do período consultado — a regra vive no Analyzer, compartilhado com o DJ PRO AI.

## Somente leitura

- A consulta lê pelo `AgendaQueryService` — a **mesma leitura da Agenda** (bloqueios manuais do repositório + ocupações computadas dos orçamentos) — e pelo mesmo port de consulta modular usado pelo DJ PRO AI.
- **Nunca escreve:** nenhuma consulta cria, altera ou remove `AgendaBlock`, orçamento, nota ou lançamento. Há teste dedicado provando zero escritas no repositório.
- **Cada pergunta é uma leitura nova:** ao contrário do card antigo, que respondia sobre a lista já hidratada na tela, a faixa consulta a fonte a cada envio. O que permanece garantido por teste é que a consulta **não altera o estado hidratado** da Agenda nem dispara escrita.
- **Sem histórico:** cada envio é independente; a caixa não guarda conversa. Memória de contexto é atributo da tela completa do DJ PRO AI.

## Como uma ação é apresentada na Agenda

- Faixa compacta de **56px** no rodapé da coluna direita (`AgendaQuickAskBar`), encostada na mesma linha de base da coluna esquerda — sem deixar vazio.
- Marca discreta do DJ (tocar nela foca o campo), campo de texto, botão de envio (habilitado só quando há texto) e `ENTER` que também dispara a consulta.
- A resposta entra em **até três linhas**, com o mesmo tom curto e direto da faixa, e pode ser dispensada. Ao reescrever a pergunta, a resposta anterior sai de cena.
- Proteção contra duplo disparo: uma segunda submissão antes de a primeira concluir é ignorada.
- A Agenda continua protagonista: calendário, Agenda do Dia, Próximos Eventos e timeline não se movem quando a resposta aparece — só a coluna direita reage.
- Sem avatar 3D, sem microfone, sem saudação e sem conversa longa: esses recursos vivem na tela própria do DJ PRO AI.

## Fora de escopo / limites conhecidos

- **Resumo de vários dias** (semana, mês, intervalo) na faixa — encaminhado para a tela completa (limite acima).
- **Modo COMMERCIAL (demonstração):** os cards da MASTER vêm do cenário demonstrativo da tela, não do repositório; a pesquisa (como a trilha de leitura do DJ PRO AI) lê o repositório e responde "Nada na agenda" nessas datas. Comportamento herdado do pipeline existente.
- **IA/LLM, voz e conversa** — a faixa é determinística e textual; qualquer conversa mais longa acontece na tela do DJ PRO AI.
- **Recursos de equipe e equipamentos** — a análise não considera disponibilidade de equipe/equipamentos.
- **Montagem/desmontagem** — a análise opera sobre o intervalo único de cada `AgendaOccupancy`.
- **Bloqueio automático de conflitos** — a pesquisa apenas relata conflitos existentes; a decisão final permanece com o usuário (consistente com `docs/business-rules/agenda.md`).
