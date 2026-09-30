import '../../catalog/models/catalog_item.dart';
import '../models/quote.dart';
import '../models/quote_line_draft.dart';
import '../models/quote_line_item.dart';
import 'quote_event_day_times_draft.dart';
import 'quote_money_display.dart';
import 'quote_quantity_parser.dart';

class QuoteFormInitializerValues {
  const QuoteFormInitializerValues({
    required this.selectedClientId,
    required this.lines,
    required this.discountText,
    required this.freightText,
    required this.eventName,
    required this.eventType,
    required this.eventStartTimeText,
    required this.eventEndTimeText,
    required this.eventVenueName,
    required this.eventAddress,
    required this.guestCountText,
    required this.honoreeName,
    required this.notes,
    required this.internalNotes,
    required this.guarantees,
    this.validUntil,
    this.eventDate,
    this.eventEndDate,
    this.eventDayTimesDraft = QuoteEventDayTimesDraft.continuous,
  });

  final String? selectedClientId;
  final List<QuoteLineDraft> lines;
  final String discountText;
  final String freightText;
  final DateTime? validUntil;
  final String eventName;
  final String eventType;
  final DateTime? eventDate;

  /// Data final do evento (v34). `null` = evento de um único dia.
  final DateTime? eventEndDate;

  /// Estado de edição dos horários por dia (v36). Contínuo — sem modo e sem
  /// linhas — para todo orçamento anterior à v36 e para o evento de um dia.
  final QuoteEventDayTimesDraft eventDayTimesDraft;

  final String eventStartTimeText;
  final String eventEndTimeText;
  final String eventVenueName;
  final String eventAddress;
  final String guestCountText;
  final String honoreeName;
  final String notes;
  final String internalNotes;

  /// Garantias por orçamento (v34). Vazio quando nunca preenchidas.
  final String guarantees;
}

abstract class QuoteFormInitializer {
  static QuoteFormInitializerValues fromQuote(Quote quote) {
    final event = quote.eventSnapshot;

    return QuoteFormInitializerValues(
      selectedClientId: quote.clientSnapshot.sourceClientId,
      lines: [
        for (var i = 0; i < quote.items.length; i++)
          lineDraftFromItem(quote.items[i], draftId: 'line_${i + 1}'),
      ],
      discountText: quote.discountCents > 0
          ? QuoteMoneyDisplay.formatForInput(quote.discountCents)
          : '',
      freightText: quote.freightCents > 0
          ? QuoteMoneyDisplay.formatForInput(quote.freightCents)
          : '',
      validUntil: quote.validUntil,
      eventName: event.name ?? '',
      eventType: event.type ?? '',
      eventDate: event.date,
      eventEndDate: event.endDate,
      eventDayTimesDraft: QuoteEventDayTimesDraft.fromSnapshot(event),
      eventStartTimeText: event.startTime ?? '',
      eventEndTimeText: event.endTime ?? '',
      eventVenueName: event.venueName ?? '',
      eventAddress: event.addressSummary ?? '',
      guestCountText: event.guestCount == null
          ? ''
          : event.guestCount.toString(),
      honoreeName: event.honoreeName ?? '',
      notes: quote.notes ?? '',
      internalNotes: quote.internalNotes ?? '',
      guarantees: quote.guarantees ?? '',
    );
  }

  static QuoteLineDraft lineDraftFromItem(
    QuoteLineItem item, {
    required String draftId,
  }) {
    return QuoteLineDraft(
      draftId: draftId,
      catalogItemId: item.catalogItemId ?? '',
      name: item.name,
      description: item.description,
      unit: item.unit,
      quantityText: QuoteQuantityParser.formatForInput(item.quantity),
      priceText: QuoteMoneyDisplay.formatForInput(item.unitPriceCents),
      isExistingLine: true,
      packageComponents: item.packageComponents,
    );
  }
}

enum QuoteLineCatalogAvailability { active, inactive, missing }

abstract class QuoteLineCatalogStatus {
  static QuoteLineCatalogAvailability resolve({
    required bool isExistingLine,
    required String catalogItemId,
    required CatalogItem? catalogItem,
  }) {
    if (catalogItem == null) {
      return QuoteLineCatalogAvailability.missing;
    }
    if (!catalogItem.active) {
      return QuoteLineCatalogAvailability.inactive;
    }
    return QuoteLineCatalogAvailability.active;
  }

  static String? warningMessage(QuoteLineCatalogAvailability availability) {
    return switch (availability) {
      QuoteLineCatalogAvailability.active => null,
      QuoteLineCatalogAvailability.inactive =>
        'Item inativo no catálogo. Você pode manter, editar valores ou remover '
            'manualmente. Para atualizar pelo catálogo, remova e adicione novamente.',
      QuoteLineCatalogAvailability.missing =>
        'Item não encontrado no catálogo. Você pode manter, editar valores ou '
            'remover manualmente. Para atualizar pelo catálogo, remova e adicione '
            'novamente.',
    };
  }
}
