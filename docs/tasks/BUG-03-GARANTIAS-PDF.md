# BUG #03 — Garantias longas derrubavam a geração do PDF

> **Status:** **CORRIGIDO ✅ — patch aplicado e validado** (09/10/2026)
> **Autorização:** investigação pedida pelo proprietário em 09/10/2026; correção aplicada
> na mesma sessão por ser **estritamente aditiva** (ver §5).
> **Natureza:** defeito de renderização no PDF do orçamento (somente leitura de dados).
> **Commit:** `cc60062` — *fix(quotes-pdf): garantias longas não derrubam mais a geração do PDF* (**sem push**).
> **Regressão:** `test/features/quotes/pdf/quote_pdf_guarantees_overflow_test.dart`.

---

## 1. Sintoma

Com um **texto de garantias longo** no orçamento (coluna `guarantees`, v34), a geração do PDF
falhava por completo com exceção — não saía documento nenhum.

```
PdfException: Widget won't fit into the page as its height (890.1337890625)
exceed a page height (777.8897637795275).
You probably need a SpanningWidget or use a single page layout
  package:pdf/src/widgets/multi_page.dart 386:11
  package:pdf/src/widgets/document.dart 118:10
  package:eventpro/features/quotes/pdf/services/quote_pdf_generator_service.dart 47:9
```

Registrado em `TASKS.md` (BUG #02) como *"40+ linhas de garantias ainda derrubam a geração"*,
verificado como **pré-existente** e deixado como **BUG #03 — não corrigido**.

---

## 2. Limite exato (medido)

Reprodução: garantias próprias, cada linha com ~100 caracteres, estilo Básico.

| Linhas de garantia | Resultado |
|---|---|
| 6 / 12 / 20 | ✅ PDF gerado |
| **30** | ❌ altura `890.1` > página `777.9` |
| 40 | ❌ altura `1173.5` |
| 45 | ❌ altura `1343.5` |
| 60 | ❌ altura `1740.2` |

O limite depende do comprimento do texto, não de um número fixo de linhas — "40+" era só a
observação empírica do PO.

---

## 3. Causa-raiz

A seção Garantias é montada como **um único card decorado** (título + `pw.Wrap` de cards) e,
desde a correção do BUG #02, envolvida em **`pw.Inseparable`** para que a quebra de página não
separe o título dos cards.

No pacote `pdf` 3.13.0:

```dart
class Inseparable extends SingleChildWidget {
  Inseparable({required Widget child, bool canSpan = false}) : _canSpan = canSpan, ...;
  @override
  bool get canSpan => _canSpan && super.canSpan;   // default: false
}
```

`canSpan = false` torna o bloco **indivisível**. O `MultiPage` decide (linhas 373-390):

```dart
final canSpan = child is SpanningWidget && child.canSpan;
if (offsetStart! - child.box!.height < offsetEnd) {
  if (child.box!.height <= pageHeight - pageHeightMargin && !canSpan) { /* nova página */ }
  if (!canSpan) {
    throw PdfException('Widget won\'t fit into the page as its height (...) ...');
  }
}
```

Ou seja: quando o card unificado fica **maior que uma página inteira**, não há para onde movê-lo
nem como dividi-lo → exceção. Não é problema de dados nem de regra — é altura × indivisibilidade.

---

## 4. Correção aplicada

Arquivo: `lib/features/quotes/pdf/services/quote_pdf_generator_service.dart`.

Os itens de garantia passam a ser renderizados em **blocos pagináveis** de no máximo
`_maxGuaranteeItemsPerBlock = 16` itens:

- **1 bloco** (≤16 itens): `pw.Inseparable(card)` — **exatamente a árvore de widgets de antes**;
- **2+ blocos**: `pw.Column([Inseparable(bloco1), SizedBox, Inseparable(bloco2), ...])` — cada
  bloco continua inteiro (título + seus cards nunca se separam — **invariante do BUG #02
  preservada**), e o `MultiPage` distribui os blocos seguintes nas próximas páginas.

O título **"Garantias"** aparece apenas no primeiro bloco; os demais trazem só os cards.

O `pw.Inseparable` deixou de ser aplicado no ponto de chamada (o próprio construtor agora
aplica por bloco).

---

## 5. Por que é seguro (regressão zero nos documentos que já funcionavam)

- A árvore de widgets é **idêntica** para ≤16 itens, que é todo documento existente e testado
  (a suíte do BUG #02 usa **5 garantias padrão** ou **2 linhas próprias**).
- Prova empírica: os bytes dos PDFs com **6 e 12 linhas são exatamente os mesmos** antes e
  depois da correção (`32046` e `33861`).
- Somente documentos que **hoje falham** (ou com **17+** linhas) mudam de saída — e passam a
  gerar PDF em vez de exceção.

---

## 6. Validação (executada)

| Verificação | Resultado |
|---|---|
| `quote_pdf_guarantees_overflow_test.dart` (novo: 20/30/40/45/60 linhas × 4 estilos + duplicação + invariante) | **passando** |
| `quote_pdf_styles_guarantees_test.dart` (invariante BUG #02 nos 4 estilos) | **passando** |
| `quote_pdf_event_end_date_and_guarantees_test.dart` | **passando** |
| `test/features/quotes/pdf` (suíte completa) | **235 passando · 0 falhas** |
| `flutter analyze` (pdf) | **0 erros** |

---

## 7. Limitação residual (documentada, não corrigida)

Se **uma única** linha de garantia for absurdamente longa (milhares de caracteres, sem quebras),
o bloco que a contém pode, sozinho, exceder a altura de uma página e a exceção reaparece. O
formato de garantias é "uma garantia por linha" (`QuoteGuarantees.ownItems`), então esse caso
exige um parágrafo gigante colado como uma linha única. Não é o cenário reportado e não foi
tratado — solução exigiria truncar/limitar texto (decisão de produto).

---

## 8. Escopo

**Alterado:** apenas a renderização da seção Garantias no PDF (1 arquivo de produção).
**Não alterado:** textos, cores, ícones, layout por estilo, demais seções, dados, banco, schema,
regras de negócio, `quote_guarantees.dart` (fonte única das garantias).

---

## 9. Homologação dirigida — Lote Beta +11 (09/10/2026)

Correção empacotada no Beta `0.3.8+11` (bundle isolado `com.example.eventpro.beta11`), a partir
do HEAD `32cf3a8`. Resultados reais (nenhum commit, push ou alteração do Official/banco real):

| Verificação | Resultado |
|---|---|
| `quote_pdf_guarantees_overflow_test.dart` (canônico: 20/30/40/45/60 × 4 estilos) | **8/8 PASSED** |
| `test/homologation/quote_pdf_guarantees_20_30_40_test.dart` (dirigido: 20/30/40 × 4 estilos) | **13/13 PASSED** |
| `quote_pdf_styles_guarantees_test.dart` (invariante BUG #02) | **PASSED** |
| `flutter test` (suíte completa) | **6369 PASSED · 14 skipped · 0 falhas** |
| `flutter analyze` | **0 erros** |
| Smoke launch do bundle Beta +11 | **OK** — container isolado, Official intacto |

Os quatro estilos (`white`/Básico, `darkPremium`/Premium, `letterhead`/Timbrado,
`executive`/Executive) geram documentos com 20, 30 e 40 linhas **sem exceção**, **sem perder
nenhuma linha** e com a seção "Garantias" presente. A limitação residual da seção 7 (uma única
linha gigantesca) permanece, inalterada.

Evidência: `~/Desktop/OPPERAI — ARQUIVOS/BETAS/OPPERAI-Beta-0.3.8+11-MULTI-DAY-AGENDA-PDF-FIX/EVIDENCIA-HOMOLOGACAO/`.
