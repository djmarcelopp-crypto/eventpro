# EVENTPRO — AJUSTE CIRÚRGICO DA AGENDA

Relatório curto da correção da data inicial da Agenda Pro na **BASE CONGELADA OFICIAL**.

---

## 1. Arquivo(s) alterado(s)

| Arquivo | Tipo de alteração |
|---|---|
| `lib/features/agenda/providers/agendapro_view_state_provider.dart` | Correção da origem da data inicial |
| `test/features/agenda/agenda_test_helpers.dart` | Ajuste de determinismo dos testes (cenário MASTER congelado) |

**Nenhum outro arquivo foi alterado** — layout, design, tokens, componentes, navegação, filtros, compromissos, CRUD, voz, banco/schema e demais telas permanecem intactos.

---

## 2. Causa raiz

A Agenda Pro abria sempre em **08/08/2026** porque o método `_anchorDate()` do `AgendaproViewStateNotifier` retornava a constante `commercialReferenceDate` (08/08/2026) sempre que o modo COMMERCIAL (MASTER) estava ativo:

```dart
DateTime _anchorDate() {
  if (ref.read(agendaCommercialModeProvider)) {
    return commercialReferenceDate;   // ← data congelada 08/08/2026
  }
  return DateTime.now();
}
```

Como `agendaCommercialModeProvider` é `true` por padrão na base congelada (`lib/features/agenda/providers/agendapro_demo_provider.dart`), a data inicial usada era sempre a constante de demonstração `commercialReferenceDate` = **08/08/2026**, em vez da data atual do sistema.

---

## 3. Alteração realizada

Substituiu-se **somente a origem da data inicial** para usar a data atual do sistema, via `agendaBlockClockProvider` (que retorna `DateTime.now()` em produção). Todo o restante do provider foi preservado:

```dart
DateTime _anchorDate() {
  return ref.read(agendaBlockClockProvider)();
}
```

O `agendaBlockClockProvider` (`lib/features/agenda/providers/agenda_block_clock_provider.dart`) é um provedor de relógio injetável: em produção retorna `DateTime.now()`, e nos testes pode ser sobrescrito para manter o cenário determinístico.

**Ajuste de testes:** para que os 255 testes existentes do modo COMMERCIAL (MASTER) continuassem determinísticos, o helper `pumpAgendaApp` agora sobrescreve `agendaBlockClockProvider` com `commercialReferenceDate` (08/08/2026) **apenas quando** `commercialMode: true` é passado. Nenhum teste foi modificado em suas asserções.

**Não foram modificados:** dados existentes da Agenda, compromissos, banco/schema, layout, visual, Design Freeze, OPERAÇÃO/LIFE, calendário, filtros, CRUD, voz e navegação.

---

## 4. Verificações executadas

### 4.1 `flutter analyze`

```text
109 issues found. (ran in 14.4s)
```

0 erros. Apenas infos/warnings pré-existentes (mesmos já presentes antes da correção, sem novas ocorrências relacionadas à Agenda).

### 4.2 Testes específicos da Agenda

```text
flutter test test/features/agenda
00:40 +255: All tests passed!
```

**255 testes da Agenda passando** (antes e depois da correção), incluindo os do modo MASTER (COMMERCIAL) que dependem do cenário 08/08.

### 4.3 Build macOS

```text
flutter build macos --debug
✓ Built build/macos/Build/Products/Debug/eventpro.app
```

Build concluído com sucesso. O bundle foi recompilado com a correção (App.framework reescrito às 21:13).

### 4.4 Abertura do app e confirmação da data inicial

- App aberto via `flutter run -d macos --debug` (VM Service ativo) e via `open build/macos/.../eventpro.app`.
- Navegação até a Agenda Pro (via NavigationRail) confirmada pela árvore de widgets (`AgendaScreen` + `AgendaProHeader`).
- Inspeção do header da Agenda Pro via widget inspector (`getDetailsSubtree`):

| Widget | Valor exibido |
|---|---|
| Text "HOJE" | `"HOJE"` |
| Text da data (dia) | `"SEXTA, 14 DE AGOSTO"` |
| Text do mês | `"Agosto 2026"` |

**ANTES:** 08/08/2026
**DEPOIS:** **14/08/2026** (data atual do sistema — sexta-feira, 14 de agosto de 2026)

A Agenda Pro abre agora posicionada na **data atual do sistema**.

---

## 5. Conclusão

- A correção foi cirúrgica: **1 linha de origem de data** no provider central + sobrescrita do relógio apenas nos helpers de teste.
- Nenhuma outra funcionalidade, layout, dado, banco ou tela foi tocada.
- `flutter analyze`, testes da Agenda (255/255), build macOS e validação visual no app **aprovados**.

Aguardando validação visual do PO.
