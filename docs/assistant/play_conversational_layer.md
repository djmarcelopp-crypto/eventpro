# PLAY — FASE CONVERSACIONAL ("Uma IA. Um cérebro. A empresa inteira.")

Camada de **linguagem** do DJ PRO AI. Não é um módulo do Planner, não lê nem
escreve no ERP e não substitui nenhum gate: o que ela faz é garantir que o que o
usuário lê soe como conversa, não como diagnóstico interno.

> **Não** cria segunda IA, segundo pipeline, provider novo ou HTTP/SDK.
> **Não** altera schema, catálogo de tools (**225**) ou `schemaVersion` (**12**).
> Toda ação continua passando por `INTENT → FIELDS → CONFLICT → CONFIRMATION → EXECUTE → VERIFY → RESPONSE`.

## Problema que a fase resolve

O pipeline é determinístico e registra o próprio estado — qual fonte foi
planejada e não entregue, se o contexto foi suficiente, qual módulo respondeu.
Isso é diagnóstico: pertence a logs e painéis de debug. Quando esse vocabulário
vazava para o texto, a conversa virava relatório:

- `Interpretei como…`
- `Nenhuma ação automática foi executada`
- `Limitações de contexto`
- `Fontes presentes…`
- `Minha recomendação: … Base: …`
- `Proposal Copilot`
- saudação repetindo a apresentação a cada turno

## Camadas

`lib/features/assistant/domain/play_conversation/`

| Arquivo | Papel |
|---------|-------|
| `play_conversational_intent.dart` | Resolve turnos sociais (`greeting`, `farewell`, `thanks`, `wellbeing`, `identity`, `capability`, `smallTalk`) **sem** vocabulário operacional. Um turno com dado de ERP nunca é social. |
| `play_social_reply.dart` | `PlaySocialReplyComposer` — saudação canônica por hora local, identidade única (`Sou o DJ PRO AI, o assistente do OPPERAI`) e resposta a "quem é você?"/ "o que você faz?". |
| `play_technical_copy_phraser.dart` | `PlayTechnicalCopyPhraser.humanize()` — traduz códigos do motor (`NEEDS_CONFIRMATION` → `precisa de confirmação`), prefixos de módulo (`Multimodal:` → `Análise do material:`) e atribuições (`proposal=40` → `Prontidão da proposta: 40`). |
| `play_limitation_phraser.dart` | `PlayLimitationPhraser` — decide o que de uma limitação pode virar frase. Código interno (`insufficient_context`, `timeline_unavailable`, `…`) ou texto com jargão (`=false`, `canplay`, `intenttype`, `blueprint`, `correlationid`) **não aparece**. |
| `play_positioning_context.dart` | CP-2 — `PlayPositioningContext`, o contexto **já decidido** que um turno de posicionamento pode citar. A pipeline só o constrói quando o turno anterior realmente consultou a Agenda e a janela veio **vazia**, para que "amanhã está tranquilo" nunca seja dito sobre um dia que o DJ não olhou. |

`lib/features/assistant/presentation/play/play_natural_reply_composer.dart`
pré-processa toda seção e todo destaque por `PlayTechnicalCopyPhraser.humanize`
antes de deduplicar e montar a resposta.

## Regras de conversa

1. **Uma apresentação por conversa.** O primeiro turno apresenta; os seguintes
   nunca repetem `Sou o DJ PRO AI…`. A saudação varia com o número de turnos.
2. **Follow-ups continuam a conversa.** `onde?`, `que horas?`, `que horas
   termina?`, `e amanhã?`, `qual é o primeiro?`, `o que vem depois?` resolvem do
   que o turno anterior realmente apresentou (`PlayFollowUpResolver` +
   `PlayFollowUpContext`) — nunca de memória inventada.
3. **Consulta vazia é resposta.** Ausência de registro não é erro técnico: com a
   agenda no período pedido o DJ responde `Sua agenda está livre…`, mantendo o
   termo relativo que o usuário usou (`hoje`, `amanhã`) e a data concreta.
4. **Ação só com confirmação.** Criar compromisso continua exigindo
   `CONFIRMATION` explícita e verificação de persistência; recusa não grava e
   falha de gravação é reportada, nunca escondida.
5. **Turno social não é assunto.** Um "oi", "valeu" ou "quem é você?" não define
   módulo operacional nem cria pendência de autorização — a abertura lista os
   módulos que o DJ consulta, e ler isso como ação pendente envenenaria o
   próximo turno (um `e a equipe?` viraria pergunta de estoque).
6. **CP-2 — conversa casual sempre responde.** Risada e reconhecimento
   (`kkkk`, `haha`, `rsrs`, `que legal`, `que bom`, `show`, `top`, `entendi`,
   `combinado`) são conversa, nunca relatório de capacidade: um turno que o
   vocabulário social **explica por inteiro** tem o registro de conversa antes
   da síntese determinística. `show` sozinho é reconhecimento; `show do Rancho
   amanhã` mantém tokens e continua operacional — a sobra de tokens é o que
   torna a prioridade segura. A redação alterna com o número de turnos, então
   dois `kkkk` seguidos não repetem a frase.
7. **CP-2 — posicionamento cita o que foi mostrado.** Uma decisão sobre o que o
   último turno apresentou (`então vou tirar o dia de folga`, `então tá
   tranquilo`) responde citando a janela — **apenas** quando a pipeline
   confirmou que ela ficou vazia (`PlayPositioningContext`). Sem contexto
   confirmado, o DJ reconhece a decisão sem afirmar disponibilidade que não
   verificou.

## Capability

- `canPlayConversationalBase` — liga o tom de conversa (fraseado natural,
  limitações silenciosas, apresentação única).
- `localPlayUi()` liga o principal; `demoFriendly` liga os painéis de debug.
- Capability **off**: o comportamento anterior (texto determinístico do response
  builder) permanece intacto e testado.

## Testes

- `test/features/assistant/presentation/play/play_conversational_behavior_test.dart`
  — os 20 cenários de comportamento (conversa social, memória, follow-ups,
  consulta com e sem resultado, mudança de assunto, apresentação única, ausência
  de jargão, `CREATE_EVENT` com confirmação/recusa/falha de gravação, dia
  preservado) + o grupo **CP-2**: risada/reconhecimento nunca cai no chavão,
  `que legal` deixa de ser wellbeing, posicionamento cita a janela vazia,
  posicionamento sem contexto não afirma disponibilidade, turnos casuais
  seguidos não repetem a frase, e as duas guardas (`bom dia, …consulta` segue
  no pipeline; `show do Rancho`/`tem show amanhã?` continuam operacionais).
- `test/features/assistant/presentation/play/play_reply_expectations.dart` —
  asserções compartilhadas: resposta não vazia, sem fragmentos proibidos e sem
  promessa falsa de mutação no ERP.
- Suítes de UI do PLAY foram migradas para verificar **comportamento** (painel
  presente, conteúdo real, sem jargão) em vez de frases literais.

## Compatibilidade

- Nenhuma alteração de schema, migrations, DAOs, catálogo de tools ou providers.
- Suítes anteriores seguem passando; as asserções que fixavam o texto técnico
  foram migradas para asserções de comportamento.
