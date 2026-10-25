/// Identidade da **proposta comercial** que `create_quote` grava.
///
/// ## Por que este arquivo existe
///
/// A versão anterior derivava o id do rascunho de uma *impressão digital
/// parcial* dos campos **mais o dia do relógio** (`_draftIdFor`). Isso produzia
/// dois defeitos opostos, ambos de negócio:
///
/// 1. **Fusão de propostas distintas.** O canonical omitia `eventDate`,
///    `guestCount`, `unit`, `clientType`, `eventType`, `notes` e o homenageado.
///    O modelo enviava a data do evento, o orçamento guardava a data — e a
///    identidade a ignorava. Duas propostas que diferissem **só** nesses campos
///    resolviam para o mesmo id, e a segunda era engolida como "repetição".
/// 2. **Duplicação da mesma proposta.** A identidade carregava o **dia civil do
///    relógio**, não a operação. Retomar a mesma proposta no dia seguinte (ou
///    qualquer retry que cruzasse a meia-noite) gerava outro id e, portanto,
///    outro orçamento.
///
/// ## Regra adotada
///
/// A identidade é da **operação**, não do relógio e não de um subconjunto de
/// campos:
///
/// * **[draftIdFor] com `operationId` explícito** — identidade nomeada pelo
///   chamador. É o caminho para que duas propostas com campos idênticos
///   permaneçam independentes. Precisa de um id estável, então vence sempre.
/// * **[draftIdFor] sem `operationId`** — derivada do **canonical completo** de
///   [canonical], sem nenhum componente temporal. Assim o retry e a retomada da
///   mesma proposta resolvem para o mesmo rascunho em qualquer dia, e qualquer
///   diferença em campo comercial produz uma proposta independente.
///
/// O id derivado é **índice, não garantia**: a garantia contra duplicação é a
/// resolução por equivalência ([sameProposal]) feita pela porta de escrita, que
/// também reconhece rascunhos gravados por gerações anteriores de id — cuja
/// derivação era irreproduzível (a primeira usava `sessionId` + token de uso
/// único; a segunda, o dia do relógio).
library;

import '../models/quote.dart';
import '../models/quote_line_item.dart';

/// Identidade determinística da proposta comercial.
///
/// Puro e sem I/O: o mesmo rascunho produz sempre o mesmo id, em qualquer
/// máquina e em qualquer dia.
abstract final class QuoteProposalIdentity {
  /// Prefixo dos ids de uma operação **nomeada** pelo chamador.
  static const String explicitPrefix = 'asst-op-';

  /// Prefixo dos ids **derivados** da própria proposta.
  static const String derivedPrefix = 'asst-quote-';

  /// Prefixo comum a todo id já gravado pelo assistente (todas as gerações).
  static const String assistantPrefix = 'asst-';

  /// Versão do canonical. Gravada no próprio canonical para que uma futura
  /// mudança de regra não colida com ids já existentes.
  static const String canonicalVersion = 'v3';

  /// Id do rascunho que representa esta operação.
  ///
  /// [operationId] vazio ou ausente cai na derivação pelo canonical completo.
  static String draftIdFor(Quote draft, {String? operationId}) {
    final explicit = operationId?.trim() ?? '';
    if (explicit.isNotEmpty) {
      return '$explicitPrefix${digest64('op~$explicit')}';
    }
    return '$derivedPrefix${digest64(canonical(draft))}';
  }

  /// Canonical da proposta: **todo** campo comercial relevante, normalizado.
  ///
  /// Deliberadamente **sem relógio**. `createdAt`, `updatedAt`, `id`, `number`
  /// e `status` ficam de fora — são estado do registro, não conteúdo da
  /// proposta. `internalNotes` também: é anotação interna, não o que se propõe
  /// ao cliente.
  static String canonical(Quote draft) {
    final client = draft.clientSnapshot;
    final event = draft.eventSnapshot;

    final head = <String>[
      canonicalVersion,
      'clientType:${client.type.name}',
      'client:${normalize(client.displayName)}',
      'event:${normalize(event.name)}',
      'eventType:${normalize(event.type)}',
      'eventDate:${dayToken(event.date)}',
      'eventEndDate:${dayToken(event.endDate)}',
      'venue:${normalize(event.venueName)}',
      'guests:${event.guestCount ?? ''}',
      'honoree:${normalize(event.honoreeName)}',
      'notes:${normalize(draft.notes)}',
    ];

    // Itens ordenados por token: a ordem em que o modelo listou os itens não
    // muda a proposta — a mesma lista embaralhada continua sendo a mesma
    // operação.
    final items = [for (final item in draft.items) _itemToken(item)]..sort();

    final tail = <String>[
      'discount:${draft.discountCents}',
      'freight:${draft.freightCents}',
    ];

    return [...head, ...items, ...tail].join('~');
  }

  /// `true` quando os dois registros descrevem exatamente a mesma proposta.
  ///
  /// É esta comparação — e não o id — que decide se uma operação repetida já
  /// tem rascunho: por isso ela também reconhece rascunhos cujo id pertence a
  /// uma geração anterior, irreproduzível hoje.
  static bool sameProposal(Quote a, Quote b) =>
      canonical(a) == canonical(b);

  /// Token de um dia civil para o canonical — `aaaa-mm-dd`, ou vazio.
  ///
  /// Só a parte civil entra: a hora (e o fuso) com que o registro foi criado não
  /// é conteúdo da proposta.
  static String dayToken(DateTime? date) {
    if (date == null) return '';
    final year = date.year.toString().padLeft(4, '0');
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    return '$year-$month-$day';
  }

  /// Normalização de texto do canonical: sem espaços nas pontas, sem caixa e
  /// sem espaços internos redundantes.
  static String normalize(String? value) {
    if (value == null) return '';
    return value.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
  }

  static String _itemToken(QuoteLineItem item) {
    return [
      normalize(item.name),
      normalize(item.unit),
      quantityToken(item.quantity),
      item.unitPriceCents,
      item.catalogItemId ?? '',
    ].join('|');
  }

  /// Quantidade como texto estável: `2`, não `2.0`.
  ///
  /// A quantidade é `double`; sem isto, o mesmo valor lido do banco poderia
  /// render `2.0` e o conferido em memória `2` — e a proposta lida de volta
  /// deixaria de ser reconhecida como a mesma.
  static String quantityToken(double quantity) {
    if (quantity == quantity.roundToDouble() && quantity.abs() < 1e15) {
      return quantity.toInt().toString();
    }
    return quantity.toString();
  }

  /// FNV-1a de 64 bits em duas trilhas independentes.
  ///
  /// Uma trilha só (32 bits) tem chance de colisão alta demais para servir de
  /// identidade: duas propostas distintas colidindo passariam a ser "a mesma".
  /// Duas trilhas com bases e sal diferentes dão 64 bits sem depender de `int`
  /// de 64 bits nem de aritmética que mude entre plataformas.
  static String digest64(String input) {
    final low = _fnv1a32(input, 0x811c9dc5);
    final high = _fnv1a32('$input\u0000salt', 0x01000193);
    return high.toRadixString(16).padLeft(8, '0') +
        low.toRadixString(16).padLeft(8, '0');
  }

  static int _fnv1a32(String input, int seed) {
    var hash = seed;
    for (final unit in input.codeUnits) {
      hash ^= unit & 0xFF;
      hash = (hash * 0x01000193) & 0xFFFFFFFF;
      hash ^= (unit >> 8) & 0xFF;
      hash = (hash * 0x01000193) & 0xFFFFFFFF;
    }
    return hash;
  }
}
