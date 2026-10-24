import 'package:drift/drift.dart';

@DataClassName('ClientRow')
@TableIndex(name: 'idx_clients_created_at', columns: {#createdAt})
class Clients extends Table {
  TextColumn get id => text()();
  IntColumn get createdAt => integer()();
  TextColumn get type => text()();
  TextColumn get name => text()();
  TextColumn get tradeName => text().nullable()();
  TextColumn get phoneDigits => text().nullable()();
  TextColumn get whatsappDigits => text().nullable()();
  TextColumn get email => text().nullable()();
  TextColumn get documentDigits => text().nullable()();
  TextColumn get instagram => text().nullable()();
  TextColumn get birthday => text().nullable()();
  TextColumn get internalNotes => text().nullable()();
  TextColumn get postalCode => text().nullable()();
  TextColumn get street => text().nullable()();
  TextColumn get number => text().nullable()();
  TextColumn get complement => text().nullable()();
  TextColumn get neighborhood => text().nullable()();
  TextColumn get city => text().nullable()();
  TextColumn get state => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('CatalogItemRow')
@TableIndex(name: 'idx_catalog_items_active', columns: {#active})
@TableIndex(name: 'idx_catalog_items_type', columns: {#type})
class CatalogItems extends Table {
  TextColumn get id => text()();
  IntColumn get createdAt => integer()();
  TextColumn get type => text()();
  TextColumn get name => text()();
  TextColumn get category => text()();
  TextColumn get description => text().nullable()();
  TextColumn get unit => text()();
  IntColumn get priceCents => integer()();
  BoolColumn get active => boolean()();
  TextColumn get imageReference => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('CatalogPackageComponentRow')
@TableIndex(name: 'idx_pkg_components_component', columns: {#componentItemId})
class CatalogPackageComponents extends Table {
  @ReferenceName('package_components')
  TextColumn get packageId =>
      text().references(CatalogItems, #id, onDelete: KeyAction.cascade)();
  @ReferenceName('component_usages')
  TextColumn get componentItemId =>
      text().references(CatalogItems, #id, onDelete: KeyAction.restrict)();
  TextColumn get nameSnapshot => text()();
  TextColumn get unitSnapshot => text()();
  TextColumn get typeSnapshot => text()();
  TextColumn get categorySnapshot => text()();
  RealColumn get quantityPerPackage => real()();

  @override
  Set<Column<Object>> get primaryKey => {packageId, componentItemId};
}

@DataClassName('CompanyProfileRow')
class CompanyProfiles extends Table {
  @override
  String get tableName => 'company_profile';

  TextColumn get id => text()();
  TextColumn get tradeName => text()();
  TextColumn get legalName => text().nullable()();
  TextColumn get cnpjDigits => text().nullable()();
  TextColumn get stateRegistration => text().nullable()();
  TextColumn get logoReference => text().nullable()();
  TextColumn get phoneDigits => text().nullable()();
  TextColumn get whatsappDigits => text().nullable()();
  TextColumn get email => text().nullable()();
  TextColumn get instagram => text().nullable()();
  TextColumn get website => text().nullable()();
  TextColumn get postalCode => text().nullable()();
  TextColumn get street => text().nullable()();
  TextColumn get number => text().nullable()();
  TextColumn get complement => text().nullable()();
  TextColumn get neighborhood => text().nullable()();
  TextColumn get city => text().nullable()();
  TextColumn get state => text().nullable()();
  TextColumn get repFullName => text().nullable()();
  TextColumn get repCpfDigits => text().nullable()();
  TextColumn get repRole => text().nullable()();
  TextColumn get pixKeyType => text().nullable()();
  TextColumn get pixKey => text().nullable()();
  TextColumn get beneficiaryName => text().nullable()();
  TextColumn get paymentTerms => text().nullable()();
  IntColumn get defaultValidityDays => integer()();
  TextColumn get defaultPublicNotes => text().nullable()();
  IntColumn get createdAt => integer()();
  IntColumn get updatedAt => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('QuoteRow')
@TableIndex(name: 'idx_quotes_number', columns: {#number}, unique: true)
@TableIndex(name: 'idx_quotes_status', columns: {#status})
@TableIndex(name: 'idx_quotes_created_at', columns: {#createdAt})
@TableIndex(name: 'idx_quotes_updated_at', columns: {#updatedAt})
class Quotes extends Table {
  TextColumn get id => text()();
  TextColumn get number => text()();
  TextColumn get status => text()();
  IntColumn get subtotalCents => integer()();
  IntColumn get discountCents => integer()();
  IntColumn get freightCents => integer()();
  IntColumn get totalCents => integer()();
  TextColumn get validUntil => text().nullable()();
  TextColumn get notes => text().nullable()();
  TextColumn get internalNotes => text().nullable()();

  /// Revision counter (FASE 3 — Orçamentos, Etapa 1). Starts at 1 and is
  /// bumped every time a post-approval change is accepted. Default 1 keeps
  /// existing drafts/sent quotes on revision 1 after migration.
  IntColumn get revision => integer().withDefault(const Constant(1))();

  /// Free-text name of the person responsible for the quote (FASE 3).
  /// Optional; no user system is wired yet.
  TextColumn get responsibleName => text().nullable()();

  /// Commercial/payment terms of the quote (FASE 3). Optional; separate from
  /// the company snapshot payment terms so each quote can carry its own.
  TextColumn get paymentTerms => text().nullable()();

  /// Garantias apresentadas ao cliente no PDF da proposta (v34).
  ///
  /// Texto livre por orçamento, independente das garantias fixas de marketing
  /// que o gerador de PDF usa como fallback. Nullable — orçamentos anteriores
  /// à v34 ficam com NULL e continuam renderizando os cards padrão.
  TextColumn get guarantees => text().nullable()();

  IntColumn get createdAt => integer()();
  IntColumn get updatedAt => integer()();
  IntColumn get approvedAt => integer().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('QuoteClientSnapshotRow')
class QuoteClientSnapshots extends Table {
  TextColumn get quoteId =>
      text().references(Quotes, #id, onDelete: KeyAction.cascade)();
  TextColumn get sourceClientId => text().nullable()();
  TextColumn get type => text()();
  TextColumn get displayName => text()();
  TextColumn get legalName => text().nullable()();
  TextColumn get documentDigits => text().nullable()();
  TextColumn get phoneDigits => text().nullable()();
  TextColumn get whatsappDigits => text().nullable()();
  TextColumn get email => text().nullable()();
  TextColumn get addressSummary => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {quoteId};
}

@DataClassName('QuoteEventSnapshotRow')
class QuoteEventSnapshots extends Table {
  TextColumn get quoteId =>
      text().references(Quotes, #id, onDelete: KeyAction.cascade)();
  TextColumn get name => text().nullable()();
  TextColumn get type => text().nullable()();
  TextColumn get eventDate => text().nullable()();

  /// Data final do evento, em ISO (v34). Nullable: `NULL` significa evento de
  /// um único dia — o estado de todo orçamento anterior à v34. Só é preenchida
  /// quando o evento termina em dia diferente de [eventDate].
  TextColumn get eventEndDate => text().nullable()();

  TextColumn get startTime => text().nullable()();
  TextColumn get endTime => text().nullable()();
  TextColumn get venueName => text().nullable()();
  TextColumn get addressSummary => text().nullable()();
  IntColumn get guestCount => integer().nullable()();

  /// Nome do homenageado do evento (aniversariante, debutante, formando…).
  ///
  /// Deliberadamente genérico: a tabela, o modelo e a seção de UI continuam
  /// sendo "Dados do Evento". Este é o primeiro campo específico de
  /// homenageado e não fecha a porta para outros no futuro.
  /// Nullable — orçamentos anteriores à v33 e eventos sem homenageado ficam
  /// com NULL.
  TextColumn get honoreeName => text().nullable()();

  /// Forma temporal do evento ao longo dos dias que ele abrange (v36).
  /// Nullable: `NULL` = intervalo contínuo de ponta a ponta, o estado de todo
  /// orçamento anterior à v36. Veja `EventDayTimesMode.storageName`.
  TextColumn get dayTimesMode => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {quoteId};
}

/// Horário próprio de UM dia de um evento multi-dia (v36).
///
/// Tabela filha de [QuoteEventSnapshots]: só tem linhas quando o evento está em
/// `EventDayTimesMode.perDay` e o dia tem horário diferente do global. Dias sem
/// linha usam `start_time`/`end_time` do snapshot como padrão — é isso que faz
/// "o mesmo horário em todos os dias" custar ZERO linhas num congresso longo.
///
/// A chave primária é composta `(quote_id, day_date)`: dois horários para o
/// mesmo dia são impossíveis por construção, não por validação de aplicação.
@DataClassName('QuoteEventDayTimeRow')
class QuoteEventDayTimes extends Table {
  TextColumn get quoteId =>
      text().references(Quotes, #id, onDelete: KeyAction.cascade)();

  /// Dia civil coberto, em ISO (`YYYY-MM-DD`), via `CivilDateConverter`. O ISO
  /// é ordenável lexicograficamente, então a data já é a ordem canônica de
  /// exibição e nenhuma coluna de ordenação é necessária.
  TextColumn get dayDate => text()();

  /// `HH:mm`. `NULL` = herda o `start_time` global do evento.
  TextColumn get startTime => text().nullable()();

  /// `HH:mm`. `NULL` = herda o `end_time` global do evento.
  TextColumn get endTime => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {quoteId, dayDate};
}

@DataClassName('QuoteCompanySnapshotRow')
class QuoteCompanySnapshots extends Table {
  TextColumn get quoteId =>
      text().references(Quotes, #id, onDelete: KeyAction.cascade)();
  TextColumn get captureStatus => text()();
  IntColumn get capturedAt => integer()();
  TextColumn get logoReference => text().nullable()();
  TextColumn get identTradeName => text()();
  TextColumn get identLegalName => text().nullable()();
  TextColumn get identCnpjDigits => text().nullable()();
  TextColumn get identStateRegistration => text().nullable()();
  TextColumn get contactPhoneDigits => text().nullable()();
  TextColumn get contactWhatsappDigits => text().nullable()();
  TextColumn get contactEmail => text().nullable()();
  TextColumn get contactInstagram => text().nullable()();
  TextColumn get contactWebsite => text().nullable()();
  TextColumn get addrPostalCode => text().nullable()();
  TextColumn get addrStreet => text().nullable()();
  TextColumn get addrNumber => text().nullable()();
  TextColumn get addrComplement => text().nullable()();
  TextColumn get addrNeighborhood => text().nullable()();
  TextColumn get addrCity => text().nullable()();
  TextColumn get addrState => text().nullable()();
  TextColumn get repFullName => text().nullable()();
  TextColumn get repCpfDigits => text().nullable()();
  TextColumn get repRole => text().nullable()();
  TextColumn get payPixKeyType => text().nullable()();
  TextColumn get payPixKey => text().nullable()();
  TextColumn get payBeneficiaryName => text().nullable()();
  TextColumn get payPaymentTerms => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {quoteId};
}

@DataClassName('QuoteLineItemRow')
@TableIndex(
  name: 'idx_quote_lines_quote_order',
  columns: {#quoteId, #sortOrder},
)
class QuoteLineItems extends Table {
  TextColumn get id => text()();
  TextColumn get quoteId =>
      text().references(Quotes, #id, onDelete: KeyAction.cascade)();
  IntColumn get sortOrder => integer()();
  TextColumn get catalogItemId => text().nullable()();
  TextColumn get name => text()();
  TextColumn get description => text().nullable()();
  TextColumn get unit => text()();
  RealColumn get quantity => real()();
  IntColumn get unitPriceCents => integer()();
  IntColumn get lineTotalCents => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('QuoteLinePackageComponentRow')
@TableIndex(name: 'idx_quote_pkg_line', columns: {#lineItemId, #sortOrder})
class QuoteLinePackageComponents extends Table {
  TextColumn get id => text()();
  TextColumn get lineItemId =>
      text().references(QuoteLineItems, #id, onDelete: KeyAction.cascade)();
  IntColumn get sortOrder => integer()();
  TextColumn get catalogItemId => text().nullable()();
  TextColumn get name => text()();
  TextColumn get unit => text()();
  TextColumn get typeLabel => text()();
  TextColumn get categoryLabel => text()();
  RealColumn get quantityPerPackage => real()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('QuoteStatusHistoryRow')
@TableIndex(
  name: 'idx_quote_history_quote_order',
  columns: {#quoteId, #sortOrder},
)
class QuoteStatusHistory extends Table {
  TextColumn get id => text()();
  TextColumn get quoteId =>
      text().references(Quotes, #id, onDelete: KeyAction.cascade)();
  IntColumn get sortOrder => integer()();
  TextColumn get previousStatus => text().nullable()();
  TextColumn get newStatus => text()();
  IntColumn get changedAt => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('QuoteNumberSequenceRow')
class QuoteNumberSequences extends Table {
  IntColumn get year => integer()();
  IntColumn get lastSequence => integer()();

  @override
  Set<Column<Object>> get primaryKey => {year};
}

@DataClassName('AgendaBlockRow')
@TableIndex(name: 'idx_agenda_blocks_start', columns: {#start})
@TableIndex(name: 'idx_agenda_blocks_end', columns: {#end})
class AgendaBlocks extends Table {
  TextColumn get id => text()();
  TextColumn get title => text()();
  TextColumn get notes => text().nullable()();
  IntColumn get start => integer()();
  IntColumn get end => integer()();
  IntColumn get createdAt => integer()();
  IntColumn get updatedAt => integer()();

  /// Escopo do compromisso: `commercial` (OPERAÇÃO) ou `personal` (LIFE),
  /// persistido como texto. Nulo preserva o comportamento legado — itens sem
  /// valor são tratados como `commercial` pelo mapper/domínio.
  TextColumn get scope => text().withDefault(const Constant('commercial'))();

  /// Natureza do compromisso (v37): `event` = evento real (casamento, show,
  /// inauguração) que existe por si, sem orçamento; `block` = bloqueio de
  /// disponibilidade.
  ///
  /// O default `block` é deliberado: todos os registros anteriores a v37 eram
  /// semanticamente bloqueios (era a única leitura possível), então nenhuma
  /// linha muda de significado nem de cor ao migrar. Promover um registro a
  /// `event` é decisão explícita, nunca efeito colateral.
  TextColumn get kind => text().withDefault(const Constant('block'))();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('FinancialCategoryRow')
@TableIndex(name: 'idx_financial_categories_kind', columns: {#kind})
class FinancialCategories extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get kind => text()();
  BoolColumn get active => boolean()();
  IntColumn get createdAt => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('FinancialEntryRow')
@TableIndex(name: 'idx_financial_entries_date', columns: {#date})
@TableIndex(name: 'idx_financial_entries_kind', columns: {#kind})
@TableIndex(name: 'idx_financial_entries_quote_id', columns: {#quoteId})
@TableIndex(
  name: 'idx_financial_entries_invoice_id',
  columns: {#invoiceId},
  unique: true,
)
@TableIndex(
  name: 'idx_financial_entries_reverses_entry',
  columns: {#reversesEntryId},
  unique: true,
)
class FinancialEntries extends Table {
  TextColumn get id => text()();
  TextColumn get kind => text()();
  TextColumn get description => text()();
  IntColumn get amountCents => integer()();

  /// Civil date (competência), stored as an ISO `YYYY-MM-DD` string via
  /// `CivilDateConverter` — this field has no time-of-day meaning.
  TextColumn get date => text()();
  TextColumn get categoryId => text().references(
    FinancialCategories,
    #id,
    onDelete: KeyAction.restrict,
  )();
  TextColumn get status => text()();
  IntColumn get paidAt => integer().nullable()();
  TextColumn get notes => text().nullable()();

  /// Optional link to the event/quote this entry belongs to (TASK-027
  /// CP-D). Nullable — most entries (general company overhead, etc.) have
  /// no associated event. Uses `Quotes.id` as the single source of truth
  /// for events; no event data is duplicated here.
  TextColumn get quoteId =>
      text().nullable().references(Quotes, #id, onDelete: KeyAction.setNull)();

  /// Direct link to the [Invoices] row that generated this entry via the
  /// automatic Faturamento → Financeiro integration (invoice paid → income
  /// entry). Nullable — manual entries are not tied to an invoice. `quoteId`
  /// keeps event aggregation while `invoiceId` provides 1:1 invoice ↔ entry
  /// traceability, enforced unique by `idx_financial_entries_invoice_id`
  /// (1 paid invoice = 1 automatic revenue, never duplicated).
  TextColumn get invoiceId => text().nullable().references(
    Invoices,
    #id,
    onDelete: KeyAction.setNull,
  )();

  /// Optional link to the original automatic revenue entry this entry
  /// reverses (invoice estorno). The original entry is never deleted nor
  /// altered — the reversal is a compensatory `expense` entry that points
  /// back to it, preserving the full audit trail. `null` means this entry is
  /// not a reversal. `invoice_id` is intentionally NOT reused on the
  /// compensatory entry (it would violate the 1:1 `idx_financial_entries_invoice_id`);
  /// the invoice is reached transitively through the original entry.
  /// Enforced 1:1 by the unique `idx_financial_entries_reverses_entry`.
  TextColumn get reversesEntryId => text().nullable().references(
    FinancialEntries,
    #id,
    onDelete: KeyAction.setNull,
  )();
  IntColumn get createdAt => integer()();
  IntColumn get updatedAt => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Inventory categories for [Equipments] (TASK-028 CP-B).
@DataClassName('EquipmentCategoryRow')
@TableIndex(name: 'idx_equipment_categories_name', columns: {#name})
class EquipmentCategories extends Table {
  @override
  String get tableName => 'equipment_categories';

  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get description => text().nullable()();
  BoolColumn get active => boolean()();
  IntColumn get createdAt => integer()();
  IntColumn get updatedAt => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Inventory equipment / stock items (TASK-028 CP-B).
@DataClassName('EquipmentRow')
@TableIndex(name: 'idx_equipment_category_id', columns: {#categoryId})
@TableIndex(name: 'idx_equipment_status', columns: {#status})
class Equipments extends Table {
  @override
  String get tableName => 'equipment';

  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get description => text()();
  TextColumn get categoryId => text().references(
    EquipmentCategories,
    #id,
    onDelete: KeyAction.restrict,
  )();
  TextColumn get serialNumber => text().nullable()();

  /// Optional barcode code, filled by manual typing or by a physical HID
  /// reader (USB/Bluetooth) that behaves like a keyboard. `null` when the
  /// item has no barcode.
  TextColumn get barcode => text().nullable()();

  IntColumn get totalQuantity => integer()();

  /// Optional reference to the committed equipment photo stored via the local
  /// app image storage (equipment/images/...). `null` when the item has no
  /// photo. Persisted as a path reference — the bytes live on disk, not in
  /// SQLite (offline-first, consistent with Catalog items).
  TextColumn get imageReference => text().nullable()();

  /// Serialized [EquipmentStatus] name (`available`, `reserved`, …).
  TextColumn get status => text()();
  IntColumn get createdAt => integer()();
  IntColumn get updatedAt => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Planned equipment quantities attached to a quote (TASK-028 CP-D).
///
/// Does not reserve stock or mutate equipment status — reference only.
@DataClassName('QuoteEquipmentRow')
@TableIndex(name: 'idx_quote_equipment_quote_id', columns: {#quoteId})
@TableIndex(name: 'idx_quote_equipment_equipment_id', columns: {#equipmentId})
class QuoteEquipmentItems extends Table {
  @override
  String get tableName => 'quote_equipment';

  TextColumn get id => text()();
  TextColumn get quoteId =>
      text().references(Quotes, #id, onDelete: KeyAction.cascade)();
  TextColumn get equipmentId =>
      text().references(Equipments, #id, onDelete: KeyAction.restrict)();
  IntColumn get quantity => integer()();
  IntColumn get createdAt => integer()();
  IntColumn get updatedAt => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Roles for team members (TASK-029 CP-B).
@DataClassName('TeamRoleRow')
@TableIndex(name: 'idx_team_roles_name', columns: {#name})
class TeamRoles extends Table {
  @override
  String get tableName => 'team_roles';

  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get description => text().nullable()();
  BoolColumn get active => boolean()();
  IntColumn get createdAt => integer()();
  IntColumn get updatedAt => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Roster members (TASK-029 CP-B).
@DataClassName('TeamMemberRow')
@TableIndex(name: 'idx_team_members_role_id', columns: {#roleId})
@TableIndex(name: 'idx_team_members_status', columns: {#status})
class TeamMembers extends Table {
  @override
  String get tableName => 'team_members';

  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get phone => text()();
  TextColumn get email => text().nullable()();
  TextColumn get roleId => text().references(
    TeamRoles,
    #id,
    onDelete: KeyAction.restrict,
    onUpdate: KeyAction.cascade,
  )();
  TextColumn get observations => text().nullable()();
  IntColumn get dailyRate => integer()();

  /// Serialized [TeamMemberStatus] name (`active`, `unavailable`, `inactive`).
  TextColumn get status => text()();

  /// Committed photo reference (local documents path), `null` when the member
  /// has no photo — avatar with initials is shown instead.
  TextColumn get photoReference => text().nullable()();

  /// Optional payment information. Cadastral only — never linked to the
  /// Financial module.
  TextColumn get pix => text().nullable()();

  /// Name of the PIX key holder. The registered member name may differ from
  /// the person who owns the PIX key; this facilitates payment reconciliation.
  TextColumn get pixHolderName => text().nullable()();

  TextColumn get bank => text().nullable()();
  TextColumn get agency => text().nullable()();
  TextColumn get account => text().nullable()();

  /// Serialized account type (`checking`, `savings`) or `null`.
  TextColumn get accountType => text().nullable()();

  /// Serialized account holder type (`individual`, `legal`) or `null`.
  /// Independent from [accountType] — a legal entity can also hold a
  /// checking account. Cadastral only.
  TextColumn get accountHolderType => text().nullable()();

  /// Professional rating from 1 to 5, `null` when not evaluated.
  IntColumn get professionalRating => integer().nullable()();

  IntColumn get createdAt => integer()();
  IntColumn get updatedAt => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Planned team roster lines attached to a quote (TASK-029 CP-D).
///
/// Snapshots [roleId] and [dailyRate] at association time. Does not create
/// schedules, check-ins, or payroll entries.
@DataClassName('QuoteTeamMemberRow')
@TableIndex(name: 'idx_quote_team_members_quote_id', columns: {#quoteId})
@TableIndex(
  name: 'idx_quote_team_members_team_member_id',
  columns: {#teamMemberId},
)
@TableIndex(name: 'idx_quote_team_members_role_id', columns: {#roleId})
class QuoteTeamMembers extends Table {
  @override
  String get tableName => 'quote_team_members';

  TextColumn get id => text()();
  TextColumn get quoteId =>
      text().references(Quotes, #id, onDelete: KeyAction.cascade)();
  TextColumn get teamMemberId =>
      text().references(TeamMembers, #id, onDelete: KeyAction.restrict)();
  TextColumn get roleId =>
      text().references(TeamRoles, #id, onDelete: KeyAction.restrict)();
  IntColumn get dailyRate => integer()();
  TextColumn get notes => text().nullable()();
  IntColumn get createdAt => integer()();
  IntColumn get updatedAt => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Vehicle types for the logistics fleet (TASK-030 CP-B).
@DataClassName('VehicleTypeRow')
@TableIndex(name: 'idx_vehicle_types_name', columns: {#name})
class VehicleTypes extends Table {
  @override
  String get tableName => 'vehicle_types';

  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get description => text().nullable()();
  BoolColumn get active => boolean()();
  IntColumn get createdAt => integer()();
  IntColumn get updatedAt => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Fleet vehicles (TASK-030 CP-B).
@DataClassName('VehicleRow')
@TableIndex(name: 'idx_vehicles_type_id', columns: {#vehicleTypeId})
@TableIndex(name: 'idx_vehicles_status', columns: {#status})
@TableIndex(name: 'idx_vehicles_plate', columns: {#plate})
class Vehicles extends Table {
  @override
  String get tableName => 'vehicles';

  TextColumn get id => text()();
  TextColumn get plate => text()();
  TextColumn get description => text()();
  TextColumn get vehicleTypeId => text().references(
    VehicleTypes,
    #id,
    onDelete: KeyAction.restrict,
    onUpdate: KeyAction.cascade,
  )();
  RealColumn get payloadCapacityKg => real()();
  RealColumn get volumeCapacityM3 => real()();
  TextColumn get observations => text().nullable()();

  /// Serialized [VehicleStatus] name.
  TextColumn get status => text()();
  IntColumn get createdAt => integer()();
  IntColumn get updatedAt => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Planned vehicle assignments attached to a quote (TASK-030 CP-D).
@DataClassName('QuoteVehicleRow')
@TableIndex(name: 'idx_quote_vehicles_quote_id', columns: {#quoteId})
@TableIndex(name: 'idx_quote_vehicles_vehicle_id', columns: {#vehicleId})
@TableIndex(
  name: 'idx_quote_vehicles_driver_id',
  columns: {#driverTeamMemberId},
)
class QuoteVehicles extends Table {
  @override
  String get tableName => 'quote_vehicles';

  TextColumn get id => text()();
  TextColumn get quoteId =>
      text().references(Quotes, #id, onDelete: KeyAction.cascade)();
  TextColumn get vehicleId =>
      text().references(Vehicles, #id, onDelete: KeyAction.restrict)();
  TextColumn get driverTeamMemberId => text().nullable().references(
    TeamMembers,
    #id,
    onDelete: KeyAction.restrict,
  )();
  IntColumn get plannedDepartureAt => integer().nullable()();
  IntColumn get plannedReturnAt => integer().nullable()();
  IntColumn get freightCostCents => integer()();
  TextColumn get notes => text().nullable()();
  IntColumn get createdAt => integer()();
  IntColumn get updatedAt => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Contract templates (TASK-031 CP-B; MODELOS PREMIUM — category/sortOrder).
@DataClassName('ContractTemplateRow')
@TableIndex(name: 'idx_contract_templates_name', columns: {#name})
class ContractTemplates extends Table {
  @override
  String get tableName => 'contract_templates';

  TextColumn get id => text()();
  TextColumn get name => text()();

  TextColumn get description => text().nullable()();

  /// StorageKey de [ContractTemplateCategory].
  TextColumn get category => text().withDefault(const Constant('geral'))();

  /// Ordenação manual dos modelos na listagem.
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();

  BoolColumn get active => boolean()();
  IntColumn get createdAt => integer()();
  IntColumn get updatedAt => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Referências de cláusulas da biblioteca usadas por um modelo de contrato
/// (MODELOS PREMIUM). Define apenas composição/ordem/obrigatoriedade — o
/// texto jurídico vive na biblioteca.
@DataClassName('ContractTemplateClauseRow')
@TableIndex(name: 'idx_template_clauses_template_id', columns: {#templateId})
@TableIndex(
  name: 'idx_template_clauses_library_id',
  columns: {#libraryClauseId},
)
class ContractTemplateClauses extends Table {
  @override
  String get tableName => 'contract_template_clauses';

  TextColumn get id => text()();

  TextColumn get templateId => text().references(
    ContractTemplates,
    #id,
    onDelete: KeyAction.cascade,
    onUpdate: KeyAction.cascade,
  )();

  TextColumn get libraryClauseId => text().references(
    ContractClauseLibrary,
    #id,
    onDelete: KeyAction.cascade,
    onUpdate: KeyAction.cascade,
  )();

  /// Posição da cláusula no modelo (1, 2, 3…).
  IntColumn get position => integer()();

  /// Se a cláusula é obrigatória ou opcional no modelo.
  BoolColumn get isMandatory => boolean().withDefault(const Constant(true))();

  IntColumn get createdAt => integer()();
  IntColumn get updatedAt => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Contracts linked to quotes (TASK-031 CP-B).
@DataClassName('ContractRow')
@TableIndex(name: 'idx_contracts_quote_id', columns: {#quoteId})
@TableIndex(name: 'idx_contracts_template_id', columns: {#templateId})
@TableIndex(name: 'idx_contracts_status', columns: {#status})
@TableIndex(name: 'idx_contracts_number', columns: {#contractNumber})
class Contracts extends Table {
  @override
  String get tableName => 'contracts';

  TextColumn get id => text()();
  TextColumn get quoteId => text().references(
    Quotes,
    #id,
    onDelete: KeyAction.restrict,
    onUpdate: KeyAction.cascade,
  )();
  TextColumn get templateId => text().nullable().references(
    ContractTemplates,
    #id,
    onDelete: KeyAction.setNull,
    onUpdate: KeyAction.cascade,
  )();
  TextColumn get contractNumber => text()();

  /// Serialized [ContractStatus] name.
  TextColumn get status => text()();
  IntColumn get generatedAt => integer().nullable()();
  IntColumn get sentAt => integer().nullable()();
  IntColumn get signedAt => integer().nullable()();
  IntColumn get expiresAt => integer().nullable()();
  TextColumn get filePath => text().nullable()();
  TextColumn get notes => text()();
  IntColumn get createdAt => integer()();
  IntColumn get updatedAt => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Invoices linked to quotes (TASK-032 CP-B).
@DataClassName('InvoiceRow')
@TableIndex(name: 'idx_invoices_quote_id', columns: {#quoteId})
@TableIndex(name: 'idx_invoices_status', columns: {#status})
@TableIndex(name: 'idx_invoices_number', columns: {#invoiceNumber})
class Invoices extends Table {
  @override
  String get tableName => 'invoices';

  TextColumn get id => text()();
  TextColumn get quoteId => text().references(
    Quotes,
    #id,
    onDelete: KeyAction.restrict,
    onUpdate: KeyAction.cascade,
  )();
  TextColumn get invoiceNumber => text()();

  /// Serialized [InvoiceType] name.
  TextColumn get type => text()();

  /// Serialized [InvoiceStatus] name.
  TextColumn get status => text()();
  IntColumn get issueDate => integer().nullable()();
  IntColumn get dueDate => integer().nullable()();
  IntColumn get paidAt => integer().nullable()();

  /// When the paid invoice was reversed (estorno), as UTC millis. Null until
  /// the `paid → reversed` transition happens. Kept separate from [paidAt]:
  /// `paidAt` preserves when the money was actually received, while
  /// `reversedAt` records when that payment was reverted (audit trail).
  IntColumn get reversedAt => integer().nullable()();
  IntColumn get subtotalCents => integer()();
  IntColumn get taxCents => integer()();
  IntColumn get discountCents => integer()();
  IntColumn get totalCents => integer()();
  TextColumn get notes => text()();
  IntColumn get createdAt => integer()();
  IntColumn get updatedAt => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Invoice line items (TASK-032 CP-B).
@DataClassName('InvoiceItemRow')
@TableIndex(name: 'idx_invoice_items_invoice_id', columns: {#invoiceId})
class InvoiceItems extends Table {
  @override
  String get tableName => 'invoice_items';

  TextColumn get id => text()();
  TextColumn get invoiceId => text().references(
    Invoices,
    #id,
    onDelete: KeyAction.cascade,
    onUpdate: KeyAction.cascade,
  )();
  TextColumn get description => text()();
  RealColumn get quantity => real()();
  IntColumn get unitPriceCents => integer()();
  IntColumn get totalPriceCents => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Monotonic per-year high-watermark for automatic invoice numbering.
///
/// Holds the largest `INV-YEAR-####` sequence already reserved for [year].
/// It survives invoice deletion on purpose: a number that was ever used is
/// never reused, so the "next available" is (persisted lastSequence + 1) —
/// even when the highest invoice row has since been removed.
@DataClassName('InvoiceNumberSequenceRow')
class InvoiceNumberSequences extends Table {
  @override
  String get tableName => 'invoice_number_sequences';

  IntColumn get year => integer()();
  IntColumn get lastSequence => integer()();

  @override
  Set<Column<Object>> get primaryKey => {year};
}

/// User feedback collected from the UI (LOTE 6), e.g. about the quotes
/// search/filter experience. Kept local so it can be reviewed later.
@DataClassName('UserFeedbackRow')
@TableIndex(name: 'idx_user_feedbacks_created_at', columns: {#createdAt})
class UserFeedbacks extends Table {
  @override
  String get tableName => 'user_feedbacks';

  TextColumn get id => text()();

  /// A stable key identifying what the feedback is about, e.g. 'quotes_search'.
  TextColumn get contextKey => text()();

  /// 'positive' or 'negative'.
  TextColumn get reaction => text()();
  TextColumn get comment => text().nullable()();
  IntColumn get createdAt => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Notas rápidas vinculadas a um compromisso da Agenda (PLAY 024 §4/§5).
///
/// São lembretes operacionais ("abastecer", "comprar gelo", "buscar Ana"…)
/// associados ao `id` estável de um [AgendaOccupancy] (`quote-*`, `block-*`
/// ou `demo-ref-*`). NÃO criam evento; aparecem apenas no painel de detalhes
/// do compromisso. Podem ser marcadas como concluídas.
@DataClassName('AgendaQuickNoteRow')
@TableIndex(name: 'idx_agenda_quick_notes_occupancy', columns: {#occupancyId})
class AgendaQuickNotes extends Table {
  @override
  String get tableName => 'agenda_quick_notes';

  TextColumn get id => text()();

  /// Dia civil (ISO `YYYY-MM-DD`) ao qual a nota pertence — sempre presente,
  /// permite notas criadas pela IA sem compromisso explícito (§5). Default
  /// vazio apenas para permitir o `addColumn` na migração v14→v15 (dados
  /// dessa versão são só de desenvolvimento).
  TextColumn get dayKey => text().withDefault(const Constant(''))();

  /// `AgendaOccupancy.id` estável DO compromisso ao qual a nota pertence,
  /// quando criada a partir do painel de detalhes (§4). Opcional: uma nota
  /// pode pertencer apenas ao dia.
  TextColumn get occupancyId => text().nullable()();

  /// Conteúdo da nota rápida ("abastecer", "comprar gelo"…). Não pode
  /// chamar-se `text` (entra em conflito com o construtor `Table.text`).
  TextColumn get noteText => text()();
  BoolColumn get done => boolean()();
  IntColumn get createdAt => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Registro persistente de uma alteração feita em um orçamento APÓS a
/// aprovação (FASE 3 — Orçamentos, Etapa 1).
///
/// Fundação de dados apenas: a tabela existe e é persistida pelo DAO/repository,
/// mas NENHUM fluxo de UI escreve nela ainda. Cada linha descreve uma mudança
/// individual (item adicionado/removido, quantidade/preço alterados, desconto,
/// condições comerciais, observações…) com valores antes/depois, para suportar
/// futuramente o bloco "Alterações desde a aprovação" e o fluxo "Revisar
/// alterações".
@DataClassName('QuoteRevisionChangeRow')
@TableIndex(
  name: 'idx_quote_revision_changes_quote_order',
  columns: {#quoteId, #sortOrder},
)
class QuoteRevisionChanges extends Table {
  TextColumn get id => text()();
  TextColumn get quoteId =>
      text().references(Quotes, #id, onDelete: KeyAction.cascade)();

  /// Ordena as alterações dentro de um orçamento (0, 1, 2…).
  IntColumn get sortOrder => integer()();

  /// Tipo canônico da alteração (ex.: `item_quantity_changed`,
  /// `discount_changed`). Persistido como texto; veja
  /// `QuoteRevisionChangeKind.storageName`.
  TextColumn get kind => text()();

  /// Descrição legível e auto-explicativa ("Quantidade de Caixa de som
  /// alterada de 1 para 2") para exibição sem lógica extra.
  TextColumn get description => text()();

  /// Nome do campo afetado quando a alteração é atômica (ex.: `quantity`,
  /// `unit_price_cents`, `discount_cents`, `payment_terms`).
  TextColumn get fieldName => text().nullable()();

  /// Valor anterior serializado (para diffs), quando aplicável.
  TextColumn get beforeValue => text().nullable()();

  /// Valor novo serializado (para diffs), quando aplicável.
  TextColumn get afterValue => text().nullable()();

  /// Quando a alteração foi registrada.
  IntColumn get changedAt => integer()();

  /// Se a alteração já foi revisada/aprovada pelo fluxo pós-aprovação.
  /// Default false — nenhum fluxo ativo na Etapa 1.
  BoolColumn get reviewed => boolean().withDefault(const Constant(false))();

  /// Quando a alteração foi revisada, se já tiver sido.
  IntColumn get reviewedAt => integer().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Cláusula padrão reutilizável da BIBLIOTECA DE CLÁUSULAS (CONTRATOS FASE 2).
///
/// A biblioteca é a fonte de cláusulas padrão. Quando uma cláusula da
/// biblioteca é aplicada a um contrato, o contrato recebe uma CÓPIA em
/// [ContractClauses] — alterações futuras na biblioteca NÃO alteram contratos
/// já gerados.
@DataClassName('ContractClauseLibraryRow')
class ContractClauseLibrary extends Table {
  @override
  String get tableName => 'contract_clause_library';

  TextColumn get id => text()();

  /// Título curto da cláusula (ex.: "Objeto do contrato").
  TextColumn get title => text()();

  /// Resumo/descrição curta exibida na lista da biblioteca (opcional).
  TextColumn get summary => text().nullable()();

  /// Conteúdo integral do texto jurídico da cláusula.
  TextColumn get content => text()();

  /// Aplicabilidade/categoria (storageKey de [ContractClauseApplicability]).
  TextColumn get applicability => text().withDefault(const Constant('todos'))();

  /// Se a cláusula está disponível para novos contratos (ativa/inativa).
  BoolColumn get active => boolean().withDefault(const Constant(true))();

  /// Ordenação manual na biblioteca (0, 1, 2…).
  IntColumn get position => integer()();

  IntColumn get createdAt => integer()();
  IntColumn get updatedAt => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Cláusula de UM contrato específico (CONTRATOS FASE 2).
///
/// Regra fundamental: o conteúdo é sempre uma CÓPIA própria do contrato.
/// Quando criada a partir da biblioteca, `sourceLibraryId` rastreia a origem,
/// mas o texto fica duplicado aqui — alterações na biblioteca nunca propagam
/// para contratos já emitidos. [ContractClauses.editedFromLibrary] sinaliza
/// quando o usuário editou o texto após a cópia.
@DataClassName('ContractClauseRow')
@TableIndex(
  name: 'idx_contract_clauses_contract_order',
  columns: {#contractId, #position},
)
class ContractClauses extends Table {
  @override
  String get tableName => 'contract_clauses';

  TextColumn get id => text()();

  TextColumn get contractId => text().references(
    Contracts,
    #id,
    onDelete: KeyAction.cascade,
    onUpdate: KeyAction.cascade,
  )();

  /// Origem na biblioteca, quando aplicada a partir dela (nullable).
  TextColumn get sourceLibraryId => text().nullable().references(
    ContractClauseLibrary,
    #id,
    onDelete: KeyAction.setNull,
    onUpdate: KeyAction.cascade,
  )();

  /// Posição da cláusula no contrato (1, 2, 3…).
  IntColumn get position => integer()();

  TextColumn get title => text()();
  TextColumn get content => text()();

  /// `true` quando o texto foi editado manualmente após copiado da biblioteca.
  BoolColumn get editedFromLibrary =>
      boolean().withDefault(const Constant(false))();

  IntColumn get createdAt => integer()();
  IntColumn get updatedAt => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// SNAPSHOT DE EVENTO DO CONTRATO — fotografia congelada dos dados do evento
/// no momento da criação do contrato (1:1 com o contrato).
///
/// O orçamento continua sendo a fonte de verdade do evento; o contrato, porém,
/// não pode mudar depois de enviado/assinado. Este snapshot é gravado UMA vez,
/// na criação do contrato, e nunca é atualizado — correções posteriores no
/// orçamento não o alcançam.
///
/// Escopo deliberadamente restrito aos dados do evento. Dados comerciais
/// (itens, valores, condições de pagamento) permanecem fora deste snapshot e
/// continuam vindo do orçamento.
@DataClassName('ContractEventSnapshotRow')
class ContractEventSnapshots extends Table {
  @override
  String get tableName => 'contract_event_snapshots';

  /// Contrato dono do snapshot. Chave primária: a relação é 1:1.
  TextColumn get contractId => text().references(
    Contracts,
    #id,
    onDelete: KeyAction.cascade,
    onUpdate: KeyAction.cascade,
  )();

  TextColumn get name => text().nullable()();
  TextColumn get type => text().nullable()();

  /// Data do evento em ISO (mesma convenção de `quote_event_snapshots`).
  TextColumn get eventDate => text().nullable()();

  /// Data final do evento em ISO (v34). `NULL` significa evento de um único
  /// dia — o estado de toda fotografia congelada antes da v34, que permanece
  /// intocada: não há backfill retroativo, pois o segundo dia não era
  /// conhecido no instante do congelamento.
  TextColumn get eventEndDate => text().nullable()();

  TextColumn get startTime => text().nullable()();
  TextColumn get endTime => text().nullable()();
  TextColumn get venueName => text().nullable()();
  TextColumn get addressSummary => text().nullable()();
  IntColumn get guestCount => integer().nullable()();

  /// Nome do homenageado congelado na criação do contrato.
  TextColumn get honoreeName => text().nullable()();

  /// Forma temporal congelada do evento (v36). Nullable: `NULL` = intervalo
  /// contínuo — o estado de toda fotografia tirada antes da v36, que permanece
  /// intocada. Veja `EventDayTimesMode.storageName`.
  TextColumn get dayTimesMode => text().nullable()();

  /// Quando esta fotografia foi tirada. No backfill da v33 usa o
  /// `generated_at` do contrato (fallback `created_at`) — nunca "agora",
  /// para não mentir sobre a data do congelamento.
  IntColumn get frozenAt => integer()();

  @override
  Set<Column<Object>> get primaryKey => {contractId};
}

/// Horário próprio de UM dia na fotografia CONGELADA do evento (v36).
///
/// Espelho de [QuoteEventDayTimes] no lado do contrato: a fotografia é imutável
/// e não pode depender do orçamento vivo para descrever o horário de cada dia.
/// Mesma chave primária composta `(contract_id, day_date)` e mesma regra de
/// herança do par global do snapshot.
@DataClassName('ContractEventDayTimeRow')
class ContractEventDayTimes extends Table {
  TextColumn get contractId => text().references(
    Contracts,
    #id,
    onDelete: KeyAction.cascade,
    onUpdate: KeyAction.cascade,
  )();

  /// Dia civil coberto, em ISO (`YYYY-MM-DD`), via `CivilDateConverter`.
  TextColumn get dayDate => text()();

  /// `HH:mm`. `NULL` = herda o `start_time` congelado do evento.
  TextColumn get startTime => text().nullable()();

  /// `HH:mm`. `NULL` = herda o `end_time` congelado do evento.
  TextColumn get endTime => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {contractId, dayDate};
}

/// LOTE OPERACIONAL (FASE 3B) — raiz do lote operacional.
///
/// Um lote é uma fotografia operacional de um orçamento aprovado: referencia
/// o [Quotes] de origem (RESTRICT) e snapshot os campos de cabeçalho no
/// momento da criação. O orçamento continua sendo a fonte de verdade; o lote
/// nunca muta o orçamento.
@DataClassName('OperationalLotRow')
@TableIndex(name: 'idx_operational_lots_quote_id', columns: {#quoteId})
@TableIndex(
  name: 'idx_operational_lots_number',
  columns: {#number},
  unique: true,
)
@TableIndex(name: 'idx_operational_lots_status', columns: {#status})
@TableIndex(name: 'idx_operational_lots_created_at', columns: {#createdAt})
class OperationalLots extends Table {
  @override
  String get tableName => 'operational_lots';

  TextColumn get id => text()();

  /// Quote that originated the lot. RESTRICT on delete — a lot pins its quote.
  TextColumn get quoteId =>
      text().references(Quotes, #id, onDelete: KeyAction.restrict)();

  /// Sequential number in the `LOT-YYYY-NNNN` shape. UNIQUE enforced by index.
  TextColumn get number => text()();

  /// Serialized [OperationalLotStatus] name (`planned`, `preparing`, …).
  TextColumn get status => text()();

  /// Header snapshots copied from the quote at creation time.
  TextColumn get eventName => text().nullable()();
  TextColumn get clientName => text().nullable()();
  IntColumn get eventDate => integer().nullable()();

  /// Data civil em que o evento TERMINA (v35, aditiva e nullable). Nula em
  /// todo lote anterior à v35 e em todo evento de um dia — nesse caso a
  /// exibição continua mostrando uma única data. Mesma convenção de
  /// [eventDate]: UTC millis, via `TimestampConverter`.
  IntColumn get eventEndDate => integer().nullable()();
  TextColumn get venueName => text().nullable()();

  /// Team member responsible for the operation. SET NULL on delete.
  TextColumn get responsibleTeamMemberId => text().nullable().references(
    TeamMembers,
    #id,
    onDelete: KeyAction.setNull,
  )();

  TextColumn get notes => text().nullable()();
  IntColumn get createdAt => integer()();
  IntColumn get updatedAt => integer()();
  IntColumn get finalizedAt => integer().nullable()();
  IntColumn get cancelledAt => integer().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// LOTE OPERACIONAL — linha de equipamento do lote.
///
/// Referencia o [Equipments] do estoque (RESTRICT — sem duplicação de
/// inventário) e snapshot o nome + quantidade planejada no momento da criação.
/// As quantidades operacionais (separação/check/saída/retorno) são preenchidas
/// pela equipe e nunca mutam o registro de estoque.
@DataClassName('LotEquipmentItemRow')
@TableIndex(name: 'idx_lot_equipment_items_lot_id', columns: {#lotId})
@TableIndex(
  name: 'idx_lot_equipment_items_equipment_id',
  columns: {#equipmentId},
)
class LotEquipmentItems extends Table {
  @override
  String get tableName => 'lot_equipment_items';

  TextColumn get id => text()();
  TextColumn get lotId =>
      text().references(OperationalLots, #id, onDelete: KeyAction.cascade)();
  TextColumn get equipmentId =>
      text().references(Equipments, #id, onDelete: KeyAction.restrict)();

  /// Snapshot of the equipment name at lot creation time.
  TextColumn get equipmentName => text()();

  /// Planned quantity copied from the quote at creation time (frozen).
  IntColumn get plannedQuantity => integer()();

  /// Operational quantities tracked by the team during the flow.
  IntColumn get separatedQuantity => integer().withDefault(const Constant(0))();
  IntColumn get checkedQuantity => integer().withDefault(const Constant(0))();
  IntColumn get departureQuantity => integer().withDefault(const Constant(0))();
  IntColumn get returnQuantity => integer().withDefault(const Constant(0))();

  TextColumn get observation => text().nullable()();
  IntColumn get createdAt => integer()();
  IntColumn get updatedAt => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// LOTE OPERACIONAL — colaborador escalado no lote.
///
/// Referencia o [TeamMembers] (fonte principal do cadastro) e o [TeamRoles],
/// ambos RESTRICT, e snapshot os dados operacionais relevantes no momento da
/// criação (nome, função, diária e avaliação) para preservar a fotografia
/// operacional mesmo que o cadastro mude depois.
@DataClassName('LotTeamMemberRow')
@TableIndex(name: 'idx_lot_team_members_lot_id', columns: {#lotId})
@TableIndex(
  name: 'idx_lot_team_members_team_member_id',
  columns: {#teamMemberId},
)
@TableIndex(name: 'idx_lot_team_members_role_id', columns: {#roleId})
class LotTeamMembers extends Table {
  @override
  String get tableName => 'lot_team_members';

  TextColumn get id => text()();
  TextColumn get lotId =>
      text().references(OperationalLots, #id, onDelete: KeyAction.cascade)();
  TextColumn get teamMemberId =>
      text().references(TeamMembers, #id, onDelete: KeyAction.restrict)();
  TextColumn get roleId =>
      text().references(TeamRoles, #id, onDelete: KeyAction.restrict)();

  /// Operational snapshots at lot creation time.
  TextColumn get name => text()();
  TextColumn get roleName => text()();
  IntColumn get dailyRate => integer()();

  /// Snapshot of the professional rating (1–5), `null` when not evaluated.
  IntColumn get professionalRating => integer().nullable()();

  /// Marks the member responsible for the operation (display in the lot).
  BoolColumn get isResponsible =>
      boolean().withDefault(const Constant(false))();

  IntColumn get createdAt => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// LOTE OPERACIONAL — veículo alocado no lote.
///
/// Referencia o [Vehicles] (RESTRICT — sem segundo registro de frota) e
/// snapshot a placa. Janela planejada e motorista são copiados do
/// `quote_vehicles` no momento da criação. Saídas/retornos reais são
/// registrados via [LotMovements] apontando para esta linha.
@DataClassName('LotVehicleRow')
@TableIndex(name: 'idx_lot_vehicles_lot_id', columns: {#lotId})
@TableIndex(name: 'idx_lot_vehicles_vehicle_id', columns: {#vehicleId})
@TableIndex(name: 'idx_lot_vehicles_driver_id', columns: {#driverTeamMemberId})
class LotVehicles extends Table {
  @override
  String get tableName => 'lot_vehicles';

  TextColumn get id => text()();
  TextColumn get lotId =>
      text().references(OperationalLots, #id, onDelete: KeyAction.cascade)();
  TextColumn get vehicleId =>
      text().references(Vehicles, #id, onDelete: KeyAction.restrict)();

  /// Plate snapshot at lot creation time.
  TextColumn get plate => text()();

  /// Optional driver. SET NULL on delete.
  TextColumn get driverTeamMemberId => text().nullable().references(
    TeamMembers,
    #id,
    onDelete: KeyAction.setNull,
  )();

  /// Planned window copied from `quote_vehicles` at lot creation time.
  IntColumn get plannedDepartureAt => integer().nullable()();
  IntColumn get plannedReturnAt => integer().nullable()();

  TextColumn get notes => text().nullable()();
  IntColumn get createdAt => integer()();
  IntColumn get updatedAt => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// LOTE OPERACIONAL — item de checklist do lote.
///
/// Checklist híbrido: itens são gerados a partir do perfil do orçamento e
/// podem ser editados/adicionados manualmente. Vinculado ao lote (CASCADE).
@DataClassName('LotChecklistItemRow')
@TableIndex(
  name: 'idx_lot_checklist_items_lot_order',
  columns: {#lotId, #sortOrder},
)
class LotChecklistItems extends Table {
  @override
  String get tableName => 'lot_checklist_items';

  TextColumn get id => text()();
  TextColumn get lotId =>
      text().references(OperationalLots, #id, onDelete: KeyAction.cascade)();
  TextColumn get title => text()();

  /// Serialized [LotChecklistCategory] name.
  TextColumn get category => text()();

  /// Manual ordering inside the lot checklist.
  IntColumn get sortOrder => integer()();

  BoolColumn get isDone => boolean().withDefault(const Constant(false))();
  IntColumn get completedAt => integer().nullable()();
  IntColumn get createdAt => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// LOTE OPERACIONAL — evento auditável de saída/retorno.
///
/// Um lote pode possuir múltiplos veículos; cada movimento identifica qual
/// [LotVehicles] o realizou (`lotVehicleId`, SET NULL quando aplicável).
/// Registra também o tipo, momento, responsável e notas.
@DataClassName('LotMovementRow')
@TableIndex(
  name: 'idx_lot_movements_lot_occurred',
  columns: {#lotId, #occurredAt},
)
@TableIndex(name: 'idx_lot_movements_vehicle_id', columns: {#lotVehicleId})
class LotMovements extends Table {
  @override
  String get tableName => 'lot_movements';

  TextColumn get id => text()();
  TextColumn get lotId =>
      text().references(OperationalLots, #id, onDelete: KeyAction.cascade)();

  /// The vehicle that performed the movement. SET NULL when the vehicle line
  /// is removed. `null` for lots without vehicles.
  TextColumn get lotVehicleId => text().nullable().references(
    LotVehicles,
    #id,
    onDelete: KeyAction.setNull,
  )();

  /// Serialized [LotMovementKind] name (`departure`, `arrival`, `returning`).
  TextColumn get kind => text()();
  IntColumn get occurredAt => integer()();

  /// Responsible for the movement. SET NULL on delete.
  TextColumn get responsibleTeamMemberId => text().nullable().references(
    TeamMembers,
    #id,
    onDelete: KeyAction.setNull,
  )();

  TextColumn get notes => text().nullable()();
  IntColumn get createdAt => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// LOGÍSTICA + CHECKPOINT (FASE 3F) — checkpoint operacional registrado no
/// ciclo logístico do lote.
///
/// Cada checkpoint representa uma etapa do ciclo
/// (separação → conferência → carregamento → em trânsito → entrega →
/// checkpoint → retorno → devolução → finalização) com data/hora, responsável,
/// status de conclusão, observação e, quando aplicável, a quantidade conferida.
///
/// O status persistente do lote (`OperationalLots.status`) é preservado da
/// UI homologada da FASE 3E; este conceito é um evento operacional
/// complementar (a "situação logística atual" é derivada dos checkpoints).
///
/// Evoluções futuras (assinatura, fotos, evidências, barcode, localização,
/// ocorrências) entram como colunas nullable em uma migration posterior.
@DataClassName('LotCheckpointRow')
@TableIndex(
  name: 'idx_lot_checkpoints_lot_occurred',
  columns: {#lotId, #occurredAt},
)
@TableIndex(name: 'idx_lot_checkpoints_lot_type', columns: {#lotId, #type})
class LotCheckpoints extends Table {
  @override
  String get tableName => 'lot_checkpoints';

  TextColumn get id => text()();
  TextColumn get lotId =>
      text().references(OperationalLots, #id, onDelete: KeyAction.cascade)();

  /// Serialized [LotCheckpointType] name — the logistics step of the cycle.
  TextColumn get type => text()();

  /// Serialized [LotCheckpointStatus] name (`pending`, `completed`).
  TextColumn get status => text()();
  IntColumn get occurredAt => integer()();

  /// Responsible for the checkpoint. SET NULL on delete.
  TextColumn get responsibleTeamMemberId => text().nullable().references(
    TeamMembers,
    #id,
    onDelete: KeyAction.setNull,
  )();

  TextColumn get observation => text().nullable()();

  /// Quantity checked at this checkpoint when applicable (conference steps).
  IntColumn get quantityChecked => integer().nullable()();
  IntColumn get createdAt => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// LOGÍSTICA + CHECKPOINT (FASE 3F) — histórico/auditoria das mudanças de
/// status do lote.
///
/// Registra status anterior → novo status, data/hora, responsável e observação
/// a cada transição persistida por [OperationalLotService.transition].
/// Soluciona "o que aconteceu com este lote e quando?" sem soluções frágeis
/// baseadas em texto.
@DataClassName('LotStatusHistoryRow')
@TableIndex(
  name: 'idx_lot_status_history_lot_changed',
  columns: {#lotId, #changedAt},
)
class LotStatusHistory extends Table {
  @override
  String get tableName => 'lot_status_history';

  TextColumn get id => text()();
  TextColumn get lotId =>
      text().references(OperationalLots, #id, onDelete: KeyAction.cascade)();

  /// Serialized [OperationalLotStatus] name of the previous status.
  TextColumn get fromStatus => text()();

  /// Serialized [OperationalLotStatus] name of the new status.
  TextColumn get toStatus => text()();
  IntColumn get changedAt => integer()();

  /// Responsible for the transition. SET NULL on delete.
  TextColumn get responsibleTeamMemberId => text().nullable().references(
    TeamMembers,
    #id,
    onDelete: KeyAction.setNull,
  )();

  TextColumn get observation => text().nullable()();
  IntColumn get createdAt => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// WHATSAPP MVP (FASE LOTE BETA — D1) — registro local de interações
/// WhatsApp processadas pelo OPPER PRO.
///
/// Cada mensagem recebida e cada resposta enviada ficam registradas no SQLite
/// local (nunca apenas no relé Supabase), permitindo posteriormente histórico,
/// contexto, auditoria e a evolução para a memória operacional do DJ PRO AI.
/// `wamid` é único: a idempotência local reforça a deduplicação do bridge.
@DataClassName('WhatsAppInteractionRow')
@TableIndex(name: 'idx_whatsapp_interactions_wamid', columns: {#wamid})
@TableIndex(name: 'idx_whatsapp_interactions_created_at', columns: {#createdAt})
class WhatsAppInteractions extends Table {
  @override
  String get tableName => 'whatsapp_interactions';

  TextColumn get id => text()();

  /// Meta message id — chave de idempotência local (única).
  TextColumn get wamid => text().unique()();

  /// `inbound` | `outbound`.
  TextColumn get direction => text()();

  /// Telefone do contato normalizado (somente dígitos).
  TextColumn get contactIdentifier => text()();

  /// `text` | `button` | ...
  TextColumn get messageType => text().withDefault(const Constant('text'))();

  /// Conteúdo da mensagem (null quando não suportado).
  TextColumn get content => text().nullable()();

  /// `received` | `processed` | `replied` | `failed`.
  TextColumn get status => text()();

  /// Cliente resolvido pelo resolvedor determinístico (quando identificado).
  TextColumn get resolvedClientId => text().nullable()();

  /// Orçamento resolvido (quando há contexto suficiente).
  TextColumn get resolvedQuoteId => text().nullable()();

  /// Texto da resposta enviada (quando houve reply).
  TextColumn get replyContent => text().nullable()();

  /// Código de erro estruturado (quando o processamento falhou).
  TextColumn get errorCode => text().nullable()();

  IntColumn get createdAt => integer()();
  IntColumn get updatedAt => integer()();

  /// Momento em que o processamento determinístico terminou.
  IntColumn get processedAt => integer().nullable()();

  /// Momento em que a resposta foi confirmada como enviada pela Meta.
  IntColumn get sentAt => integer().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// RECIBOS DO FINANCEIRO (v38) — documento de pagamento emitido a partir de
/// um lançamento de RECEITA já confirmado.
///
/// Duas invariantes deliberadas:
/// * o recibo NUNCA altera o lançamento (`financial_entries` é somente
///   leitura aqui); o vínculo `entryId` é `RESTRICT`, então um lançamento com
///   recibo emitido não pode ser apagado por acidente;
/// * o documento é um **snapshot**: nome do pagador, prestador e descrição do
///   serviço são congelados no ato da emissão, para que a reimpressão anos
///   depois mostre exatamente o que foi entregue — nunca dados atuais.
///
/// `number` é único (`REC-YYYY-####`) e vem de uma sequência monotônica por
/// ano ([FinancialReceiptNumberSequences]); um número reservado nunca é
/// reaproveitado, mesmo que o recibo seja cancelado.
@DataClassName('FinancialReceiptRow')
@TableIndex(name: 'idx_financial_receipts_number', columns: {#number}, unique: true)
@TableIndex(name: 'idx_financial_receipts_entry_id', columns: {#entryId})
@TableIndex(name: 'idx_financial_receipts_issued_at', columns: {#issuedAt})
class FinancialReceipts extends Table {
  TextColumn get id => text()();

  /// Lançamento de receita que originou o recibo. `RESTRICT`: um recibo
  /// emitido é histórico e não desaparece junto com o lançamento.
  TextColumn get entryId => text().references(
    FinancialEntries,
    #id,
    onDelete: KeyAction.restrict,
  )();

  /// Número único do documento (`REC-2026-0001`).
  TextColumn get number => text()();
  IntColumn get year => integer()();
  IntColumn get sequence => integer()();

  /// `issued` | `cancelled` (serialized [FinancialReceiptStatus]).
  TextColumn get status => text()();

  /// Quantidade de emissões (1 = primeira via; 2+ = segunda via em diante).
  /// O histórico completo de cada emissão vive em
  /// [FinancialReceiptIssues].
  IntColumn get copyCount => integer().withDefault(const Constant(1))();

  /// Valor efetivamente recebido NESTE recibo (nunca a receita prevista).
  IntColumn get receivedAmountCents => integer()();

  /// Valor total do lançamento no momento da emissão (referência para o
  /// cálculo de saldo; congelado para não mudar com edições posteriores).
  IntColumn get entryAmountCents => integer()();

  /// Saldo restante após este recebimento. `0` significa quitação integral.
  IntColumn get remainingAmountCents => integer()();

  /// Forma de pagamento informada na emissão (serialized
  /// [FinancialReceiptPaymentMethod]). Nulo = não informada, nunca inventada.
  TextColumn get paymentMethod => text().nullable()();

  // --- Snapshot do prestador (company profile no ato da emissão) ----------
  TextColumn get providerName => text()();
  TextColumn get providerLegalName => text().nullable()();
  TextColumn get providerDocument => text().nullable()();
  TextColumn get providerAddress => text().nullable()();
  TextColumn get providerPhone => text().nullable()();
  TextColumn get providerEmail => text().nullable()();

  // --- Snapshot do pagador -------------------------------------------------
  TextColumn get payerName => text()();
  TextColumn get payerDocument => text().nullable()();

  // --- Snapshot do serviço/evento -----------------------------------------
  TextColumn get serviceDescription => text()();
  TextColumn get quoteNumber => text().nullable()();
  TextColumn get eventName => text().nullable()();

  /// Data civil do evento (ISO `YYYY-MM-DD`), quando houver.
  TextColumn get eventDate => text().nullable()();

  /// Local de emissão (ex.: `São Paulo/SP`), quando informado.
  TextColumn get issuedPlace => text().nullable()();

  /// Instante da PRIMEIRA emissão (UTC millis).
  IntColumn get issuedAt => integer()();

  /// Data civil da primeira emissão (ISO `YYYY-MM-DD`).
  TextColumn get issuedDate => text()();

  /// Instante da emissão mais recente (UTC millis).
  IntColumn get lastIssuedAt => integer()();

  IntColumn get cancelledAt => integer().nullable()();
  TextColumn get cancelReason => text().nullable()();

  IntColumn get createdAt => integer()();
  IntColumn get updatedAt => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Histórico de emissões de um recibo (v38): uma linha por via emitida.
///
/// A primeira via é a linha `copyNumber == 1`, criada atomicamente com o
/// próprio recibo. Cada segunda via acrescenta uma linha — o documento
/// continua sendo UM só, com o mesmo número, preservando a rastreabilidade
/// exigida pelo Financeiro.
@DataClassName('FinancialReceiptIssueRow')
@TableIndex(
  name: 'idx_financial_receipt_issues_copy',
  columns: {#receiptId, #copyNumber},
  unique: true,
)
class FinancialReceiptIssues extends Table {
  TextColumn get id => text()();
  TextColumn get receiptId => text().references(
    FinancialReceipts,
    #id,
    onDelete: KeyAction.cascade,
  )();

  /// 1 = primeira via; 2 = segunda via; 3 = terceira via…
  IntColumn get copyNumber => integer()();

  IntColumn get issuedAt => integer()();
  TextColumn get issuedDate => text()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Sequência monotônica anual dos recibos (v38) — mesmo padrão durável de
/// `invoice_number_sequences`: só avança, nunca regride, nunca reaproveita.
@DataClassName('FinancialReceiptNumberSequenceRow')
class FinancialReceiptNumberSequences extends Table {
  IntColumn get year => integer()();
  IntColumn get lastSequence => integer()();

  @override
  Set<Column<Object>> get primaryKey => {year};
}
