# BUG-AGENDA-MULTIDIA — DJ PRO AI responde disponibilidade/conflito só com o 1º dia

> **Status:** **CORRIGIDO ✅ — patch aplicado e validado** (09/10/2026)
> **Aprovação:** concedida explicitamente pelo proprietário em 09/10/2026.
> **Natureza:** defeito de correção em leitura (read-only) do DJ PRO AI.
> **Commit:** `6148e10` — *fix(dj-pro-ai): agenda multi-dia deixa de analisar só o primeiro dia* (**sem push**).
> **Teste de regressão:** `test/features/assistant/domain/play_agenda_tools/local_agenda_tools_multi_day_test.dart` — **ativo** (o `skip` foi removido).

---

## 1. Sintoma

Perguntas de disponibilidade/conflito que cobrem **mais de um dia** (semana, mês, intervalo
de datas) recebem resposta calculada **apenas com o primeiro dia civil** do intervalo.

Exemplos afetados:

- *"Quais dias desta semana estão livres?"*
- *"Como está o mês de agosto?"*
- *"Tenho algum conflito nos próximos 7 dias?"*

O usuário pode receber **"sua agenda está livre"** para um período em que há compromissos
reais nos dias seguintes — uma resposta **falsa e tranquilizadora**.

Perguntas de um único dia continuam corretas.

---

## 2. Caminho real da pergunta

```
Pergunta
  → PlayQueryPlannerEngine.plan        (resolve windowFrom/windowTo e escolhe checkAvailability)
  → LocalPlayQueryPlannerExecutor      (PlayModuleQueryRequest)
  → AgendaToolsQueryPort               (PlayAgendaToolRequest)
  → LocalAgendaTools._checkAvailability/_checkConflicts
  → LocalAgendaTools._analyze          ◀── DEFEITO
  → AgendaQueryService.queryWindow
  → AgendaAvailabilityAnalyzer.analyze
```

---

## 3. Causa-raiz (dois defeitos que se somam)

### Defeito A — `resolveInterval()` ignora `windowTo`

`lib/features/assistant/domain/play_agenda_tools/play_agenda_tool_request.dart`

```dart
final anchor = date ?? windowFrom;
final start = DateTime(anchor.year, anchor.month, anchor.day);
return (start: start, end: start.add(const Duration(days: 1)));   // ← 1 dia só
```

Um intervalo `windowFrom..windowTo` (a forma como o planner expressa "semana/mês") **colapsa
para um único dia civil**. `windowTo` nunca é lido.

### Defeito B — `_analyze` consulta apenas o primeiro dia

`lib/features/agenda/assistant/local_agenda_tools.dart`

```dart
final day = DateTime(interval.start.year, interval.start.month, interval.start.day);
final page = await _service.queryWindow(
  from: day,
  to: day,        // ← consulta SÓ o primeiro dia civil
  offset: 0,
  limit: AgendaQueryService.defaultMaxScan,
);
return (
  result: AgendaAvailabilityAnalyzer.analyze(
    date: day,
    occupancies: page.items,        // ← só as ocupações do 1º dia
    periodStart: interval.start,    // ← mas o período passado é o intervalo INTEIRO
    periodEnd: interval.end,
  ),
  day: day,
);
```

O analisador recebe o **período completo** mas apenas as **ocupações do primeiro dia**.
Como `AgendaAvailabilityAnalyzer` filtra/recorta por sobreposição ao período, os dias
seguintes simplesmente **não existem** para ele — e um período sem ocupações é classificado
como `free`.

O Defeito B é independente do A: também afeta janela explícita que **cruza a meia-noite**
(ex.: `22h → 02h`), que não passa por `windowTo`.

> `getEventsByDateRange` **não** tem o defeito: usa `windowFrom`/`windowTo` diretamente.
> Por isso a listagem multi-dia já está correta e serve de controle.

---

## 4. Evidência de reprodução (executada)

Arquivo de regressão: `test/features/assistant/domain/play_agenda_tools/local_agenda_tools_multi_day_test.dart`
(5 casos + 1 controle). Executado **sem** o `skip`, contra o código atual:

```
00:00 +0 -1: checkAvailability: 1º dia livre + 2º dia ocupado NÃO é "free"
  Expected: not 'free'   Actual: 'free'
00:00 +0 -2: checkAvailability: conta ocupações de TODOS os dias do intervalo
  Expected: <2>          Actual: <1>
00:00 +0 -3: checkAvailability: janela explícita que cruza a meia-noite vê o dia seguinte
  Expected: <2>          Actual: <1>
00:00 +0 -4: checkConflicts: encontra o conflito que só existe no 2º dia
  Expected: found        Actual: empty
00:00 +2 -4: Some tests failed.
```

O caso de controle (`getEventsByDateRange` cobre 2 dias) **passa** — o harness está correto
e o defeito fica isolado ao caminho de disponibilidade/conflito.

---

## 5. Patch aplicado (validado antes e depois)

### 5.1 `play_agenda_tool_request.dart` — honrar `windowTo`

```diff
   ({DateTime start, DateTime end})? resolveInterval() {
     if (periodStart != null && periodEnd != null) {
       return (start: periodStart!, end: periodEnd!);
     }
     final anchor = date ?? windowFrom;
     if (anchor == null) return null;
     final start = DateTime(anchor.year, anchor.month, anchor.day);
-    return (start: start, end: start.add(const Duration(days: 1)));
+    final last = windowTo;
+    if (last == null) {
+      return (start: start, end: start.add(const Duration(days: 1)));
+    }
+    // [windowFrom]..[windowTo] são dias civis inclusivos.
+    final end = DateTime(last.year, last.month, last.day)
+        .add(const Duration(days: 1));
+    return (
+      start: start,
+      end: end.isAfter(start) ? end : start.add(const Duration(days: 1)),
+    );
   }
```

### 5.2 `local_agenda_tools.dart` — buscar todos os dias do intervalo

```diff
     final day = DateTime(
       interval.start.year,
       interval.start.month,
       interval.start.day,
     );
+    final lastDay = DateTime(
+      interval.end.year,
+      interval.end.month,
+      interval.end.day,
+    );
     final page = await _service.queryWindow(
       from: day,
-      to: day,
+      to: lastDay,
       offset: 0,
       limit: AgendaQueryService.defaultMaxScan,
     );
```

**Natureza:** somente leitura; nenhuma escrita, schema, migration, provider ou regra comercial.
`AgendaAvailabilityAnalyzer` continua sendo quem recorta com precisão ao período — a consulta
passa a trazer um **superconjunto** e o resultado é decidido pelo mesmo motor de sempre.

---

## 6. Validação do patch (executada)

| Verificação | Resultado |
|---|---|
| `local_agenda_tools_multi_day_test.dart` (5 casos + controle) | **6/6 passando** (antes: 2/6 — 4 falhas reais capturadas) |
| `local_agenda_tools_test.dart` (suíte existente, 10 casos) | **10/10 passando** — sem regressão |
| `play_agenda_period_parser_test.dart` (14 casos) | **14/14 passando** |
| `agenda_tools_query_port_test.dart` | passando |
| `test/features/agenda/**` + port | **324 testes passando** |
| `flutter analyze` | **0 erros** |

O patch foi validado primeiro de forma isolada (aplicado só para medição e **revertido**,
`git diff --quiet` confirmando o retorno ao `HEAD`) e, após a aprovação do proprietário,
**aplicado definitivamente**. O `skip` do grupo multi-dia foi **removido** — o teste de
regressão agora roda na suíte normal.

---

## 7. Estado no repositório

- **Correção aplicada** em:
  - `lib/features/assistant/domain/play_agenda_tools/play_agenda_tool_request.dart`
  - `lib/features/agenda/assistant/local_agenda_tools.dart`
- Teste de regressão **ativo**: `local_agenda_tools_multi_day_test.dart` (6 casos).
- **Nenhum commit** — a correção entra na working tree junto do restante do trabalho validado.

---

## 8. Aprovação solicitada

1. ~~Aplicar o patch e remover o `skip`.~~ **Concedida e executada em 09/10/2026.**
2. **Pendente:** registrar a correção como checkpoint próprio (commit) — aguarda autorização.
3. Opcional (fora deste bug): a mesma revisão de `resolveInterval` beneficia qualquer
   consumidor futuro do contrato.

**Escopo excluído:** escrita de agenda, criação/edição de compromissos, Agenda Pro (congelada),
schema, migrations, providers e qualquer regra de negócio.

---

## 9. Homologação dirigida — Lote Beta +11 (09/10/2026)

Correção empacotada no Beta `0.3.8+11` (bundle isolado `com.example.eventpro.beta11`), a partir
do HEAD `32cf3a8`. Resultados reais (nenhum commit, push ou alteração do Official/banco real):

| Verificação | Resultado |
|---|---|
| `local_agenda_tools_multi_day_test.dart` (range multi-dia: semana/mês) | **5/5 PASSED** |
| `flutter test` (suíte completa) | **6369 PASSED · 14 skipped · 0 falhas** |
| `flutter analyze` | **0 erros** |
| Smoke launch do bundle Beta +11 | **OK** — container isolado, Official intacto |

Casos cobertos: 1º dia livre + 2º dia ocupado não é "free"; ocupações de **todos** os dias do
intervalo são contadas; janela que cruza a meia-noite enxerga o dia seguinte; conflito que só
existe no 2º dia é encontrado; controle de `getEventsByDateRange`.

Status da pendência da seção 8: o checkpoint próprio (commit) **já foi criado** (`6148e10`).

Evidência: `~/Desktop/OPPERAI — ARQUIVOS/BETAS/OPPERAI-Beta-0.3.8+11-MULTI-DAY-AGENDA-PDF-FIX/EVIDENCIA-HOMOLOGACAO/`.
