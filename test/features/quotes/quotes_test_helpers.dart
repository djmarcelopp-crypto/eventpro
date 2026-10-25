import 'package:eventpro/features/clients/client_type.dart';
import 'package:eventpro/features/clients/models/client.dart';
import 'package:eventpro/features/clients/models/client_address.dart';
import 'package:eventpro/features/catalog/catalog_category.dart';
import 'package:eventpro/features/catalog/catalog_item_type.dart';
import 'package:eventpro/features/catalog/models/catalog_item.dart';
import 'package:eventpro/features/quotes/models/quote.dart';
import 'package:eventpro/features/quotes/models/quote_client_snapshot.dart';
import 'package:eventpro/features/quotes/models/quote_company_capture_status.dart';
import 'package:eventpro/features/quotes/models/quote_company_snapshot.dart';
import 'package:eventpro/features/quotes/models/quote_event_snapshot.dart';
import 'package:eventpro/features/settings/models/company_address.dart';
import 'package:eventpro/features/settings/models/company_profile.dart';
import 'package:eventpro/features/settings/models/legal_representative.dart';
import 'package:eventpro/features/quotes/models/quote_line_item.dart';
import 'package:eventpro/features/quotes/models/quote_package_component_snapshot.dart';
import 'package:eventpro/features/quotes/models/quote_status.dart';
import 'package:eventpro/features/quotes/models/quote_status_history_entry.dart';

Client sampleClient({
  String id = 'client-1',
  ClientType type = ClientType.individual,
  String name = 'Maria Silva',
  String? tradeName,
  String? document,
  String? internalNotes,
}) {
  return Client(
    id: id,
    createdAt: DateTime(2024, 3, 10),
    type: type,
    name: name,
    tradeName: tradeName,
    phone: '67999998888',
    whatsApp: '67999998888',
    email: 'maria@example.com',
    document: document ?? '52998224725',
    address: const ClientAddress(
      street: 'Rua das Flores',
      number: '100',
      city: 'Campo Grande',
      state: 'MS',
    ),
    internalNotes: internalNotes,
  );
}

CatalogItem sampleCatalogItem({
  String id = 'item-1',
  String name = 'Caixa de som',
  double price = 1500,
  bool active = true,
}) {
  return CatalogItem.fromForm(
    type: CatalogItemType.equipment,
    name: name,
    category: CatalogCategory.sound,
    unit: 'Unidade',
    price: price,
    id: id,
    createdAt: DateTime(2024, 5, 1),
    active: active,
  );
}

QuoteLineItem sampleLineItem({
  String catalogItemId = 'item-1',
  String name = 'Caixa de som',
  String? description,
  String unit = 'Unidade',
  double quantity = 1,
  int unitPriceCents = 150_000,
  List<QuotePackageComponentSnapshot>? packageComponents,
}) {
  return QuoteLineItem(
    catalogItemId: catalogItemId,
    name: name,
    description: description,
    unit: unit,
    quantity: quantity,
    unitPriceCents: unitPriceCents,
    lineTotalCents: (quantity * unitPriceCents).round(),
    packageComponents: packageComponents,
  );
}

Quote sampleQuoteDraft({
  String id = 'quote-1',
  List<QuoteLineItem>? items,
  List<QuoteStatusHistoryEntry>? statusHistory,
  QuoteStatus status = QuoteStatus.sent,
  DateTime? createdAt,
  QuoteCompanySnapshot? companySnapshot,
}) {
  final created = createdAt ?? DateTime(2020, 1, 1);
  return Quote(
    id: id,
    number: 'SHOULD-BE-IGNORED',
    status: status,
    clientSnapshot: QuoteClientSnapshot.fromClient(sampleClient()),
    eventSnapshot: QuoteEventSnapshot.empty,
    items: items ?? [sampleLineItem()],
    subtotalCents: 0,
    discountCents: 0,
    freightCents: 0,
    totalCents: 0,
    statusHistory:
        statusHistory ??
        [
          QuoteStatusHistoryEntry(
            previousStatus: null,
            newStatus: QuoteStatus.draft,
            changedAt: created,
          ),
        ],
    companySnapshot: companySnapshot,
    createdAt: created,
    updatedAt: created,
    approvedAt: DateTime(2020, 1, 1),
  );
}

/// Fixture espelhando o orçamento real `ORC-2026-0006` (OMO-1).
///
/// Oito itens discriminados com preço unitário real, subtotal de R$ 8.800,00,
/// desconto de R$ 2.800,00 e total de R$ 6.000,00 — e os componentes de pacote
/// exatamente como estão em `quote_line_package_components`. É o caso que o
/// DJ PRO AI não conseguia reproduzir: conhecia os oito itens, as quantidades e
/// o total, mas os preços unitários não chegavam ao modelo — e a soma dos itens
/// (R$ 8.800,00) não coincide com o total (R$ 6.000,00) por causa do desconto.
Quote sampleQuote006({
  String id = 'quote-006',
  QuoteStatus status = QuoteStatus.approved,
  DateTime? createdAt,
}) {
  final items = <QuoteLineItem>[
    sampleLineItem(name: 'DJ', quantity: 1, unitPriceCents: 40000),
    sampleLineItem(
      name: 'KIT ILUMINAÇÃO CÊNICA',
      unit: 'Pacote',
      quantity: 1,
      unitPriceCents: 100000,
      packageComponents: const [
        QuotePackageComponentSnapshot(
          name: 'PAR LED 18X15',
          unit: 'Unidade',
          typeLabel: 'Equipamento',
          categoryLabel: 'Iluminação',
          quantityPerPackage: 20,
        ),
      ],
    ),
    sampleLineItem(
      name: 'KIT PAINEL DE LED P3.9 2X3',
      quantity: 1,
      unitPriceCents: 190000,
    ),
    sampleLineItem(name: 'PRATICÁVEL', quantity: 4, unitPriceCents: 20000),
    sampleLineItem(name: 'PAR LED 18X15', quantity: 10, unitPriceCents: 5000),
    sampleLineItem(
      name: 'RIDER BANDA SIMPLIFICADO',
      unit: 'Pacote',
      quantity: 1,
      unitPriceCents: 300000,
      packageComponents: const [
        QuotePackageComponentSnapshot(
          name: 'MESA DM20 SOUNDKING',
          unit: 'Unidade',
          typeLabel: 'Equipamento',
          categoryLabel: 'Áudio',
          quantityPerPackage: 1,
        ),
        QuotePackageComponentSnapshot(
          name: 'MONITOR 15A',
          unit: 'Unidade',
          typeLabel: 'Equipamento',
          categoryLabel: 'Áudio',
          quantityPerPackage: 2,
        ),
        QuotePackageComponentSnapshot(
          name: 'SUBWOOFER 18X2',
          unit: 'Unidade',
          typeLabel: 'Equipamento',
          categoryLabel: 'Áudio',
          quantityPerPackage: 4,
        ),
        QuotePackageComponentSnapshot(
          name: 'CABO XLR 10M',
          unit: 'Unidade',
          typeLabel: 'Acessório',
          categoryLabel: 'Áudio',
          quantityPerPackage: 10,
        ),
      ],
    ),
    sampleLineItem(name: 'STROOBO 1000w', quantity: 6, unitPriceCents: 10000),
    sampleLineItem(name: 'MOVING HEAD 9R', quantity: 6, unitPriceCents: 10000),
  ];
  return sampleQuoteDraft(
    id: id,
    status: status,
    createdAt: createdAt,
    items: items,
  ).copyWith(
    number: 'ORC-2026-0006',
    subtotalCents: 880000,
    discountCents: 280000,
    freightCents: 0,
    totalCents: 600000,
  );
}

QuoteCompanySnapshot sampleCompanySnapshot({
  DateTime? capturedAt,
  String tradeName = 'DJ Marcelo PP',
  QuoteCompanyCaptureStatus captureStatus =
      QuoteCompanyCaptureStatus.configured,
  String? logoReference,
}) {
  final captured = capturedAt ?? DateTime(2026, 7, 13, 10, 0);
  return QuoteCompanySnapshot(
    identification: QuoteCompanyIdentification(
      tradeName: tradeName,
      legalName: 'Marcelo PP Festas LTDA',
      cnpjDigits: '11222333000181',
    ),
    contact: const QuoteCompanyContact(
      phoneDigits: '67999990000',
      whatsAppDigits: '67988887777',
      email: 'contato@djmarcelo.com',
    ),
    address: const QuoteCompanyAddress(
      postalCode: '79002010',
      street: 'Rua Example',
      number: '100',
      city: 'Campo Grande',
      state: 'MS',
    ),
    legalRepresentative: const QuoteCompanyLegalRepresentative(
      fullName: 'Marcelo PP',
      cpfDigits: '52998224725',
    ),
    logoReference: logoReference,
    captureStatus: captureStatus,
    capturedAt: captured,
  );
}

CompanyProfile sampleConfiguredCompanyProfile({
  DateTime? timestamp,
  String? logoReference,
}) {
  final now = timestamp ?? DateTime(2026, 7, 13, 10, 0);
  return CompanyProfile(
    tradeName: 'DJ Marcelo PP',
    legalName: 'Marcelo PP Festas LTDA',
    cnpjDigits: '11222333000181',
    phoneDigits: '67999990000',
    whatsAppDigits: '67988887777',
    email: 'contato@djmarcelo.com',
    logoReference: logoReference,
    address: const CompanyAddress(
      postalCode: '79002010',
      street: 'Rua Example',
      number: '100',
      city: 'Campo Grande',
      state: 'MS',
    ),
    legalRepresentative: const LegalRepresentative(
      fullName: 'Marcelo PP',
      cpfDigits: '52998224725',
    ),
    createdAt: now,
    updatedAt: now,
  );
}

CompanyProfile sampleIncompleteCompanyProfile({DateTime? timestamp}) {
  final now = timestamp ?? DateTime(2026, 7, 13, 10, 0);
  return CompanyProfile(
    tradeName: 'DJ Marcelo PP',
    phoneDigits: '67999990000',
    createdAt: now,
    updatedAt: now,
  );
}

Quote buildRichQuoteAddDraft({String id = 'quote-rich'}) {
  return Quote(
    id: id,
    number: 'IGNORED',
    status: QuoteStatus.draft,
    clientSnapshot: QuoteClientSnapshot.fromClient(sampleClient()),
    eventSnapshot: QuoteEventSnapshot(
      name: 'Casamento Ana',
      type: 'Social',
      date: DateTime(2026, 9, 15),
      guestCount: 150,
    ),
    items: [
      sampleLineItem(
        name: 'Caixa de som',
        description: 'Potência 500W',
        quantity: 2,
      ),
    ],
    subtotalCents: 0,
    discountCents: 10_000,
    freightCents: 5_000,
    totalCents: 0,
    statusHistory: const [],
    validUntil: DateTime(2026, 8, 1),
    notes: 'Observação pública do orçamento',
    internalNotes: 'Nota interna da equipe',
    createdAt: DateTime(2020, 1, 1),
    updatedAt: DateTime(2020, 1, 1),
  );
}

Quote buildMinimalQuoteAddDraft({String id = 'quote-minimal'}) {
  return Quote(
    id: id,
    number: 'IGNORED',
    status: QuoteStatus.draft,
    clientSnapshot: QuoteClientSnapshot.fromClient(sampleClient()),
    eventSnapshot: QuoteEventSnapshot.empty,
    items: [sampleLineItem()],
    subtotalCents: 0,
    discountCents: 0,
    freightCents: 0,
    totalCents: 0,
    statusHistory: const [],
    createdAt: DateTime(2020, 1, 1),
    updatedAt: DateTime(2020, 1, 1),
  );
}
