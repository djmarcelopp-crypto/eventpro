// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'legacy_app_database_v17.dart';

// ignore_for_file: type=lint
class $LegacyQuotesTable extends LegacyQuotes
    with TableInfo<$LegacyQuotesTable, LegacyQuoteRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $LegacyQuotesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _numberMeta = const VerificationMeta('number');
  @override
  late final GeneratedColumn<String> number = GeneratedColumn<String>(
    'number',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
    'status',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _subtotalCentsMeta = const VerificationMeta(
    'subtotalCents',
  );
  @override
  late final GeneratedColumn<int> subtotalCents = GeneratedColumn<int>(
    'subtotal_cents',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _discountCentsMeta = const VerificationMeta(
    'discountCents',
  );
  @override
  late final GeneratedColumn<int> discountCents = GeneratedColumn<int>(
    'discount_cents',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _freightCentsMeta = const VerificationMeta(
    'freightCents',
  );
  @override
  late final GeneratedColumn<int> freightCents = GeneratedColumn<int>(
    'freight_cents',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _totalCentsMeta = const VerificationMeta(
    'totalCents',
  );
  @override
  late final GeneratedColumn<int> totalCents = GeneratedColumn<int>(
    'total_cents',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _validUntilMeta = const VerificationMeta(
    'validUntil',
  );
  @override
  late final GeneratedColumn<String> validUntil = GeneratedColumn<String>(
    'valid_until',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _notesMeta = const VerificationMeta('notes');
  @override
  late final GeneratedColumn<String> notes = GeneratedColumn<String>(
    'notes',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _internalNotesMeta = const VerificationMeta(
    'internalNotes',
  );
  @override
  late final GeneratedColumn<String> internalNotes = GeneratedColumn<String>(
    'internal_notes',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _revisionMeta = const VerificationMeta(
    'revision',
  );
  @override
  late final GeneratedColumn<int> revision = GeneratedColumn<int>(
    'revision',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(1),
  );
  static const VerificationMeta _responsibleNameMeta = const VerificationMeta(
    'responsibleName',
  );
  @override
  late final GeneratedColumn<String> responsibleName = GeneratedColumn<String>(
    'responsible_name',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _paymentTermsMeta = const VerificationMeta(
    'paymentTerms',
  );
  @override
  late final GeneratedColumn<String> paymentTerms = GeneratedColumn<String>(
    'payment_terms',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<int> createdAt = GeneratedColumn<int>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<int> updatedAt = GeneratedColumn<int>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _approvedAtMeta = const VerificationMeta(
    'approvedAt',
  );
  @override
  late final GeneratedColumn<int> approvedAt = GeneratedColumn<int>(
    'approved_at',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    number,
    status,
    subtotalCents,
    discountCents,
    freightCents,
    totalCents,
    validUntil,
    notes,
    internalNotes,
    revision,
    responsibleName,
    paymentTerms,
    createdAt,
    updatedAt,
    approvedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'quotes';
  @override
  VerificationContext validateIntegrity(
    Insertable<LegacyQuoteRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('number')) {
      context.handle(
        _numberMeta,
        number.isAcceptableOrUnknown(data['number']!, _numberMeta),
      );
    } else if (isInserting) {
      context.missing(_numberMeta);
    }
    if (data.containsKey('status')) {
      context.handle(
        _statusMeta,
        status.isAcceptableOrUnknown(data['status']!, _statusMeta),
      );
    } else if (isInserting) {
      context.missing(_statusMeta);
    }
    if (data.containsKey('subtotal_cents')) {
      context.handle(
        _subtotalCentsMeta,
        subtotalCents.isAcceptableOrUnknown(
          data['subtotal_cents']!,
          _subtotalCentsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_subtotalCentsMeta);
    }
    if (data.containsKey('discount_cents')) {
      context.handle(
        _discountCentsMeta,
        discountCents.isAcceptableOrUnknown(
          data['discount_cents']!,
          _discountCentsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_discountCentsMeta);
    }
    if (data.containsKey('freight_cents')) {
      context.handle(
        _freightCentsMeta,
        freightCents.isAcceptableOrUnknown(
          data['freight_cents']!,
          _freightCentsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_freightCentsMeta);
    }
    if (data.containsKey('total_cents')) {
      context.handle(
        _totalCentsMeta,
        totalCents.isAcceptableOrUnknown(data['total_cents']!, _totalCentsMeta),
      );
    } else if (isInserting) {
      context.missing(_totalCentsMeta);
    }
    if (data.containsKey('valid_until')) {
      context.handle(
        _validUntilMeta,
        validUntil.isAcceptableOrUnknown(data['valid_until']!, _validUntilMeta),
      );
    }
    if (data.containsKey('notes')) {
      context.handle(
        _notesMeta,
        notes.isAcceptableOrUnknown(data['notes']!, _notesMeta),
      );
    }
    if (data.containsKey('internal_notes')) {
      context.handle(
        _internalNotesMeta,
        internalNotes.isAcceptableOrUnknown(
          data['internal_notes']!,
          _internalNotesMeta,
        ),
      );
    }
    if (data.containsKey('revision')) {
      context.handle(
        _revisionMeta,
        revision.isAcceptableOrUnknown(data['revision']!, _revisionMeta),
      );
    }
    if (data.containsKey('responsible_name')) {
      context.handle(
        _responsibleNameMeta,
        responsibleName.isAcceptableOrUnknown(
          data['responsible_name']!,
          _responsibleNameMeta,
        ),
      );
    }
    if (data.containsKey('payment_terms')) {
      context.handle(
        _paymentTermsMeta,
        paymentTerms.isAcceptableOrUnknown(
          data['payment_terms']!,
          _paymentTermsMeta,
        ),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    if (data.containsKey('approved_at')) {
      context.handle(
        _approvedAtMeta,
        approvedAt.isAcceptableOrUnknown(data['approved_at']!, _approvedAtMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  LegacyQuoteRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LegacyQuoteRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      number: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}number'],
      )!,
      status: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}status'],
      )!,
      subtotalCents: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}subtotal_cents'],
      )!,
      discountCents: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}discount_cents'],
      )!,
      freightCents: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}freight_cents'],
      )!,
      totalCents: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}total_cents'],
      )!,
      validUntil: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}valid_until'],
      ),
      notes: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}notes'],
      ),
      internalNotes: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}internal_notes'],
      ),
      revision: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}revision'],
      )!,
      responsibleName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}responsible_name'],
      ),
      paymentTerms: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}payment_terms'],
      ),
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at'],
      )!,
      approvedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}approved_at'],
      ),
    );
  }

  @override
  $LegacyQuotesTable createAlias(String alias) {
    return $LegacyQuotesTable(attachedDatabase, alias);
  }
}

class LegacyQuoteRow extends DataClass implements Insertable<LegacyQuoteRow> {
  final String id;
  final String number;
  final String status;
  final int subtotalCents;
  final int discountCents;
  final int freightCents;
  final int totalCents;
  final String? validUntil;
  final String? notes;
  final String? internalNotes;
  final int revision;
  final String? responsibleName;
  final String? paymentTerms;
  final int createdAt;
  final int updatedAt;
  final int? approvedAt;
  const LegacyQuoteRow({
    required this.id,
    required this.number,
    required this.status,
    required this.subtotalCents,
    required this.discountCents,
    required this.freightCents,
    required this.totalCents,
    this.validUntil,
    this.notes,
    this.internalNotes,
    required this.revision,
    this.responsibleName,
    this.paymentTerms,
    required this.createdAt,
    required this.updatedAt,
    this.approvedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['number'] = Variable<String>(number);
    map['status'] = Variable<String>(status);
    map['subtotal_cents'] = Variable<int>(subtotalCents);
    map['discount_cents'] = Variable<int>(discountCents);
    map['freight_cents'] = Variable<int>(freightCents);
    map['total_cents'] = Variable<int>(totalCents);
    if (!nullToAbsent || validUntil != null) {
      map['valid_until'] = Variable<String>(validUntil);
    }
    if (!nullToAbsent || notes != null) {
      map['notes'] = Variable<String>(notes);
    }
    if (!nullToAbsent || internalNotes != null) {
      map['internal_notes'] = Variable<String>(internalNotes);
    }
    map['revision'] = Variable<int>(revision);
    if (!nullToAbsent || responsibleName != null) {
      map['responsible_name'] = Variable<String>(responsibleName);
    }
    if (!nullToAbsent || paymentTerms != null) {
      map['payment_terms'] = Variable<String>(paymentTerms);
    }
    map['created_at'] = Variable<int>(createdAt);
    map['updated_at'] = Variable<int>(updatedAt);
    if (!nullToAbsent || approvedAt != null) {
      map['approved_at'] = Variable<int>(approvedAt);
    }
    return map;
  }

  LegacyQuotesCompanion toCompanion(bool nullToAbsent) {
    return LegacyQuotesCompanion(
      id: Value(id),
      number: Value(number),
      status: Value(status),
      subtotalCents: Value(subtotalCents),
      discountCents: Value(discountCents),
      freightCents: Value(freightCents),
      totalCents: Value(totalCents),
      validUntil: validUntil == null && nullToAbsent
          ? const Value.absent()
          : Value(validUntil),
      notes: notes == null && nullToAbsent
          ? const Value.absent()
          : Value(notes),
      internalNotes: internalNotes == null && nullToAbsent
          ? const Value.absent()
          : Value(internalNotes),
      revision: Value(revision),
      responsibleName: responsibleName == null && nullToAbsent
          ? const Value.absent()
          : Value(responsibleName),
      paymentTerms: paymentTerms == null && nullToAbsent
          ? const Value.absent()
          : Value(paymentTerms),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
      approvedAt: approvedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(approvedAt),
    );
  }

  factory LegacyQuoteRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LegacyQuoteRow(
      id: serializer.fromJson<String>(json['id']),
      number: serializer.fromJson<String>(json['number']),
      status: serializer.fromJson<String>(json['status']),
      subtotalCents: serializer.fromJson<int>(json['subtotalCents']),
      discountCents: serializer.fromJson<int>(json['discountCents']),
      freightCents: serializer.fromJson<int>(json['freightCents']),
      totalCents: serializer.fromJson<int>(json['totalCents']),
      validUntil: serializer.fromJson<String?>(json['validUntil']),
      notes: serializer.fromJson<String?>(json['notes']),
      internalNotes: serializer.fromJson<String?>(json['internalNotes']),
      revision: serializer.fromJson<int>(json['revision']),
      responsibleName: serializer.fromJson<String?>(json['responsibleName']),
      paymentTerms: serializer.fromJson<String?>(json['paymentTerms']),
      createdAt: serializer.fromJson<int>(json['createdAt']),
      updatedAt: serializer.fromJson<int>(json['updatedAt']),
      approvedAt: serializer.fromJson<int?>(json['approvedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'number': serializer.toJson<String>(number),
      'status': serializer.toJson<String>(status),
      'subtotalCents': serializer.toJson<int>(subtotalCents),
      'discountCents': serializer.toJson<int>(discountCents),
      'freightCents': serializer.toJson<int>(freightCents),
      'totalCents': serializer.toJson<int>(totalCents),
      'validUntil': serializer.toJson<String?>(validUntil),
      'notes': serializer.toJson<String?>(notes),
      'internalNotes': serializer.toJson<String?>(internalNotes),
      'revision': serializer.toJson<int>(revision),
      'responsibleName': serializer.toJson<String?>(responsibleName),
      'paymentTerms': serializer.toJson<String?>(paymentTerms),
      'createdAt': serializer.toJson<int>(createdAt),
      'updatedAt': serializer.toJson<int>(updatedAt),
      'approvedAt': serializer.toJson<int?>(approvedAt),
    };
  }

  LegacyQuoteRow copyWith({
    String? id,
    String? number,
    String? status,
    int? subtotalCents,
    int? discountCents,
    int? freightCents,
    int? totalCents,
    Value<String?> validUntil = const Value.absent(),
    Value<String?> notes = const Value.absent(),
    Value<String?> internalNotes = const Value.absent(),
    int? revision,
    Value<String?> responsibleName = const Value.absent(),
    Value<String?> paymentTerms = const Value.absent(),
    int? createdAt,
    int? updatedAt,
    Value<int?> approvedAt = const Value.absent(),
  }) => LegacyQuoteRow(
    id: id ?? this.id,
    number: number ?? this.number,
    status: status ?? this.status,
    subtotalCents: subtotalCents ?? this.subtotalCents,
    discountCents: discountCents ?? this.discountCents,
    freightCents: freightCents ?? this.freightCents,
    totalCents: totalCents ?? this.totalCents,
    validUntil: validUntil.present ? validUntil.value : this.validUntil,
    notes: notes.present ? notes.value : this.notes,
    internalNotes: internalNotes.present
        ? internalNotes.value
        : this.internalNotes,
    revision: revision ?? this.revision,
    responsibleName: responsibleName.present
        ? responsibleName.value
        : this.responsibleName,
    paymentTerms: paymentTerms.present ? paymentTerms.value : this.paymentTerms,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    approvedAt: approvedAt.present ? approvedAt.value : this.approvedAt,
  );
  LegacyQuoteRow copyWithCompanion(LegacyQuotesCompanion data) {
    return LegacyQuoteRow(
      id: data.id.present ? data.id.value : this.id,
      number: data.number.present ? data.number.value : this.number,
      status: data.status.present ? data.status.value : this.status,
      subtotalCents: data.subtotalCents.present
          ? data.subtotalCents.value
          : this.subtotalCents,
      discountCents: data.discountCents.present
          ? data.discountCents.value
          : this.discountCents,
      freightCents: data.freightCents.present
          ? data.freightCents.value
          : this.freightCents,
      totalCents: data.totalCents.present
          ? data.totalCents.value
          : this.totalCents,
      validUntil: data.validUntil.present
          ? data.validUntil.value
          : this.validUntil,
      notes: data.notes.present ? data.notes.value : this.notes,
      internalNotes: data.internalNotes.present
          ? data.internalNotes.value
          : this.internalNotes,
      revision: data.revision.present ? data.revision.value : this.revision,
      responsibleName: data.responsibleName.present
          ? data.responsibleName.value
          : this.responsibleName,
      paymentTerms: data.paymentTerms.present
          ? data.paymentTerms.value
          : this.paymentTerms,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      approvedAt: data.approvedAt.present
          ? data.approvedAt.value
          : this.approvedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LegacyQuoteRow(')
          ..write('id: $id, ')
          ..write('number: $number, ')
          ..write('status: $status, ')
          ..write('subtotalCents: $subtotalCents, ')
          ..write('discountCents: $discountCents, ')
          ..write('freightCents: $freightCents, ')
          ..write('totalCents: $totalCents, ')
          ..write('validUntil: $validUntil, ')
          ..write('notes: $notes, ')
          ..write('internalNotes: $internalNotes, ')
          ..write('revision: $revision, ')
          ..write('responsibleName: $responsibleName, ')
          ..write('paymentTerms: $paymentTerms, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('approvedAt: $approvedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    number,
    status,
    subtotalCents,
    discountCents,
    freightCents,
    totalCents,
    validUntil,
    notes,
    internalNotes,
    revision,
    responsibleName,
    paymentTerms,
    createdAt,
    updatedAt,
    approvedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LegacyQuoteRow &&
          other.id == this.id &&
          other.number == this.number &&
          other.status == this.status &&
          other.subtotalCents == this.subtotalCents &&
          other.discountCents == this.discountCents &&
          other.freightCents == this.freightCents &&
          other.totalCents == this.totalCents &&
          other.validUntil == this.validUntil &&
          other.notes == this.notes &&
          other.internalNotes == this.internalNotes &&
          other.revision == this.revision &&
          other.responsibleName == this.responsibleName &&
          other.paymentTerms == this.paymentTerms &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt &&
          other.approvedAt == this.approvedAt);
}

class LegacyQuotesCompanion extends UpdateCompanion<LegacyQuoteRow> {
  final Value<String> id;
  final Value<String> number;
  final Value<String> status;
  final Value<int> subtotalCents;
  final Value<int> discountCents;
  final Value<int> freightCents;
  final Value<int> totalCents;
  final Value<String?> validUntil;
  final Value<String?> notes;
  final Value<String?> internalNotes;
  final Value<int> revision;
  final Value<String?> responsibleName;
  final Value<String?> paymentTerms;
  final Value<int> createdAt;
  final Value<int> updatedAt;
  final Value<int?> approvedAt;
  final Value<int> rowid;
  const LegacyQuotesCompanion({
    this.id = const Value.absent(),
    this.number = const Value.absent(),
    this.status = const Value.absent(),
    this.subtotalCents = const Value.absent(),
    this.discountCents = const Value.absent(),
    this.freightCents = const Value.absent(),
    this.totalCents = const Value.absent(),
    this.validUntil = const Value.absent(),
    this.notes = const Value.absent(),
    this.internalNotes = const Value.absent(),
    this.revision = const Value.absent(),
    this.responsibleName = const Value.absent(),
    this.paymentTerms = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.approvedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  LegacyQuotesCompanion.insert({
    required String id,
    required String number,
    required String status,
    required int subtotalCents,
    required int discountCents,
    required int freightCents,
    required int totalCents,
    this.validUntil = const Value.absent(),
    this.notes = const Value.absent(),
    this.internalNotes = const Value.absent(),
    this.revision = const Value.absent(),
    this.responsibleName = const Value.absent(),
    this.paymentTerms = const Value.absent(),
    required int createdAt,
    required int updatedAt,
    this.approvedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       number = Value(number),
       status = Value(status),
       subtotalCents = Value(subtotalCents),
       discountCents = Value(discountCents),
       freightCents = Value(freightCents),
       totalCents = Value(totalCents),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt);
  static Insertable<LegacyQuoteRow> custom({
    Expression<String>? id,
    Expression<String>? number,
    Expression<String>? status,
    Expression<int>? subtotalCents,
    Expression<int>? discountCents,
    Expression<int>? freightCents,
    Expression<int>? totalCents,
    Expression<String>? validUntil,
    Expression<String>? notes,
    Expression<String>? internalNotes,
    Expression<int>? revision,
    Expression<String>? responsibleName,
    Expression<String>? paymentTerms,
    Expression<int>? createdAt,
    Expression<int>? updatedAt,
    Expression<int>? approvedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (number != null) 'number': number,
      if (status != null) 'status': status,
      if (subtotalCents != null) 'subtotal_cents': subtotalCents,
      if (discountCents != null) 'discount_cents': discountCents,
      if (freightCents != null) 'freight_cents': freightCents,
      if (totalCents != null) 'total_cents': totalCents,
      if (validUntil != null) 'valid_until': validUntil,
      if (notes != null) 'notes': notes,
      if (internalNotes != null) 'internal_notes': internalNotes,
      if (revision != null) 'revision': revision,
      if (responsibleName != null) 'responsible_name': responsibleName,
      if (paymentTerms != null) 'payment_terms': paymentTerms,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (approvedAt != null) 'approved_at': approvedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  LegacyQuotesCompanion copyWith({
    Value<String>? id,
    Value<String>? number,
    Value<String>? status,
    Value<int>? subtotalCents,
    Value<int>? discountCents,
    Value<int>? freightCents,
    Value<int>? totalCents,
    Value<String?>? validUntil,
    Value<String?>? notes,
    Value<String?>? internalNotes,
    Value<int>? revision,
    Value<String?>? responsibleName,
    Value<String?>? paymentTerms,
    Value<int>? createdAt,
    Value<int>? updatedAt,
    Value<int?>? approvedAt,
    Value<int>? rowid,
  }) {
    return LegacyQuotesCompanion(
      id: id ?? this.id,
      number: number ?? this.number,
      status: status ?? this.status,
      subtotalCents: subtotalCents ?? this.subtotalCents,
      discountCents: discountCents ?? this.discountCents,
      freightCents: freightCents ?? this.freightCents,
      totalCents: totalCents ?? this.totalCents,
      validUntil: validUntil ?? this.validUntil,
      notes: notes ?? this.notes,
      internalNotes: internalNotes ?? this.internalNotes,
      revision: revision ?? this.revision,
      responsibleName: responsibleName ?? this.responsibleName,
      paymentTerms: paymentTerms ?? this.paymentTerms,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      approvedAt: approvedAt ?? this.approvedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (number.present) {
      map['number'] = Variable<String>(number.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (subtotalCents.present) {
      map['subtotal_cents'] = Variable<int>(subtotalCents.value);
    }
    if (discountCents.present) {
      map['discount_cents'] = Variable<int>(discountCents.value);
    }
    if (freightCents.present) {
      map['freight_cents'] = Variable<int>(freightCents.value);
    }
    if (totalCents.present) {
      map['total_cents'] = Variable<int>(totalCents.value);
    }
    if (validUntil.present) {
      map['valid_until'] = Variable<String>(validUntil.value);
    }
    if (notes.present) {
      map['notes'] = Variable<String>(notes.value);
    }
    if (internalNotes.present) {
      map['internal_notes'] = Variable<String>(internalNotes.value);
    }
    if (revision.present) {
      map['revision'] = Variable<int>(revision.value);
    }
    if (responsibleName.present) {
      map['responsible_name'] = Variable<String>(responsibleName.value);
    }
    if (paymentTerms.present) {
      map['payment_terms'] = Variable<String>(paymentTerms.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<int>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<int>(updatedAt.value);
    }
    if (approvedAt.present) {
      map['approved_at'] = Variable<int>(approvedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('LegacyQuotesCompanion(')
          ..write('id: $id, ')
          ..write('number: $number, ')
          ..write('status: $status, ')
          ..write('subtotalCents: $subtotalCents, ')
          ..write('discountCents: $discountCents, ')
          ..write('freightCents: $freightCents, ')
          ..write('totalCents: $totalCents, ')
          ..write('validUntil: $validUntil, ')
          ..write('notes: $notes, ')
          ..write('internalNotes: $internalNotes, ')
          ..write('revision: $revision, ')
          ..write('responsibleName: $responsibleName, ')
          ..write('paymentTerms: $paymentTerms, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('approvedAt: $approvedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $LegacyContractTemplatesTable extends LegacyContractTemplates
    with TableInfo<$LegacyContractTemplatesTable, LegacyContractTemplateRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $LegacyContractTemplatesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _descriptionMeta = const VerificationMeta(
    'description',
  );
  @override
  late final GeneratedColumn<String> description = GeneratedColumn<String>(
    'description',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _activeMeta = const VerificationMeta('active');
  @override
  late final GeneratedColumn<bool> active = GeneratedColumn<bool>(
    'active',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("active" IN (0, 1))',
    ),
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<int> createdAt = GeneratedColumn<int>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<int> updatedAt = GeneratedColumn<int>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    name,
    description,
    active,
    createdAt,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'contract_templates';
  @override
  VerificationContext validateIntegrity(
    Insertable<LegacyContractTemplateRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('description')) {
      context.handle(
        _descriptionMeta,
        description.isAcceptableOrUnknown(
          data['description']!,
          _descriptionMeta,
        ),
      );
    }
    if (data.containsKey('active')) {
      context.handle(
        _activeMeta,
        active.isAcceptableOrUnknown(data['active']!, _activeMeta),
      );
    } else if (isInserting) {
      context.missing(_activeMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  LegacyContractTemplateRow map(
    Map<String, dynamic> data, {
    String? tablePrefix,
  }) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LegacyContractTemplateRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      description: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}description'],
      ),
      active: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}active'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $LegacyContractTemplatesTable createAlias(String alias) {
    return $LegacyContractTemplatesTable(attachedDatabase, alias);
  }
}

class LegacyContractTemplateRow extends DataClass
    implements Insertable<LegacyContractTemplateRow> {
  final String id;
  final String name;
  final String? description;
  final bool active;
  final int createdAt;
  final int updatedAt;
  const LegacyContractTemplateRow({
    required this.id,
    required this.name,
    this.description,
    required this.active,
    required this.createdAt,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['name'] = Variable<String>(name);
    if (!nullToAbsent || description != null) {
      map['description'] = Variable<String>(description);
    }
    map['active'] = Variable<bool>(active);
    map['created_at'] = Variable<int>(createdAt);
    map['updated_at'] = Variable<int>(updatedAt);
    return map;
  }

  LegacyContractTemplatesCompanion toCompanion(bool nullToAbsent) {
    return LegacyContractTemplatesCompanion(
      id: Value(id),
      name: Value(name),
      description: description == null && nullToAbsent
          ? const Value.absent()
          : Value(description),
      active: Value(active),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
    );
  }

  factory LegacyContractTemplateRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LegacyContractTemplateRow(
      id: serializer.fromJson<String>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      description: serializer.fromJson<String?>(json['description']),
      active: serializer.fromJson<bool>(json['active']),
      createdAt: serializer.fromJson<int>(json['createdAt']),
      updatedAt: serializer.fromJson<int>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'name': serializer.toJson<String>(name),
      'description': serializer.toJson<String?>(description),
      'active': serializer.toJson<bool>(active),
      'createdAt': serializer.toJson<int>(createdAt),
      'updatedAt': serializer.toJson<int>(updatedAt),
    };
  }

  LegacyContractTemplateRow copyWith({
    String? id,
    String? name,
    Value<String?> description = const Value.absent(),
    bool? active,
    int? createdAt,
    int? updatedAt,
  }) => LegacyContractTemplateRow(
    id: id ?? this.id,
    name: name ?? this.name,
    description: description.present ? description.value : this.description,
    active: active ?? this.active,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  LegacyContractTemplateRow copyWithCompanion(
    LegacyContractTemplatesCompanion data,
  ) {
    return LegacyContractTemplateRow(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      description: data.description.present
          ? data.description.value
          : this.description,
      active: data.active.present ? data.active.value : this.active,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LegacyContractTemplateRow(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('description: $description, ')
          ..write('active: $active, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, name, description, active, createdAt, updatedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LegacyContractTemplateRow &&
          other.id == this.id &&
          other.name == this.name &&
          other.description == this.description &&
          other.active == this.active &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt);
}

class LegacyContractTemplatesCompanion
    extends UpdateCompanion<LegacyContractTemplateRow> {
  final Value<String> id;
  final Value<String> name;
  final Value<String?> description;
  final Value<bool> active;
  final Value<int> createdAt;
  final Value<int> updatedAt;
  final Value<int> rowid;
  const LegacyContractTemplatesCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.description = const Value.absent(),
    this.active = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  LegacyContractTemplatesCompanion.insert({
    required String id,
    required String name,
    this.description = const Value.absent(),
    required bool active,
    required int createdAt,
    required int updatedAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       name = Value(name),
       active = Value(active),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt);
  static Insertable<LegacyContractTemplateRow> custom({
    Expression<String>? id,
    Expression<String>? name,
    Expression<String>? description,
    Expression<bool>? active,
    Expression<int>? createdAt,
    Expression<int>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (description != null) 'description': description,
      if (active != null) 'active': active,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  LegacyContractTemplatesCompanion copyWith({
    Value<String>? id,
    Value<String>? name,
    Value<String?>? description,
    Value<bool>? active,
    Value<int>? createdAt,
    Value<int>? updatedAt,
    Value<int>? rowid,
  }) {
    return LegacyContractTemplatesCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      description: description ?? this.description,
      active: active ?? this.active,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (description.present) {
      map['description'] = Variable<String>(description.value);
    }
    if (active.present) {
      map['active'] = Variable<bool>(active.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<int>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<int>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('LegacyContractTemplatesCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('description: $description, ')
          ..write('active: $active, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $LegacyContractsTable extends LegacyContracts
    with TableInfo<$LegacyContractsTable, LegacyContractRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $LegacyContractsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _quoteIdMeta = const VerificationMeta(
    'quoteId',
  );
  @override
  late final GeneratedColumn<String> quoteId = GeneratedColumn<String>(
    'quote_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES quotes (id) ON UPDATE CASCADE ON DELETE RESTRICT',
    ),
  );
  static const VerificationMeta _templateIdMeta = const VerificationMeta(
    'templateId',
  );
  @override
  late final GeneratedColumn<String> templateId = GeneratedColumn<String>(
    'template_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES contract_templates (id) ON UPDATE CASCADE ON DELETE SET NULL',
    ),
  );
  static const VerificationMeta _contractNumberMeta = const VerificationMeta(
    'contractNumber',
  );
  @override
  late final GeneratedColumn<String> contractNumber = GeneratedColumn<String>(
    'contract_number',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
    'status',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _generatedAtMeta = const VerificationMeta(
    'generatedAt',
  );
  @override
  late final GeneratedColumn<int> generatedAt = GeneratedColumn<int>(
    'generated_at',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _sentAtMeta = const VerificationMeta('sentAt');
  @override
  late final GeneratedColumn<int> sentAt = GeneratedColumn<int>(
    'sent_at',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _signedAtMeta = const VerificationMeta(
    'signedAt',
  );
  @override
  late final GeneratedColumn<int> signedAt = GeneratedColumn<int>(
    'signed_at',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _expiresAtMeta = const VerificationMeta(
    'expiresAt',
  );
  @override
  late final GeneratedColumn<int> expiresAt = GeneratedColumn<int>(
    'expires_at',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _filePathMeta = const VerificationMeta(
    'filePath',
  );
  @override
  late final GeneratedColumn<String> filePath = GeneratedColumn<String>(
    'file_path',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _notesMeta = const VerificationMeta('notes');
  @override
  late final GeneratedColumn<String> notes = GeneratedColumn<String>(
    'notes',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<int> createdAt = GeneratedColumn<int>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<int> updatedAt = GeneratedColumn<int>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    quoteId,
    templateId,
    contractNumber,
    status,
    generatedAt,
    sentAt,
    signedAt,
    expiresAt,
    filePath,
    notes,
    createdAt,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'contracts';
  @override
  VerificationContext validateIntegrity(
    Insertable<LegacyContractRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('quote_id')) {
      context.handle(
        _quoteIdMeta,
        quoteId.isAcceptableOrUnknown(data['quote_id']!, _quoteIdMeta),
      );
    } else if (isInserting) {
      context.missing(_quoteIdMeta);
    }
    if (data.containsKey('template_id')) {
      context.handle(
        _templateIdMeta,
        templateId.isAcceptableOrUnknown(data['template_id']!, _templateIdMeta),
      );
    }
    if (data.containsKey('contract_number')) {
      context.handle(
        _contractNumberMeta,
        contractNumber.isAcceptableOrUnknown(
          data['contract_number']!,
          _contractNumberMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_contractNumberMeta);
    }
    if (data.containsKey('status')) {
      context.handle(
        _statusMeta,
        status.isAcceptableOrUnknown(data['status']!, _statusMeta),
      );
    } else if (isInserting) {
      context.missing(_statusMeta);
    }
    if (data.containsKey('generated_at')) {
      context.handle(
        _generatedAtMeta,
        generatedAt.isAcceptableOrUnknown(
          data['generated_at']!,
          _generatedAtMeta,
        ),
      );
    }
    if (data.containsKey('sent_at')) {
      context.handle(
        _sentAtMeta,
        sentAt.isAcceptableOrUnknown(data['sent_at']!, _sentAtMeta),
      );
    }
    if (data.containsKey('signed_at')) {
      context.handle(
        _signedAtMeta,
        signedAt.isAcceptableOrUnknown(data['signed_at']!, _signedAtMeta),
      );
    }
    if (data.containsKey('expires_at')) {
      context.handle(
        _expiresAtMeta,
        expiresAt.isAcceptableOrUnknown(data['expires_at']!, _expiresAtMeta),
      );
    }
    if (data.containsKey('file_path')) {
      context.handle(
        _filePathMeta,
        filePath.isAcceptableOrUnknown(data['file_path']!, _filePathMeta),
      );
    }
    if (data.containsKey('notes')) {
      context.handle(
        _notesMeta,
        notes.isAcceptableOrUnknown(data['notes']!, _notesMeta),
      );
    } else if (isInserting) {
      context.missing(_notesMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  LegacyContractRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LegacyContractRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      quoteId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}quote_id'],
      )!,
      templateId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}template_id'],
      ),
      contractNumber: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}contract_number'],
      )!,
      status: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}status'],
      )!,
      generatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}generated_at'],
      ),
      sentAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}sent_at'],
      ),
      signedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}signed_at'],
      ),
      expiresAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}expires_at'],
      ),
      filePath: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}file_path'],
      ),
      notes: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}notes'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $LegacyContractsTable createAlias(String alias) {
    return $LegacyContractsTable(attachedDatabase, alias);
  }
}

class LegacyContractRow extends DataClass
    implements Insertable<LegacyContractRow> {
  final String id;
  final String quoteId;
  final String? templateId;
  final String contractNumber;
  final String status;
  final int? generatedAt;
  final int? sentAt;
  final int? signedAt;
  final int? expiresAt;
  final String? filePath;
  final String notes;
  final int createdAt;
  final int updatedAt;
  const LegacyContractRow({
    required this.id,
    required this.quoteId,
    this.templateId,
    required this.contractNumber,
    required this.status,
    this.generatedAt,
    this.sentAt,
    this.signedAt,
    this.expiresAt,
    this.filePath,
    required this.notes,
    required this.createdAt,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['quote_id'] = Variable<String>(quoteId);
    if (!nullToAbsent || templateId != null) {
      map['template_id'] = Variable<String>(templateId);
    }
    map['contract_number'] = Variable<String>(contractNumber);
    map['status'] = Variable<String>(status);
    if (!nullToAbsent || generatedAt != null) {
      map['generated_at'] = Variable<int>(generatedAt);
    }
    if (!nullToAbsent || sentAt != null) {
      map['sent_at'] = Variable<int>(sentAt);
    }
    if (!nullToAbsent || signedAt != null) {
      map['signed_at'] = Variable<int>(signedAt);
    }
    if (!nullToAbsent || expiresAt != null) {
      map['expires_at'] = Variable<int>(expiresAt);
    }
    if (!nullToAbsent || filePath != null) {
      map['file_path'] = Variable<String>(filePath);
    }
    map['notes'] = Variable<String>(notes);
    map['created_at'] = Variable<int>(createdAt);
    map['updated_at'] = Variable<int>(updatedAt);
    return map;
  }

  LegacyContractsCompanion toCompanion(bool nullToAbsent) {
    return LegacyContractsCompanion(
      id: Value(id),
      quoteId: Value(quoteId),
      templateId: templateId == null && nullToAbsent
          ? const Value.absent()
          : Value(templateId),
      contractNumber: Value(contractNumber),
      status: Value(status),
      generatedAt: generatedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(generatedAt),
      sentAt: sentAt == null && nullToAbsent
          ? const Value.absent()
          : Value(sentAt),
      signedAt: signedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(signedAt),
      expiresAt: expiresAt == null && nullToAbsent
          ? const Value.absent()
          : Value(expiresAt),
      filePath: filePath == null && nullToAbsent
          ? const Value.absent()
          : Value(filePath),
      notes: Value(notes),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
    );
  }

  factory LegacyContractRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LegacyContractRow(
      id: serializer.fromJson<String>(json['id']),
      quoteId: serializer.fromJson<String>(json['quoteId']),
      templateId: serializer.fromJson<String?>(json['templateId']),
      contractNumber: serializer.fromJson<String>(json['contractNumber']),
      status: serializer.fromJson<String>(json['status']),
      generatedAt: serializer.fromJson<int?>(json['generatedAt']),
      sentAt: serializer.fromJson<int?>(json['sentAt']),
      signedAt: serializer.fromJson<int?>(json['signedAt']),
      expiresAt: serializer.fromJson<int?>(json['expiresAt']),
      filePath: serializer.fromJson<String?>(json['filePath']),
      notes: serializer.fromJson<String>(json['notes']),
      createdAt: serializer.fromJson<int>(json['createdAt']),
      updatedAt: serializer.fromJson<int>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'quoteId': serializer.toJson<String>(quoteId),
      'templateId': serializer.toJson<String?>(templateId),
      'contractNumber': serializer.toJson<String>(contractNumber),
      'status': serializer.toJson<String>(status),
      'generatedAt': serializer.toJson<int?>(generatedAt),
      'sentAt': serializer.toJson<int?>(sentAt),
      'signedAt': serializer.toJson<int?>(signedAt),
      'expiresAt': serializer.toJson<int?>(expiresAt),
      'filePath': serializer.toJson<String?>(filePath),
      'notes': serializer.toJson<String>(notes),
      'createdAt': serializer.toJson<int>(createdAt),
      'updatedAt': serializer.toJson<int>(updatedAt),
    };
  }

  LegacyContractRow copyWith({
    String? id,
    String? quoteId,
    Value<String?> templateId = const Value.absent(),
    String? contractNumber,
    String? status,
    Value<int?> generatedAt = const Value.absent(),
    Value<int?> sentAt = const Value.absent(),
    Value<int?> signedAt = const Value.absent(),
    Value<int?> expiresAt = const Value.absent(),
    Value<String?> filePath = const Value.absent(),
    String? notes,
    int? createdAt,
    int? updatedAt,
  }) => LegacyContractRow(
    id: id ?? this.id,
    quoteId: quoteId ?? this.quoteId,
    templateId: templateId.present ? templateId.value : this.templateId,
    contractNumber: contractNumber ?? this.contractNumber,
    status: status ?? this.status,
    generatedAt: generatedAt.present ? generatedAt.value : this.generatedAt,
    sentAt: sentAt.present ? sentAt.value : this.sentAt,
    signedAt: signedAt.present ? signedAt.value : this.signedAt,
    expiresAt: expiresAt.present ? expiresAt.value : this.expiresAt,
    filePath: filePath.present ? filePath.value : this.filePath,
    notes: notes ?? this.notes,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  LegacyContractRow copyWithCompanion(LegacyContractsCompanion data) {
    return LegacyContractRow(
      id: data.id.present ? data.id.value : this.id,
      quoteId: data.quoteId.present ? data.quoteId.value : this.quoteId,
      templateId: data.templateId.present
          ? data.templateId.value
          : this.templateId,
      contractNumber: data.contractNumber.present
          ? data.contractNumber.value
          : this.contractNumber,
      status: data.status.present ? data.status.value : this.status,
      generatedAt: data.generatedAt.present
          ? data.generatedAt.value
          : this.generatedAt,
      sentAt: data.sentAt.present ? data.sentAt.value : this.sentAt,
      signedAt: data.signedAt.present ? data.signedAt.value : this.signedAt,
      expiresAt: data.expiresAt.present ? data.expiresAt.value : this.expiresAt,
      filePath: data.filePath.present ? data.filePath.value : this.filePath,
      notes: data.notes.present ? data.notes.value : this.notes,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LegacyContractRow(')
          ..write('id: $id, ')
          ..write('quoteId: $quoteId, ')
          ..write('templateId: $templateId, ')
          ..write('contractNumber: $contractNumber, ')
          ..write('status: $status, ')
          ..write('generatedAt: $generatedAt, ')
          ..write('sentAt: $sentAt, ')
          ..write('signedAt: $signedAt, ')
          ..write('expiresAt: $expiresAt, ')
          ..write('filePath: $filePath, ')
          ..write('notes: $notes, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    quoteId,
    templateId,
    contractNumber,
    status,
    generatedAt,
    sentAt,
    signedAt,
    expiresAt,
    filePath,
    notes,
    createdAt,
    updatedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LegacyContractRow &&
          other.id == this.id &&
          other.quoteId == this.quoteId &&
          other.templateId == this.templateId &&
          other.contractNumber == this.contractNumber &&
          other.status == this.status &&
          other.generatedAt == this.generatedAt &&
          other.sentAt == this.sentAt &&
          other.signedAt == this.signedAt &&
          other.expiresAt == this.expiresAt &&
          other.filePath == this.filePath &&
          other.notes == this.notes &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt);
}

class LegacyContractsCompanion extends UpdateCompanion<LegacyContractRow> {
  final Value<String> id;
  final Value<String> quoteId;
  final Value<String?> templateId;
  final Value<String> contractNumber;
  final Value<String> status;
  final Value<int?> generatedAt;
  final Value<int?> sentAt;
  final Value<int?> signedAt;
  final Value<int?> expiresAt;
  final Value<String?> filePath;
  final Value<String> notes;
  final Value<int> createdAt;
  final Value<int> updatedAt;
  final Value<int> rowid;
  const LegacyContractsCompanion({
    this.id = const Value.absent(),
    this.quoteId = const Value.absent(),
    this.templateId = const Value.absent(),
    this.contractNumber = const Value.absent(),
    this.status = const Value.absent(),
    this.generatedAt = const Value.absent(),
    this.sentAt = const Value.absent(),
    this.signedAt = const Value.absent(),
    this.expiresAt = const Value.absent(),
    this.filePath = const Value.absent(),
    this.notes = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  LegacyContractsCompanion.insert({
    required String id,
    required String quoteId,
    this.templateId = const Value.absent(),
    required String contractNumber,
    required String status,
    this.generatedAt = const Value.absent(),
    this.sentAt = const Value.absent(),
    this.signedAt = const Value.absent(),
    this.expiresAt = const Value.absent(),
    this.filePath = const Value.absent(),
    required String notes,
    required int createdAt,
    required int updatedAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       quoteId = Value(quoteId),
       contractNumber = Value(contractNumber),
       status = Value(status),
       notes = Value(notes),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt);
  static Insertable<LegacyContractRow> custom({
    Expression<String>? id,
    Expression<String>? quoteId,
    Expression<String>? templateId,
    Expression<String>? contractNumber,
    Expression<String>? status,
    Expression<int>? generatedAt,
    Expression<int>? sentAt,
    Expression<int>? signedAt,
    Expression<int>? expiresAt,
    Expression<String>? filePath,
    Expression<String>? notes,
    Expression<int>? createdAt,
    Expression<int>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (quoteId != null) 'quote_id': quoteId,
      if (templateId != null) 'template_id': templateId,
      if (contractNumber != null) 'contract_number': contractNumber,
      if (status != null) 'status': status,
      if (generatedAt != null) 'generated_at': generatedAt,
      if (sentAt != null) 'sent_at': sentAt,
      if (signedAt != null) 'signed_at': signedAt,
      if (expiresAt != null) 'expires_at': expiresAt,
      if (filePath != null) 'file_path': filePath,
      if (notes != null) 'notes': notes,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  LegacyContractsCompanion copyWith({
    Value<String>? id,
    Value<String>? quoteId,
    Value<String?>? templateId,
    Value<String>? contractNumber,
    Value<String>? status,
    Value<int?>? generatedAt,
    Value<int?>? sentAt,
    Value<int?>? signedAt,
    Value<int?>? expiresAt,
    Value<String?>? filePath,
    Value<String>? notes,
    Value<int>? createdAt,
    Value<int>? updatedAt,
    Value<int>? rowid,
  }) {
    return LegacyContractsCompanion(
      id: id ?? this.id,
      quoteId: quoteId ?? this.quoteId,
      templateId: templateId ?? this.templateId,
      contractNumber: contractNumber ?? this.contractNumber,
      status: status ?? this.status,
      generatedAt: generatedAt ?? this.generatedAt,
      sentAt: sentAt ?? this.sentAt,
      signedAt: signedAt ?? this.signedAt,
      expiresAt: expiresAt ?? this.expiresAt,
      filePath: filePath ?? this.filePath,
      notes: notes ?? this.notes,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (quoteId.present) {
      map['quote_id'] = Variable<String>(quoteId.value);
    }
    if (templateId.present) {
      map['template_id'] = Variable<String>(templateId.value);
    }
    if (contractNumber.present) {
      map['contract_number'] = Variable<String>(contractNumber.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (generatedAt.present) {
      map['generated_at'] = Variable<int>(generatedAt.value);
    }
    if (sentAt.present) {
      map['sent_at'] = Variable<int>(sentAt.value);
    }
    if (signedAt.present) {
      map['signed_at'] = Variable<int>(signedAt.value);
    }
    if (expiresAt.present) {
      map['expires_at'] = Variable<int>(expiresAt.value);
    }
    if (filePath.present) {
      map['file_path'] = Variable<String>(filePath.value);
    }
    if (notes.present) {
      map['notes'] = Variable<String>(notes.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<int>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<int>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('LegacyContractsCompanion(')
          ..write('id: $id, ')
          ..write('quoteId: $quoteId, ')
          ..write('templateId: $templateId, ')
          ..write('contractNumber: $contractNumber, ')
          ..write('status: $status, ')
          ..write('generatedAt: $generatedAt, ')
          ..write('sentAt: $sentAt, ')
          ..write('signedAt: $signedAt, ')
          ..write('expiresAt: $expiresAt, ')
          ..write('filePath: $filePath, ')
          ..write('notes: $notes, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $LegacyContractClauseLibraryTable extends LegacyContractClauseLibrary
    with
        TableInfo<
          $LegacyContractClauseLibraryTable,
          LegacyContractClauseLibraryRow
        > {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $LegacyContractClauseLibraryTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
    'title',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _contentMeta = const VerificationMeta(
    'content',
  );
  @override
  late final GeneratedColumn<String> content = GeneratedColumn<String>(
    'content',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _activeMeta = const VerificationMeta('active');
  @override
  late final GeneratedColumn<bool> active = GeneratedColumn<bool>(
    'active',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("active" IN (0, 1))',
    ),
    defaultValue: const Constant(true),
  );
  static const VerificationMeta _positionMeta = const VerificationMeta(
    'position',
  );
  @override
  late final GeneratedColumn<int> position = GeneratedColumn<int>(
    'position',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<int> createdAt = GeneratedColumn<int>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<int> updatedAt = GeneratedColumn<int>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    title,
    content,
    active,
    position,
    createdAt,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'contract_clause_library';
  @override
  VerificationContext validateIntegrity(
    Insertable<LegacyContractClauseLibraryRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('title')) {
      context.handle(
        _titleMeta,
        title.isAcceptableOrUnknown(data['title']!, _titleMeta),
      );
    } else if (isInserting) {
      context.missing(_titleMeta);
    }
    if (data.containsKey('content')) {
      context.handle(
        _contentMeta,
        content.isAcceptableOrUnknown(data['content']!, _contentMeta),
      );
    } else if (isInserting) {
      context.missing(_contentMeta);
    }
    if (data.containsKey('active')) {
      context.handle(
        _activeMeta,
        active.isAcceptableOrUnknown(data['active']!, _activeMeta),
      );
    }
    if (data.containsKey('position')) {
      context.handle(
        _positionMeta,
        position.isAcceptableOrUnknown(data['position']!, _positionMeta),
      );
    } else if (isInserting) {
      context.missing(_positionMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  LegacyContractClauseLibraryRow map(
    Map<String, dynamic> data, {
    String? tablePrefix,
  }) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LegacyContractClauseLibraryRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      title: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title'],
      )!,
      content: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}content'],
      )!,
      active: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}active'],
      )!,
      position: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}position'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $LegacyContractClauseLibraryTable createAlias(String alias) {
    return $LegacyContractClauseLibraryTable(attachedDatabase, alias);
  }
}

class LegacyContractClauseLibraryRow extends DataClass
    implements Insertable<LegacyContractClauseLibraryRow> {
  final String id;
  final String title;
  final String content;
  final bool active;
  final int position;
  final int createdAt;
  final int updatedAt;
  const LegacyContractClauseLibraryRow({
    required this.id,
    required this.title,
    required this.content,
    required this.active,
    required this.position,
    required this.createdAt,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['title'] = Variable<String>(title);
    map['content'] = Variable<String>(content);
    map['active'] = Variable<bool>(active);
    map['position'] = Variable<int>(position);
    map['created_at'] = Variable<int>(createdAt);
    map['updated_at'] = Variable<int>(updatedAt);
    return map;
  }

  LegacyContractClauseLibraryCompanion toCompanion(bool nullToAbsent) {
    return LegacyContractClauseLibraryCompanion(
      id: Value(id),
      title: Value(title),
      content: Value(content),
      active: Value(active),
      position: Value(position),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
    );
  }

  factory LegacyContractClauseLibraryRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LegacyContractClauseLibraryRow(
      id: serializer.fromJson<String>(json['id']),
      title: serializer.fromJson<String>(json['title']),
      content: serializer.fromJson<String>(json['content']),
      active: serializer.fromJson<bool>(json['active']),
      position: serializer.fromJson<int>(json['position']),
      createdAt: serializer.fromJson<int>(json['createdAt']),
      updatedAt: serializer.fromJson<int>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'title': serializer.toJson<String>(title),
      'content': serializer.toJson<String>(content),
      'active': serializer.toJson<bool>(active),
      'position': serializer.toJson<int>(position),
      'createdAt': serializer.toJson<int>(createdAt),
      'updatedAt': serializer.toJson<int>(updatedAt),
    };
  }

  LegacyContractClauseLibraryRow copyWith({
    String? id,
    String? title,
    String? content,
    bool? active,
    int? position,
    int? createdAt,
    int? updatedAt,
  }) => LegacyContractClauseLibraryRow(
    id: id ?? this.id,
    title: title ?? this.title,
    content: content ?? this.content,
    active: active ?? this.active,
    position: position ?? this.position,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  LegacyContractClauseLibraryRow copyWithCompanion(
    LegacyContractClauseLibraryCompanion data,
  ) {
    return LegacyContractClauseLibraryRow(
      id: data.id.present ? data.id.value : this.id,
      title: data.title.present ? data.title.value : this.title,
      content: data.content.present ? data.content.value : this.content,
      active: data.active.present ? data.active.value : this.active,
      position: data.position.present ? data.position.value : this.position,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LegacyContractClauseLibraryRow(')
          ..write('id: $id, ')
          ..write('title: $title, ')
          ..write('content: $content, ')
          ..write('active: $active, ')
          ..write('position: $position, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, title, content, active, position, createdAt, updatedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LegacyContractClauseLibraryRow &&
          other.id == this.id &&
          other.title == this.title &&
          other.content == this.content &&
          other.active == this.active &&
          other.position == this.position &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt);
}

class LegacyContractClauseLibraryCompanion
    extends UpdateCompanion<LegacyContractClauseLibraryRow> {
  final Value<String> id;
  final Value<String> title;
  final Value<String> content;
  final Value<bool> active;
  final Value<int> position;
  final Value<int> createdAt;
  final Value<int> updatedAt;
  final Value<int> rowid;
  const LegacyContractClauseLibraryCompanion({
    this.id = const Value.absent(),
    this.title = const Value.absent(),
    this.content = const Value.absent(),
    this.active = const Value.absent(),
    this.position = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  LegacyContractClauseLibraryCompanion.insert({
    required String id,
    required String title,
    required String content,
    this.active = const Value.absent(),
    required int position,
    required int createdAt,
    required int updatedAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       title = Value(title),
       content = Value(content),
       position = Value(position),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt);
  static Insertable<LegacyContractClauseLibraryRow> custom({
    Expression<String>? id,
    Expression<String>? title,
    Expression<String>? content,
    Expression<bool>? active,
    Expression<int>? position,
    Expression<int>? createdAt,
    Expression<int>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (title != null) 'title': title,
      if (content != null) 'content': content,
      if (active != null) 'active': active,
      if (position != null) 'position': position,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  LegacyContractClauseLibraryCompanion copyWith({
    Value<String>? id,
    Value<String>? title,
    Value<String>? content,
    Value<bool>? active,
    Value<int>? position,
    Value<int>? createdAt,
    Value<int>? updatedAt,
    Value<int>? rowid,
  }) {
    return LegacyContractClauseLibraryCompanion(
      id: id ?? this.id,
      title: title ?? this.title,
      content: content ?? this.content,
      active: active ?? this.active,
      position: position ?? this.position,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (content.present) {
      map['content'] = Variable<String>(content.value);
    }
    if (active.present) {
      map['active'] = Variable<bool>(active.value);
    }
    if (position.present) {
      map['position'] = Variable<int>(position.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<int>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<int>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('LegacyContractClauseLibraryCompanion(')
          ..write('id: $id, ')
          ..write('title: $title, ')
          ..write('content: $content, ')
          ..write('active: $active, ')
          ..write('position: $position, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $LegacyContractClausesTable extends LegacyContractClauses
    with TableInfo<$LegacyContractClausesTable, LegacyContractClauseRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $LegacyContractClausesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _contractIdMeta = const VerificationMeta(
    'contractId',
  );
  @override
  late final GeneratedColumn<String> contractId = GeneratedColumn<String>(
    'contract_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES contracts (id) ON UPDATE CASCADE ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _sourceLibraryIdMeta = const VerificationMeta(
    'sourceLibraryId',
  );
  @override
  late final GeneratedColumn<String> sourceLibraryId = GeneratedColumn<String>(
    'source_library_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES contract_clause_library (id) ON UPDATE CASCADE ON DELETE SET NULL',
    ),
  );
  static const VerificationMeta _positionMeta = const VerificationMeta(
    'position',
  );
  @override
  late final GeneratedColumn<int> position = GeneratedColumn<int>(
    'position',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
    'title',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _contentMeta = const VerificationMeta(
    'content',
  );
  @override
  late final GeneratedColumn<String> content = GeneratedColumn<String>(
    'content',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _editedFromLibraryMeta = const VerificationMeta(
    'editedFromLibrary',
  );
  @override
  late final GeneratedColumn<bool> editedFromLibrary = GeneratedColumn<bool>(
    'edited_from_library',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("edited_from_library" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<int> createdAt = GeneratedColumn<int>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<int> updatedAt = GeneratedColumn<int>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    contractId,
    sourceLibraryId,
    position,
    title,
    content,
    editedFromLibrary,
    createdAt,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'contract_clauses';
  @override
  VerificationContext validateIntegrity(
    Insertable<LegacyContractClauseRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('contract_id')) {
      context.handle(
        _contractIdMeta,
        contractId.isAcceptableOrUnknown(data['contract_id']!, _contractIdMeta),
      );
    } else if (isInserting) {
      context.missing(_contractIdMeta);
    }
    if (data.containsKey('source_library_id')) {
      context.handle(
        _sourceLibraryIdMeta,
        sourceLibraryId.isAcceptableOrUnknown(
          data['source_library_id']!,
          _sourceLibraryIdMeta,
        ),
      );
    }
    if (data.containsKey('position')) {
      context.handle(
        _positionMeta,
        position.isAcceptableOrUnknown(data['position']!, _positionMeta),
      );
    } else if (isInserting) {
      context.missing(_positionMeta);
    }
    if (data.containsKey('title')) {
      context.handle(
        _titleMeta,
        title.isAcceptableOrUnknown(data['title']!, _titleMeta),
      );
    } else if (isInserting) {
      context.missing(_titleMeta);
    }
    if (data.containsKey('content')) {
      context.handle(
        _contentMeta,
        content.isAcceptableOrUnknown(data['content']!, _contentMeta),
      );
    } else if (isInserting) {
      context.missing(_contentMeta);
    }
    if (data.containsKey('edited_from_library')) {
      context.handle(
        _editedFromLibraryMeta,
        editedFromLibrary.isAcceptableOrUnknown(
          data['edited_from_library']!,
          _editedFromLibraryMeta,
        ),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  LegacyContractClauseRow map(
    Map<String, dynamic> data, {
    String? tablePrefix,
  }) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LegacyContractClauseRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      contractId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}contract_id'],
      )!,
      sourceLibraryId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source_library_id'],
      ),
      position: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}position'],
      )!,
      title: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title'],
      )!,
      content: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}content'],
      )!,
      editedFromLibrary: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}edited_from_library'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $LegacyContractClausesTable createAlias(String alias) {
    return $LegacyContractClausesTable(attachedDatabase, alias);
  }
}

class LegacyContractClauseRow extends DataClass
    implements Insertable<LegacyContractClauseRow> {
  final String id;
  final String contractId;
  final String? sourceLibraryId;
  final int position;
  final String title;
  final String content;
  final bool editedFromLibrary;
  final int createdAt;
  final int updatedAt;
  const LegacyContractClauseRow({
    required this.id,
    required this.contractId,
    this.sourceLibraryId,
    required this.position,
    required this.title,
    required this.content,
    required this.editedFromLibrary,
    required this.createdAt,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['contract_id'] = Variable<String>(contractId);
    if (!nullToAbsent || sourceLibraryId != null) {
      map['source_library_id'] = Variable<String>(sourceLibraryId);
    }
    map['position'] = Variable<int>(position);
    map['title'] = Variable<String>(title);
    map['content'] = Variable<String>(content);
    map['edited_from_library'] = Variable<bool>(editedFromLibrary);
    map['created_at'] = Variable<int>(createdAt);
    map['updated_at'] = Variable<int>(updatedAt);
    return map;
  }

  LegacyContractClausesCompanion toCompanion(bool nullToAbsent) {
    return LegacyContractClausesCompanion(
      id: Value(id),
      contractId: Value(contractId),
      sourceLibraryId: sourceLibraryId == null && nullToAbsent
          ? const Value.absent()
          : Value(sourceLibraryId),
      position: Value(position),
      title: Value(title),
      content: Value(content),
      editedFromLibrary: Value(editedFromLibrary),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
    );
  }

  factory LegacyContractClauseRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LegacyContractClauseRow(
      id: serializer.fromJson<String>(json['id']),
      contractId: serializer.fromJson<String>(json['contractId']),
      sourceLibraryId: serializer.fromJson<String?>(json['sourceLibraryId']),
      position: serializer.fromJson<int>(json['position']),
      title: serializer.fromJson<String>(json['title']),
      content: serializer.fromJson<String>(json['content']),
      editedFromLibrary: serializer.fromJson<bool>(json['editedFromLibrary']),
      createdAt: serializer.fromJson<int>(json['createdAt']),
      updatedAt: serializer.fromJson<int>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'contractId': serializer.toJson<String>(contractId),
      'sourceLibraryId': serializer.toJson<String?>(sourceLibraryId),
      'position': serializer.toJson<int>(position),
      'title': serializer.toJson<String>(title),
      'content': serializer.toJson<String>(content),
      'editedFromLibrary': serializer.toJson<bool>(editedFromLibrary),
      'createdAt': serializer.toJson<int>(createdAt),
      'updatedAt': serializer.toJson<int>(updatedAt),
    };
  }

  LegacyContractClauseRow copyWith({
    String? id,
    String? contractId,
    Value<String?> sourceLibraryId = const Value.absent(),
    int? position,
    String? title,
    String? content,
    bool? editedFromLibrary,
    int? createdAt,
    int? updatedAt,
  }) => LegacyContractClauseRow(
    id: id ?? this.id,
    contractId: contractId ?? this.contractId,
    sourceLibraryId: sourceLibraryId.present
        ? sourceLibraryId.value
        : this.sourceLibraryId,
    position: position ?? this.position,
    title: title ?? this.title,
    content: content ?? this.content,
    editedFromLibrary: editedFromLibrary ?? this.editedFromLibrary,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  LegacyContractClauseRow copyWithCompanion(
    LegacyContractClausesCompanion data,
  ) {
    return LegacyContractClauseRow(
      id: data.id.present ? data.id.value : this.id,
      contractId: data.contractId.present
          ? data.contractId.value
          : this.contractId,
      sourceLibraryId: data.sourceLibraryId.present
          ? data.sourceLibraryId.value
          : this.sourceLibraryId,
      position: data.position.present ? data.position.value : this.position,
      title: data.title.present ? data.title.value : this.title,
      content: data.content.present ? data.content.value : this.content,
      editedFromLibrary: data.editedFromLibrary.present
          ? data.editedFromLibrary.value
          : this.editedFromLibrary,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LegacyContractClauseRow(')
          ..write('id: $id, ')
          ..write('contractId: $contractId, ')
          ..write('sourceLibraryId: $sourceLibraryId, ')
          ..write('position: $position, ')
          ..write('title: $title, ')
          ..write('content: $content, ')
          ..write('editedFromLibrary: $editedFromLibrary, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    contractId,
    sourceLibraryId,
    position,
    title,
    content,
    editedFromLibrary,
    createdAt,
    updatedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LegacyContractClauseRow &&
          other.id == this.id &&
          other.contractId == this.contractId &&
          other.sourceLibraryId == this.sourceLibraryId &&
          other.position == this.position &&
          other.title == this.title &&
          other.content == this.content &&
          other.editedFromLibrary == this.editedFromLibrary &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt);
}

class LegacyContractClausesCompanion
    extends UpdateCompanion<LegacyContractClauseRow> {
  final Value<String> id;
  final Value<String> contractId;
  final Value<String?> sourceLibraryId;
  final Value<int> position;
  final Value<String> title;
  final Value<String> content;
  final Value<bool> editedFromLibrary;
  final Value<int> createdAt;
  final Value<int> updatedAt;
  final Value<int> rowid;
  const LegacyContractClausesCompanion({
    this.id = const Value.absent(),
    this.contractId = const Value.absent(),
    this.sourceLibraryId = const Value.absent(),
    this.position = const Value.absent(),
    this.title = const Value.absent(),
    this.content = const Value.absent(),
    this.editedFromLibrary = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  LegacyContractClausesCompanion.insert({
    required String id,
    required String contractId,
    this.sourceLibraryId = const Value.absent(),
    required int position,
    required String title,
    required String content,
    this.editedFromLibrary = const Value.absent(),
    required int createdAt,
    required int updatedAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       contractId = Value(contractId),
       position = Value(position),
       title = Value(title),
       content = Value(content),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt);
  static Insertable<LegacyContractClauseRow> custom({
    Expression<String>? id,
    Expression<String>? contractId,
    Expression<String>? sourceLibraryId,
    Expression<int>? position,
    Expression<String>? title,
    Expression<String>? content,
    Expression<bool>? editedFromLibrary,
    Expression<int>? createdAt,
    Expression<int>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (contractId != null) 'contract_id': contractId,
      if (sourceLibraryId != null) 'source_library_id': sourceLibraryId,
      if (position != null) 'position': position,
      if (title != null) 'title': title,
      if (content != null) 'content': content,
      if (editedFromLibrary != null) 'edited_from_library': editedFromLibrary,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  LegacyContractClausesCompanion copyWith({
    Value<String>? id,
    Value<String>? contractId,
    Value<String?>? sourceLibraryId,
    Value<int>? position,
    Value<String>? title,
    Value<String>? content,
    Value<bool>? editedFromLibrary,
    Value<int>? createdAt,
    Value<int>? updatedAt,
    Value<int>? rowid,
  }) {
    return LegacyContractClausesCompanion(
      id: id ?? this.id,
      contractId: contractId ?? this.contractId,
      sourceLibraryId: sourceLibraryId ?? this.sourceLibraryId,
      position: position ?? this.position,
      title: title ?? this.title,
      content: content ?? this.content,
      editedFromLibrary: editedFromLibrary ?? this.editedFromLibrary,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (contractId.present) {
      map['contract_id'] = Variable<String>(contractId.value);
    }
    if (sourceLibraryId.present) {
      map['source_library_id'] = Variable<String>(sourceLibraryId.value);
    }
    if (position.present) {
      map['position'] = Variable<int>(position.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (content.present) {
      map['content'] = Variable<String>(content.value);
    }
    if (editedFromLibrary.present) {
      map['edited_from_library'] = Variable<bool>(editedFromLibrary.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<int>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<int>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('LegacyContractClausesCompanion(')
          ..write('id: $id, ')
          ..write('contractId: $contractId, ')
          ..write('sourceLibraryId: $sourceLibraryId, ')
          ..write('position: $position, ')
          ..write('title: $title, ')
          ..write('content: $content, ')
          ..write('editedFromLibrary: $editedFromLibrary, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$LegacyAppDatabaseV17 extends GeneratedDatabase {
  _$LegacyAppDatabaseV17(QueryExecutor e) : super(e);
  $LegacyAppDatabaseV17Manager get managers =>
      $LegacyAppDatabaseV17Manager(this);
  late final $LegacyQuotesTable legacyQuotes = $LegacyQuotesTable(this);
  late final $LegacyContractTemplatesTable legacyContractTemplates =
      $LegacyContractTemplatesTable(this);
  late final $LegacyContractsTable legacyContracts = $LegacyContractsTable(
    this,
  );
  late final $LegacyContractClauseLibraryTable legacyContractClauseLibrary =
      $LegacyContractClauseLibraryTable(this);
  late final $LegacyContractClausesTable legacyContractClauses =
      $LegacyContractClausesTable(this);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    legacyQuotes,
    legacyContractTemplates,
    legacyContracts,
    legacyContractClauseLibrary,
    legacyContractClauses,
  ];
  @override
  StreamQueryUpdateRules get streamUpdateRules => const StreamQueryUpdateRules([
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'quotes',
        limitUpdateKind: UpdateKind.update,
      ),
      result: [TableUpdate('contracts', kind: UpdateKind.update)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'contract_templates',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('contracts', kind: UpdateKind.update)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'contract_templates',
        limitUpdateKind: UpdateKind.update,
      ),
      result: [TableUpdate('contracts', kind: UpdateKind.update)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'contracts',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('contract_clauses', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'contracts',
        limitUpdateKind: UpdateKind.update,
      ),
      result: [TableUpdate('contract_clauses', kind: UpdateKind.update)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'contract_clause_library',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('contract_clauses', kind: UpdateKind.update)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'contract_clause_library',
        limitUpdateKind: UpdateKind.update,
      ),
      result: [TableUpdate('contract_clauses', kind: UpdateKind.update)],
    ),
  ]);
}

typedef $$LegacyQuotesTableCreateCompanionBuilder =
    LegacyQuotesCompanion Function({
      required String id,
      required String number,
      required String status,
      required int subtotalCents,
      required int discountCents,
      required int freightCents,
      required int totalCents,
      Value<String?> validUntil,
      Value<String?> notes,
      Value<String?> internalNotes,
      Value<int> revision,
      Value<String?> responsibleName,
      Value<String?> paymentTerms,
      required int createdAt,
      required int updatedAt,
      Value<int?> approvedAt,
      Value<int> rowid,
    });
typedef $$LegacyQuotesTableUpdateCompanionBuilder =
    LegacyQuotesCompanion Function({
      Value<String> id,
      Value<String> number,
      Value<String> status,
      Value<int> subtotalCents,
      Value<int> discountCents,
      Value<int> freightCents,
      Value<int> totalCents,
      Value<String?> validUntil,
      Value<String?> notes,
      Value<String?> internalNotes,
      Value<int> revision,
      Value<String?> responsibleName,
      Value<String?> paymentTerms,
      Value<int> createdAt,
      Value<int> updatedAt,
      Value<int?> approvedAt,
      Value<int> rowid,
    });

final class $$LegacyQuotesTableReferences
    extends
        BaseReferences<
          _$LegacyAppDatabaseV17,
          $LegacyQuotesTable,
          LegacyQuoteRow
        > {
  $$LegacyQuotesTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static MultiTypedResultKey<$LegacyContractsTable, List<LegacyContractRow>>
  _legacyContractsRefsTable(_$LegacyAppDatabaseV17 db) =>
      MultiTypedResultKey.fromTable(
        db.legacyContracts,
        aliasName: 'quotes__id__contracts__quote_id',
      );

  $$LegacyContractsTableProcessedTableManager get legacyContractsRefs {
    final manager = $$LegacyContractsTableTableManager(
      $_db,
      $_db.legacyContracts,
    ).filter((f) => f.quoteId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(
      _legacyContractsRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$LegacyQuotesTableFilterComposer
    extends Composer<_$LegacyAppDatabaseV17, $LegacyQuotesTable> {
  $$LegacyQuotesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get number => $composableBuilder(
    column: $table.number,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get subtotalCents => $composableBuilder(
    column: $table.subtotalCents,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get discountCents => $composableBuilder(
    column: $table.discountCents,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get freightCents => $composableBuilder(
    column: $table.freightCents,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get totalCents => $composableBuilder(
    column: $table.totalCents,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get validUntil => $composableBuilder(
    column: $table.validUntil,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get notes => $composableBuilder(
    column: $table.notes,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get internalNotes => $composableBuilder(
    column: $table.internalNotes,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get revision => $composableBuilder(
    column: $table.revision,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get responsibleName => $composableBuilder(
    column: $table.responsibleName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get paymentTerms => $composableBuilder(
    column: $table.paymentTerms,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get approvedAt => $composableBuilder(
    column: $table.approvedAt,
    builder: (column) => ColumnFilters(column),
  );

  Expression<bool> legacyContractsRefs(
    Expression<bool> Function($$LegacyContractsTableFilterComposer f) f,
  ) {
    final $$LegacyContractsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.legacyContracts,
      getReferencedColumn: (t) => t.quoteId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$LegacyContractsTableFilterComposer(
            $db: $db,
            $table: $db.legacyContracts,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$LegacyQuotesTableOrderingComposer
    extends Composer<_$LegacyAppDatabaseV17, $LegacyQuotesTable> {
  $$LegacyQuotesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get number => $composableBuilder(
    column: $table.number,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get subtotalCents => $composableBuilder(
    column: $table.subtotalCents,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get discountCents => $composableBuilder(
    column: $table.discountCents,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get freightCents => $composableBuilder(
    column: $table.freightCents,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get totalCents => $composableBuilder(
    column: $table.totalCents,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get validUntil => $composableBuilder(
    column: $table.validUntil,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get notes => $composableBuilder(
    column: $table.notes,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get internalNotes => $composableBuilder(
    column: $table.internalNotes,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get revision => $composableBuilder(
    column: $table.revision,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get responsibleName => $composableBuilder(
    column: $table.responsibleName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get paymentTerms => $composableBuilder(
    column: $table.paymentTerms,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get approvedAt => $composableBuilder(
    column: $table.approvedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$LegacyQuotesTableAnnotationComposer
    extends Composer<_$LegacyAppDatabaseV17, $LegacyQuotesTable> {
  $$LegacyQuotesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get number =>
      $composableBuilder(column: $table.number, builder: (column) => column);

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<int> get subtotalCents => $composableBuilder(
    column: $table.subtotalCents,
    builder: (column) => column,
  );

  GeneratedColumn<int> get discountCents => $composableBuilder(
    column: $table.discountCents,
    builder: (column) => column,
  );

  GeneratedColumn<int> get freightCents => $composableBuilder(
    column: $table.freightCents,
    builder: (column) => column,
  );

  GeneratedColumn<int> get totalCents => $composableBuilder(
    column: $table.totalCents,
    builder: (column) => column,
  );

  GeneratedColumn<String> get validUntil => $composableBuilder(
    column: $table.validUntil,
    builder: (column) => column,
  );

  GeneratedColumn<String> get notes =>
      $composableBuilder(column: $table.notes, builder: (column) => column);

  GeneratedColumn<String> get internalNotes => $composableBuilder(
    column: $table.internalNotes,
    builder: (column) => column,
  );

  GeneratedColumn<int> get revision =>
      $composableBuilder(column: $table.revision, builder: (column) => column);

  GeneratedColumn<String> get responsibleName => $composableBuilder(
    column: $table.responsibleName,
    builder: (column) => column,
  );

  GeneratedColumn<String> get paymentTerms => $composableBuilder(
    column: $table.paymentTerms,
    builder: (column) => column,
  );

  GeneratedColumn<int> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<int> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<int> get approvedAt => $composableBuilder(
    column: $table.approvedAt,
    builder: (column) => column,
  );

  Expression<T> legacyContractsRefs<T extends Object>(
    Expression<T> Function($$LegacyContractsTableAnnotationComposer a) f,
  ) {
    final $$LegacyContractsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.legacyContracts,
      getReferencedColumn: (t) => t.quoteId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$LegacyContractsTableAnnotationComposer(
            $db: $db,
            $table: $db.legacyContracts,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$LegacyQuotesTableTableManager
    extends
        RootTableManager<
          _$LegacyAppDatabaseV17,
          $LegacyQuotesTable,
          LegacyQuoteRow,
          $$LegacyQuotesTableFilterComposer,
          $$LegacyQuotesTableOrderingComposer,
          $$LegacyQuotesTableAnnotationComposer,
          $$LegacyQuotesTableCreateCompanionBuilder,
          $$LegacyQuotesTableUpdateCompanionBuilder,
          (LegacyQuoteRow, $$LegacyQuotesTableReferences),
          LegacyQuoteRow,
          PrefetchHooks Function({bool legacyContractsRefs})
        > {
  $$LegacyQuotesTableTableManager(
    _$LegacyAppDatabaseV17 db,
    $LegacyQuotesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$LegacyQuotesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$LegacyQuotesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$LegacyQuotesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> number = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<int> subtotalCents = const Value.absent(),
                Value<int> discountCents = const Value.absent(),
                Value<int> freightCents = const Value.absent(),
                Value<int> totalCents = const Value.absent(),
                Value<String?> validUntil = const Value.absent(),
                Value<String?> notes = const Value.absent(),
                Value<String?> internalNotes = const Value.absent(),
                Value<int> revision = const Value.absent(),
                Value<String?> responsibleName = const Value.absent(),
                Value<String?> paymentTerms = const Value.absent(),
                Value<int> createdAt = const Value.absent(),
                Value<int> updatedAt = const Value.absent(),
                Value<int?> approvedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LegacyQuotesCompanion(
                id: id,
                number: number,
                status: status,
                subtotalCents: subtotalCents,
                discountCents: discountCents,
                freightCents: freightCents,
                totalCents: totalCents,
                validUntil: validUntil,
                notes: notes,
                internalNotes: internalNotes,
                revision: revision,
                responsibleName: responsibleName,
                paymentTerms: paymentTerms,
                createdAt: createdAt,
                updatedAt: updatedAt,
                approvedAt: approvedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String number,
                required String status,
                required int subtotalCents,
                required int discountCents,
                required int freightCents,
                required int totalCents,
                Value<String?> validUntil = const Value.absent(),
                Value<String?> notes = const Value.absent(),
                Value<String?> internalNotes = const Value.absent(),
                Value<int> revision = const Value.absent(),
                Value<String?> responsibleName = const Value.absent(),
                Value<String?> paymentTerms = const Value.absent(),
                required int createdAt,
                required int updatedAt,
                Value<int?> approvedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LegacyQuotesCompanion.insert(
                id: id,
                number: number,
                status: status,
                subtotalCents: subtotalCents,
                discountCents: discountCents,
                freightCents: freightCents,
                totalCents: totalCents,
                validUntil: validUntil,
                notes: notes,
                internalNotes: internalNotes,
                revision: revision,
                responsibleName: responsibleName,
                paymentTerms: paymentTerms,
                createdAt: createdAt,
                updatedAt: updatedAt,
                approvedAt: approvedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable(table),
                  $$LegacyQuotesTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({legacyContractsRefs = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [
                if (legacyContractsRefs) db.legacyContracts,
              ],
              addJoins: null,
              getPrefetchedDataCallback: (items) async {
                return [
                  if (legacyContractsRefs)
                    await $_getPrefetchedData<
                      LegacyQuoteRow,
                      $LegacyQuotesTable,
                      LegacyContractRow
                    >(
                      currentTable: table,
                      referencedTable: $$LegacyQuotesTableReferences
                          ._legacyContractsRefsTable(db),
                      managerFromTypedResult: (p0) =>
                          $$LegacyQuotesTableReferences(
                            db,
                            table,
                            p0,
                          ).legacyContractsRefs,
                      referencedItemsForCurrentItem: (item, referencedItems) =>
                          referencedItems.where((e) => e.quoteId == item.id),
                      typedResults: items,
                    ),
                ];
              },
            );
          },
        ),
      );
}

typedef $$LegacyQuotesTableProcessedTableManager =
    ProcessedTableManager<
      _$LegacyAppDatabaseV17,
      $LegacyQuotesTable,
      LegacyQuoteRow,
      $$LegacyQuotesTableFilterComposer,
      $$LegacyQuotesTableOrderingComposer,
      $$LegacyQuotesTableAnnotationComposer,
      $$LegacyQuotesTableCreateCompanionBuilder,
      $$LegacyQuotesTableUpdateCompanionBuilder,
      (LegacyQuoteRow, $$LegacyQuotesTableReferences),
      LegacyQuoteRow,
      PrefetchHooks Function({bool legacyContractsRefs})
    >;
typedef $$LegacyContractTemplatesTableCreateCompanionBuilder =
    LegacyContractTemplatesCompanion Function({
      required String id,
      required String name,
      Value<String?> description,
      required bool active,
      required int createdAt,
      required int updatedAt,
      Value<int> rowid,
    });
typedef $$LegacyContractTemplatesTableUpdateCompanionBuilder =
    LegacyContractTemplatesCompanion Function({
      Value<String> id,
      Value<String> name,
      Value<String?> description,
      Value<bool> active,
      Value<int> createdAt,
      Value<int> updatedAt,
      Value<int> rowid,
    });

final class $$LegacyContractTemplatesTableReferences
    extends
        BaseReferences<
          _$LegacyAppDatabaseV17,
          $LegacyContractTemplatesTable,
          LegacyContractTemplateRow
        > {
  $$LegacyContractTemplatesTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static MultiTypedResultKey<$LegacyContractsTable, List<LegacyContractRow>>
  _legacyContractsRefsTable(_$LegacyAppDatabaseV17 db) =>
      MultiTypedResultKey.fromTable(
        db.legacyContracts,
        aliasName: 'contract_templates__id__contracts__template_id',
      );

  $$LegacyContractsTableProcessedTableManager get legacyContractsRefs {
    final manager = $$LegacyContractsTableTableManager(
      $_db,
      $_db.legacyContracts,
    ).filter((f) => f.templateId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(
      _legacyContractsRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$LegacyContractTemplatesTableFilterComposer
    extends Composer<_$LegacyAppDatabaseV17, $LegacyContractTemplatesTable> {
  $$LegacyContractTemplatesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get description => $composableBuilder(
    column: $table.description,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get active => $composableBuilder(
    column: $table.active,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  Expression<bool> legacyContractsRefs(
    Expression<bool> Function($$LegacyContractsTableFilterComposer f) f,
  ) {
    final $$LegacyContractsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.legacyContracts,
      getReferencedColumn: (t) => t.templateId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$LegacyContractsTableFilterComposer(
            $db: $db,
            $table: $db.legacyContracts,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$LegacyContractTemplatesTableOrderingComposer
    extends Composer<_$LegacyAppDatabaseV17, $LegacyContractTemplatesTable> {
  $$LegacyContractTemplatesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get description => $composableBuilder(
    column: $table.description,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get active => $composableBuilder(
    column: $table.active,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$LegacyContractTemplatesTableAnnotationComposer
    extends Composer<_$LegacyAppDatabaseV17, $LegacyContractTemplatesTable> {
  $$LegacyContractTemplatesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get description => $composableBuilder(
    column: $table.description,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get active =>
      $composableBuilder(column: $table.active, builder: (column) => column);

  GeneratedColumn<int> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<int> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  Expression<T> legacyContractsRefs<T extends Object>(
    Expression<T> Function($$LegacyContractsTableAnnotationComposer a) f,
  ) {
    final $$LegacyContractsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.legacyContracts,
      getReferencedColumn: (t) => t.templateId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$LegacyContractsTableAnnotationComposer(
            $db: $db,
            $table: $db.legacyContracts,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$LegacyContractTemplatesTableTableManager
    extends
        RootTableManager<
          _$LegacyAppDatabaseV17,
          $LegacyContractTemplatesTable,
          LegacyContractTemplateRow,
          $$LegacyContractTemplatesTableFilterComposer,
          $$LegacyContractTemplatesTableOrderingComposer,
          $$LegacyContractTemplatesTableAnnotationComposer,
          $$LegacyContractTemplatesTableCreateCompanionBuilder,
          $$LegacyContractTemplatesTableUpdateCompanionBuilder,
          (LegacyContractTemplateRow, $$LegacyContractTemplatesTableReferences),
          LegacyContractTemplateRow,
          PrefetchHooks Function({bool legacyContractsRefs})
        > {
  $$LegacyContractTemplatesTableTableManager(
    _$LegacyAppDatabaseV17 db,
    $LegacyContractTemplatesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$LegacyContractTemplatesTableFilterComposer(
                $db: db,
                $table: table,
              ),
          createOrderingComposer: () =>
              $$LegacyContractTemplatesTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$LegacyContractTemplatesTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String?> description = const Value.absent(),
                Value<bool> active = const Value.absent(),
                Value<int> createdAt = const Value.absent(),
                Value<int> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LegacyContractTemplatesCompanion(
                id: id,
                name: name,
                description: description,
                active: active,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String name,
                Value<String?> description = const Value.absent(),
                required bool active,
                required int createdAt,
                required int updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => LegacyContractTemplatesCompanion.insert(
                id: id,
                name: name,
                description: description,
                active: active,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable(table),
                  $$LegacyContractTemplatesTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({legacyContractsRefs = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [
                if (legacyContractsRefs) db.legacyContracts,
              ],
              addJoins: null,
              getPrefetchedDataCallback: (items) async {
                return [
                  if (legacyContractsRefs)
                    await $_getPrefetchedData<
                      LegacyContractTemplateRow,
                      $LegacyContractTemplatesTable,
                      LegacyContractRow
                    >(
                      currentTable: table,
                      referencedTable: $$LegacyContractTemplatesTableReferences
                          ._legacyContractsRefsTable(db),
                      managerFromTypedResult: (p0) =>
                          $$LegacyContractTemplatesTableReferences(
                            db,
                            table,
                            p0,
                          ).legacyContractsRefs,
                      referencedItemsForCurrentItem: (item, referencedItems) =>
                          referencedItems.where((e) => e.templateId == item.id),
                      typedResults: items,
                    ),
                ];
              },
            );
          },
        ),
      );
}

typedef $$LegacyContractTemplatesTableProcessedTableManager =
    ProcessedTableManager<
      _$LegacyAppDatabaseV17,
      $LegacyContractTemplatesTable,
      LegacyContractTemplateRow,
      $$LegacyContractTemplatesTableFilterComposer,
      $$LegacyContractTemplatesTableOrderingComposer,
      $$LegacyContractTemplatesTableAnnotationComposer,
      $$LegacyContractTemplatesTableCreateCompanionBuilder,
      $$LegacyContractTemplatesTableUpdateCompanionBuilder,
      (LegacyContractTemplateRow, $$LegacyContractTemplatesTableReferences),
      LegacyContractTemplateRow,
      PrefetchHooks Function({bool legacyContractsRefs})
    >;
typedef $$LegacyContractsTableCreateCompanionBuilder =
    LegacyContractsCompanion Function({
      required String id,
      required String quoteId,
      Value<String?> templateId,
      required String contractNumber,
      required String status,
      Value<int?> generatedAt,
      Value<int?> sentAt,
      Value<int?> signedAt,
      Value<int?> expiresAt,
      Value<String?> filePath,
      required String notes,
      required int createdAt,
      required int updatedAt,
      Value<int> rowid,
    });
typedef $$LegacyContractsTableUpdateCompanionBuilder =
    LegacyContractsCompanion Function({
      Value<String> id,
      Value<String> quoteId,
      Value<String?> templateId,
      Value<String> contractNumber,
      Value<String> status,
      Value<int?> generatedAt,
      Value<int?> sentAt,
      Value<int?> signedAt,
      Value<int?> expiresAt,
      Value<String?> filePath,
      Value<String> notes,
      Value<int> createdAt,
      Value<int> updatedAt,
      Value<int> rowid,
    });

final class $$LegacyContractsTableReferences
    extends
        BaseReferences<
          _$LegacyAppDatabaseV17,
          $LegacyContractsTable,
          LegacyContractRow
        > {
  $$LegacyContractsTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $LegacyQuotesTable _quoteIdTable(_$LegacyAppDatabaseV17 db) =>
      db.legacyQuotes.createAlias('contracts__quote_id__quotes__id');

  $$LegacyQuotesTableProcessedTableManager get quoteId {
    final $_column = $_itemColumn<String>('quote_id')!;

    final manager = $$LegacyQuotesTableTableManager(
      $_db,
      $_db.legacyQuotes,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_quoteIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static $LegacyContractTemplatesTable _templateIdTable(
    _$LegacyAppDatabaseV17 db,
  ) => db.legacyContractTemplates.createAlias(
    'contracts__template_id__contract_templates__id',
  );

  $$LegacyContractTemplatesTableProcessedTableManager? get templateId {
    final $_column = $_itemColumn<String>('template_id');
    if ($_column == null) return null;
    final manager = $$LegacyContractTemplatesTableTableManager(
      $_db,
      $_db.legacyContractTemplates,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_templateIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static MultiTypedResultKey<
    $LegacyContractClausesTable,
    List<LegacyContractClauseRow>
  >
  _legacyContractClausesRefsTable(_$LegacyAppDatabaseV17 db) =>
      MultiTypedResultKey.fromTable(
        db.legacyContractClauses,
        aliasName: 'contracts__id__contract_clauses__contract_id',
      );

  $$LegacyContractClausesTableProcessedTableManager
  get legacyContractClausesRefs {
    final manager = $$LegacyContractClausesTableTableManager(
      $_db,
      $_db.legacyContractClauses,
    ).filter((f) => f.contractId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(
      _legacyContractClausesRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$LegacyContractsTableFilterComposer
    extends Composer<_$LegacyAppDatabaseV17, $LegacyContractsTable> {
  $$LegacyContractsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get contractNumber => $composableBuilder(
    column: $table.contractNumber,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get generatedAt => $composableBuilder(
    column: $table.generatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get sentAt => $composableBuilder(
    column: $table.sentAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get signedAt => $composableBuilder(
    column: $table.signedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get expiresAt => $composableBuilder(
    column: $table.expiresAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get filePath => $composableBuilder(
    column: $table.filePath,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get notes => $composableBuilder(
    column: $table.notes,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  $$LegacyQuotesTableFilterComposer get quoteId {
    final $$LegacyQuotesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.quoteId,
      referencedTable: $db.legacyQuotes,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$LegacyQuotesTableFilterComposer(
            $db: $db,
            $table: $db.legacyQuotes,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$LegacyContractTemplatesTableFilterComposer get templateId {
    final $$LegacyContractTemplatesTableFilterComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.templateId,
          referencedTable: $db.legacyContractTemplates,
          getReferencedColumn: (t) => t.id,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$LegacyContractTemplatesTableFilterComposer(
                $db: $db,
                $table: $db.legacyContractTemplates,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return composer;
  }

  Expression<bool> legacyContractClausesRefs(
    Expression<bool> Function($$LegacyContractClausesTableFilterComposer f) f,
  ) {
    final $$LegacyContractClausesTableFilterComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.id,
          referencedTable: $db.legacyContractClauses,
          getReferencedColumn: (t) => t.contractId,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$LegacyContractClausesTableFilterComposer(
                $db: $db,
                $table: $db.legacyContractClauses,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return f(composer);
  }
}

class $$LegacyContractsTableOrderingComposer
    extends Composer<_$LegacyAppDatabaseV17, $LegacyContractsTable> {
  $$LegacyContractsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get contractNumber => $composableBuilder(
    column: $table.contractNumber,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get generatedAt => $composableBuilder(
    column: $table.generatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get sentAt => $composableBuilder(
    column: $table.sentAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get signedAt => $composableBuilder(
    column: $table.signedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get expiresAt => $composableBuilder(
    column: $table.expiresAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get filePath => $composableBuilder(
    column: $table.filePath,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get notes => $composableBuilder(
    column: $table.notes,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  $$LegacyQuotesTableOrderingComposer get quoteId {
    final $$LegacyQuotesTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.quoteId,
      referencedTable: $db.legacyQuotes,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$LegacyQuotesTableOrderingComposer(
            $db: $db,
            $table: $db.legacyQuotes,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$LegacyContractTemplatesTableOrderingComposer get templateId {
    final $$LegacyContractTemplatesTableOrderingComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.templateId,
          referencedTable: $db.legacyContractTemplates,
          getReferencedColumn: (t) => t.id,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$LegacyContractTemplatesTableOrderingComposer(
                $db: $db,
                $table: $db.legacyContractTemplates,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return composer;
  }
}

class $$LegacyContractsTableAnnotationComposer
    extends Composer<_$LegacyAppDatabaseV17, $LegacyContractsTable> {
  $$LegacyContractsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get contractNumber => $composableBuilder(
    column: $table.contractNumber,
    builder: (column) => column,
  );

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<int> get generatedAt => $composableBuilder(
    column: $table.generatedAt,
    builder: (column) => column,
  );

  GeneratedColumn<int> get sentAt =>
      $composableBuilder(column: $table.sentAt, builder: (column) => column);

  GeneratedColumn<int> get signedAt =>
      $composableBuilder(column: $table.signedAt, builder: (column) => column);

  GeneratedColumn<int> get expiresAt =>
      $composableBuilder(column: $table.expiresAt, builder: (column) => column);

  GeneratedColumn<String> get filePath =>
      $composableBuilder(column: $table.filePath, builder: (column) => column);

  GeneratedColumn<String> get notes =>
      $composableBuilder(column: $table.notes, builder: (column) => column);

  GeneratedColumn<int> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<int> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  $$LegacyQuotesTableAnnotationComposer get quoteId {
    final $$LegacyQuotesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.quoteId,
      referencedTable: $db.legacyQuotes,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$LegacyQuotesTableAnnotationComposer(
            $db: $db,
            $table: $db.legacyQuotes,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$LegacyContractTemplatesTableAnnotationComposer get templateId {
    final $$LegacyContractTemplatesTableAnnotationComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.templateId,
          referencedTable: $db.legacyContractTemplates,
          getReferencedColumn: (t) => t.id,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$LegacyContractTemplatesTableAnnotationComposer(
                $db: $db,
                $table: $db.legacyContractTemplates,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return composer;
  }

  Expression<T> legacyContractClausesRefs<T extends Object>(
    Expression<T> Function($$LegacyContractClausesTableAnnotationComposer a) f,
  ) {
    final $$LegacyContractClausesTableAnnotationComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.id,
          referencedTable: $db.legacyContractClauses,
          getReferencedColumn: (t) => t.contractId,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$LegacyContractClausesTableAnnotationComposer(
                $db: $db,
                $table: $db.legacyContractClauses,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return f(composer);
  }
}

class $$LegacyContractsTableTableManager
    extends
        RootTableManager<
          _$LegacyAppDatabaseV17,
          $LegacyContractsTable,
          LegacyContractRow,
          $$LegacyContractsTableFilterComposer,
          $$LegacyContractsTableOrderingComposer,
          $$LegacyContractsTableAnnotationComposer,
          $$LegacyContractsTableCreateCompanionBuilder,
          $$LegacyContractsTableUpdateCompanionBuilder,
          (LegacyContractRow, $$LegacyContractsTableReferences),
          LegacyContractRow,
          PrefetchHooks Function({
            bool quoteId,
            bool templateId,
            bool legacyContractClausesRefs,
          })
        > {
  $$LegacyContractsTableTableManager(
    _$LegacyAppDatabaseV17 db,
    $LegacyContractsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$LegacyContractsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$LegacyContractsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$LegacyContractsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> quoteId = const Value.absent(),
                Value<String?> templateId = const Value.absent(),
                Value<String> contractNumber = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<int?> generatedAt = const Value.absent(),
                Value<int?> sentAt = const Value.absent(),
                Value<int?> signedAt = const Value.absent(),
                Value<int?> expiresAt = const Value.absent(),
                Value<String?> filePath = const Value.absent(),
                Value<String> notes = const Value.absent(),
                Value<int> createdAt = const Value.absent(),
                Value<int> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LegacyContractsCompanion(
                id: id,
                quoteId: quoteId,
                templateId: templateId,
                contractNumber: contractNumber,
                status: status,
                generatedAt: generatedAt,
                sentAt: sentAt,
                signedAt: signedAt,
                expiresAt: expiresAt,
                filePath: filePath,
                notes: notes,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String quoteId,
                Value<String?> templateId = const Value.absent(),
                required String contractNumber,
                required String status,
                Value<int?> generatedAt = const Value.absent(),
                Value<int?> sentAt = const Value.absent(),
                Value<int?> signedAt = const Value.absent(),
                Value<int?> expiresAt = const Value.absent(),
                Value<String?> filePath = const Value.absent(),
                required String notes,
                required int createdAt,
                required int updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => LegacyContractsCompanion.insert(
                id: id,
                quoteId: quoteId,
                templateId: templateId,
                contractNumber: contractNumber,
                status: status,
                generatedAt: generatedAt,
                sentAt: sentAt,
                signedAt: signedAt,
                expiresAt: expiresAt,
                filePath: filePath,
                notes: notes,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable(table),
                  $$LegacyContractsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback:
              ({
                quoteId = false,
                templateId = false,
                legacyContractClausesRefs = false,
              }) {
                return PrefetchHooks(
                  db: db,
                  explicitlyWatchedTables: [
                    if (legacyContractClausesRefs) db.legacyContractClauses,
                  ],
                  addJoins:
                      <
                        T extends TableManagerState<
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic
                        >
                      >(state) {
                        if (quoteId) {
                          state =
                              state.withJoin(
                                    currentTable: table,
                                    currentColumn: table.quoteId,
                                    referencedTable:
                                        $$LegacyContractsTableReferences
                                            ._quoteIdTable(db),
                                    referencedColumn:
                                        $$LegacyContractsTableReferences
                                            ._quoteIdTable(db)
                                            .id,
                                  )
                                  as T;
                        }
                        if (templateId) {
                          state =
                              state.withJoin(
                                    currentTable: table,
                                    currentColumn: table.templateId,
                                    referencedTable:
                                        $$LegacyContractsTableReferences
                                            ._templateIdTable(db),
                                    referencedColumn:
                                        $$LegacyContractsTableReferences
                                            ._templateIdTable(db)
                                            .id,
                                  )
                                  as T;
                        }

                        return state;
                      },
                  getPrefetchedDataCallback: (items) async {
                    return [
                      if (legacyContractClausesRefs)
                        await $_getPrefetchedData<
                          LegacyContractRow,
                          $LegacyContractsTable,
                          LegacyContractClauseRow
                        >(
                          currentTable: table,
                          referencedTable: $$LegacyContractsTableReferences
                              ._legacyContractClausesRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$LegacyContractsTableReferences(
                                db,
                                table,
                                p0,
                              ).legacyContractClausesRefs,
                          referencedItemsForCurrentItem:
                              (item, referencedItems) => referencedItems.where(
                                (e) => e.contractId == item.id,
                              ),
                          typedResults: items,
                        ),
                    ];
                  },
                );
              },
        ),
      );
}

typedef $$LegacyContractsTableProcessedTableManager =
    ProcessedTableManager<
      _$LegacyAppDatabaseV17,
      $LegacyContractsTable,
      LegacyContractRow,
      $$LegacyContractsTableFilterComposer,
      $$LegacyContractsTableOrderingComposer,
      $$LegacyContractsTableAnnotationComposer,
      $$LegacyContractsTableCreateCompanionBuilder,
      $$LegacyContractsTableUpdateCompanionBuilder,
      (LegacyContractRow, $$LegacyContractsTableReferences),
      LegacyContractRow,
      PrefetchHooks Function({
        bool quoteId,
        bool templateId,
        bool legacyContractClausesRefs,
      })
    >;
typedef $$LegacyContractClauseLibraryTableCreateCompanionBuilder =
    LegacyContractClauseLibraryCompanion Function({
      required String id,
      required String title,
      required String content,
      Value<bool> active,
      required int position,
      required int createdAt,
      required int updatedAt,
      Value<int> rowid,
    });
typedef $$LegacyContractClauseLibraryTableUpdateCompanionBuilder =
    LegacyContractClauseLibraryCompanion Function({
      Value<String> id,
      Value<String> title,
      Value<String> content,
      Value<bool> active,
      Value<int> position,
      Value<int> createdAt,
      Value<int> updatedAt,
      Value<int> rowid,
    });

final class $$LegacyContractClauseLibraryTableReferences
    extends
        BaseReferences<
          _$LegacyAppDatabaseV17,
          $LegacyContractClauseLibraryTable,
          LegacyContractClauseLibraryRow
        > {
  $$LegacyContractClauseLibraryTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static MultiTypedResultKey<
    $LegacyContractClausesTable,
    List<LegacyContractClauseRow>
  >
  _legacyContractClausesRefsTable(_$LegacyAppDatabaseV17 db) =>
      MultiTypedResultKey.fromTable(
        db.legacyContractClauses,
        aliasName:
            'contract_clause_library__id__contract_clauses__source_library_id',
      );

  $$LegacyContractClausesTableProcessedTableManager
  get legacyContractClausesRefs {
    final manager =
        $$LegacyContractClausesTableTableManager(
          $_db,
          $_db.legacyContractClauses,
        ).filter(
          (f) => f.sourceLibraryId.id.sqlEquals($_itemColumn<String>('id')!),
        );

    final cache = $_typedResult.readTableOrNull(
      _legacyContractClausesRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$LegacyContractClauseLibraryTableFilterComposer
    extends
        Composer<_$LegacyAppDatabaseV17, $LegacyContractClauseLibraryTable> {
  $$LegacyContractClauseLibraryTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get content => $composableBuilder(
    column: $table.content,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get active => $composableBuilder(
    column: $table.active,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get position => $composableBuilder(
    column: $table.position,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  Expression<bool> legacyContractClausesRefs(
    Expression<bool> Function($$LegacyContractClausesTableFilterComposer f) f,
  ) {
    final $$LegacyContractClausesTableFilterComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.id,
          referencedTable: $db.legacyContractClauses,
          getReferencedColumn: (t) => t.sourceLibraryId,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$LegacyContractClausesTableFilterComposer(
                $db: $db,
                $table: $db.legacyContractClauses,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return f(composer);
  }
}

class $$LegacyContractClauseLibraryTableOrderingComposer
    extends
        Composer<_$LegacyAppDatabaseV17, $LegacyContractClauseLibraryTable> {
  $$LegacyContractClauseLibraryTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get content => $composableBuilder(
    column: $table.content,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get active => $composableBuilder(
    column: $table.active,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get position => $composableBuilder(
    column: $table.position,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$LegacyContractClauseLibraryTableAnnotationComposer
    extends
        Composer<_$LegacyAppDatabaseV17, $LegacyContractClauseLibraryTable> {
  $$LegacyContractClauseLibraryTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<String> get content =>
      $composableBuilder(column: $table.content, builder: (column) => column);

  GeneratedColumn<bool> get active =>
      $composableBuilder(column: $table.active, builder: (column) => column);

  GeneratedColumn<int> get position =>
      $composableBuilder(column: $table.position, builder: (column) => column);

  GeneratedColumn<int> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<int> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  Expression<T> legacyContractClausesRefs<T extends Object>(
    Expression<T> Function($$LegacyContractClausesTableAnnotationComposer a) f,
  ) {
    final $$LegacyContractClausesTableAnnotationComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.id,
          referencedTable: $db.legacyContractClauses,
          getReferencedColumn: (t) => t.sourceLibraryId,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$LegacyContractClausesTableAnnotationComposer(
                $db: $db,
                $table: $db.legacyContractClauses,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return f(composer);
  }
}

class $$LegacyContractClauseLibraryTableTableManager
    extends
        RootTableManager<
          _$LegacyAppDatabaseV17,
          $LegacyContractClauseLibraryTable,
          LegacyContractClauseLibraryRow,
          $$LegacyContractClauseLibraryTableFilterComposer,
          $$LegacyContractClauseLibraryTableOrderingComposer,
          $$LegacyContractClauseLibraryTableAnnotationComposer,
          $$LegacyContractClauseLibraryTableCreateCompanionBuilder,
          $$LegacyContractClauseLibraryTableUpdateCompanionBuilder,
          (
            LegacyContractClauseLibraryRow,
            $$LegacyContractClauseLibraryTableReferences,
          ),
          LegacyContractClauseLibraryRow,
          PrefetchHooks Function({bool legacyContractClausesRefs})
        > {
  $$LegacyContractClauseLibraryTableTableManager(
    _$LegacyAppDatabaseV17 db,
    $LegacyContractClauseLibraryTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$LegacyContractClauseLibraryTableFilterComposer(
                $db: db,
                $table: table,
              ),
          createOrderingComposer: () =>
              $$LegacyContractClauseLibraryTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$LegacyContractClauseLibraryTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> title = const Value.absent(),
                Value<String> content = const Value.absent(),
                Value<bool> active = const Value.absent(),
                Value<int> position = const Value.absent(),
                Value<int> createdAt = const Value.absent(),
                Value<int> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LegacyContractClauseLibraryCompanion(
                id: id,
                title: title,
                content: content,
                active: active,
                position: position,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String title,
                required String content,
                Value<bool> active = const Value.absent(),
                required int position,
                required int createdAt,
                required int updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => LegacyContractClauseLibraryCompanion.insert(
                id: id,
                title: title,
                content: content,
                active: active,
                position: position,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable(table),
                  $$LegacyContractClauseLibraryTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({legacyContractClausesRefs = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [
                if (legacyContractClausesRefs) db.legacyContractClauses,
              ],
              addJoins: null,
              getPrefetchedDataCallback: (items) async {
                return [
                  if (legacyContractClausesRefs)
                    await $_getPrefetchedData<
                      LegacyContractClauseLibraryRow,
                      $LegacyContractClauseLibraryTable,
                      LegacyContractClauseRow
                    >(
                      currentTable: table,
                      referencedTable:
                          $$LegacyContractClauseLibraryTableReferences
                              ._legacyContractClausesRefsTable(db),
                      managerFromTypedResult: (p0) =>
                          $$LegacyContractClauseLibraryTableReferences(
                            db,
                            table,
                            p0,
                          ).legacyContractClausesRefs,
                      referencedItemsForCurrentItem: (item, referencedItems) =>
                          referencedItems.where(
                            (e) => e.sourceLibraryId == item.id,
                          ),
                      typedResults: items,
                    ),
                ];
              },
            );
          },
        ),
      );
}

typedef $$LegacyContractClauseLibraryTableProcessedTableManager =
    ProcessedTableManager<
      _$LegacyAppDatabaseV17,
      $LegacyContractClauseLibraryTable,
      LegacyContractClauseLibraryRow,
      $$LegacyContractClauseLibraryTableFilterComposer,
      $$LegacyContractClauseLibraryTableOrderingComposer,
      $$LegacyContractClauseLibraryTableAnnotationComposer,
      $$LegacyContractClauseLibraryTableCreateCompanionBuilder,
      $$LegacyContractClauseLibraryTableUpdateCompanionBuilder,
      (
        LegacyContractClauseLibraryRow,
        $$LegacyContractClauseLibraryTableReferences,
      ),
      LegacyContractClauseLibraryRow,
      PrefetchHooks Function({bool legacyContractClausesRefs})
    >;
typedef $$LegacyContractClausesTableCreateCompanionBuilder =
    LegacyContractClausesCompanion Function({
      required String id,
      required String contractId,
      Value<String?> sourceLibraryId,
      required int position,
      required String title,
      required String content,
      Value<bool> editedFromLibrary,
      required int createdAt,
      required int updatedAt,
      Value<int> rowid,
    });
typedef $$LegacyContractClausesTableUpdateCompanionBuilder =
    LegacyContractClausesCompanion Function({
      Value<String> id,
      Value<String> contractId,
      Value<String?> sourceLibraryId,
      Value<int> position,
      Value<String> title,
      Value<String> content,
      Value<bool> editedFromLibrary,
      Value<int> createdAt,
      Value<int> updatedAt,
      Value<int> rowid,
    });

final class $$LegacyContractClausesTableReferences
    extends
        BaseReferences<
          _$LegacyAppDatabaseV17,
          $LegacyContractClausesTable,
          LegacyContractClauseRow
        > {
  $$LegacyContractClausesTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $LegacyContractsTable _contractIdTable(_$LegacyAppDatabaseV17 db) => db
      .legacyContracts
      .createAlias('contract_clauses__contract_id__contracts__id');

  $$LegacyContractsTableProcessedTableManager get contractId {
    final $_column = $_itemColumn<String>('contract_id')!;

    final manager = $$LegacyContractsTableTableManager(
      $_db,
      $_db.legacyContracts,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_contractIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static $LegacyContractClauseLibraryTable _sourceLibraryIdTable(
    _$LegacyAppDatabaseV17 db,
  ) => db.legacyContractClauseLibrary.createAlias(
    'contract_clauses__source_library_id__contract_clause_library__id',
  );

  $$LegacyContractClauseLibraryTableProcessedTableManager? get sourceLibraryId {
    final $_column = $_itemColumn<String>('source_library_id');
    if ($_column == null) return null;
    final manager = $$LegacyContractClauseLibraryTableTableManager(
      $_db,
      $_db.legacyContractClauseLibrary,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_sourceLibraryIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$LegacyContractClausesTableFilterComposer
    extends Composer<_$LegacyAppDatabaseV17, $LegacyContractClausesTable> {
  $$LegacyContractClausesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get position => $composableBuilder(
    column: $table.position,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get content => $composableBuilder(
    column: $table.content,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get editedFromLibrary => $composableBuilder(
    column: $table.editedFromLibrary,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  $$LegacyContractsTableFilterComposer get contractId {
    final $$LegacyContractsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.contractId,
      referencedTable: $db.legacyContracts,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$LegacyContractsTableFilterComposer(
            $db: $db,
            $table: $db.legacyContracts,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$LegacyContractClauseLibraryTableFilterComposer get sourceLibraryId {
    final $$LegacyContractClauseLibraryTableFilterComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.sourceLibraryId,
          referencedTable: $db.legacyContractClauseLibrary,
          getReferencedColumn: (t) => t.id,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$LegacyContractClauseLibraryTableFilterComposer(
                $db: $db,
                $table: $db.legacyContractClauseLibrary,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return composer;
  }
}

class $$LegacyContractClausesTableOrderingComposer
    extends Composer<_$LegacyAppDatabaseV17, $LegacyContractClausesTable> {
  $$LegacyContractClausesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get position => $composableBuilder(
    column: $table.position,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get content => $composableBuilder(
    column: $table.content,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get editedFromLibrary => $composableBuilder(
    column: $table.editedFromLibrary,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  $$LegacyContractsTableOrderingComposer get contractId {
    final $$LegacyContractsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.contractId,
      referencedTable: $db.legacyContracts,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$LegacyContractsTableOrderingComposer(
            $db: $db,
            $table: $db.legacyContracts,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$LegacyContractClauseLibraryTableOrderingComposer get sourceLibraryId {
    final $$LegacyContractClauseLibraryTableOrderingComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.sourceLibraryId,
          referencedTable: $db.legacyContractClauseLibrary,
          getReferencedColumn: (t) => t.id,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$LegacyContractClauseLibraryTableOrderingComposer(
                $db: $db,
                $table: $db.legacyContractClauseLibrary,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return composer;
  }
}

class $$LegacyContractClausesTableAnnotationComposer
    extends Composer<_$LegacyAppDatabaseV17, $LegacyContractClausesTable> {
  $$LegacyContractClausesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get position =>
      $composableBuilder(column: $table.position, builder: (column) => column);

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<String> get content =>
      $composableBuilder(column: $table.content, builder: (column) => column);

  GeneratedColumn<bool> get editedFromLibrary => $composableBuilder(
    column: $table.editedFromLibrary,
    builder: (column) => column,
  );

  GeneratedColumn<int> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<int> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  $$LegacyContractsTableAnnotationComposer get contractId {
    final $$LegacyContractsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.contractId,
      referencedTable: $db.legacyContracts,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$LegacyContractsTableAnnotationComposer(
            $db: $db,
            $table: $db.legacyContracts,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$LegacyContractClauseLibraryTableAnnotationComposer get sourceLibraryId {
    final $$LegacyContractClauseLibraryTableAnnotationComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.sourceLibraryId,
          referencedTable: $db.legacyContractClauseLibrary,
          getReferencedColumn: (t) => t.id,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$LegacyContractClauseLibraryTableAnnotationComposer(
                $db: $db,
                $table: $db.legacyContractClauseLibrary,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return composer;
  }
}

class $$LegacyContractClausesTableTableManager
    extends
        RootTableManager<
          _$LegacyAppDatabaseV17,
          $LegacyContractClausesTable,
          LegacyContractClauseRow,
          $$LegacyContractClausesTableFilterComposer,
          $$LegacyContractClausesTableOrderingComposer,
          $$LegacyContractClausesTableAnnotationComposer,
          $$LegacyContractClausesTableCreateCompanionBuilder,
          $$LegacyContractClausesTableUpdateCompanionBuilder,
          (LegacyContractClauseRow, $$LegacyContractClausesTableReferences),
          LegacyContractClauseRow,
          PrefetchHooks Function({bool contractId, bool sourceLibraryId})
        > {
  $$LegacyContractClausesTableTableManager(
    _$LegacyAppDatabaseV17 db,
    $LegacyContractClausesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$LegacyContractClausesTableFilterComposer(
                $db: db,
                $table: table,
              ),
          createOrderingComposer: () =>
              $$LegacyContractClausesTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$LegacyContractClausesTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> contractId = const Value.absent(),
                Value<String?> sourceLibraryId = const Value.absent(),
                Value<int> position = const Value.absent(),
                Value<String> title = const Value.absent(),
                Value<String> content = const Value.absent(),
                Value<bool> editedFromLibrary = const Value.absent(),
                Value<int> createdAt = const Value.absent(),
                Value<int> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LegacyContractClausesCompanion(
                id: id,
                contractId: contractId,
                sourceLibraryId: sourceLibraryId,
                position: position,
                title: title,
                content: content,
                editedFromLibrary: editedFromLibrary,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String contractId,
                Value<String?> sourceLibraryId = const Value.absent(),
                required int position,
                required String title,
                required String content,
                Value<bool> editedFromLibrary = const Value.absent(),
                required int createdAt,
                required int updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => LegacyContractClausesCompanion.insert(
                id: id,
                contractId: contractId,
                sourceLibraryId: sourceLibraryId,
                position: position,
                title: title,
                content: content,
                editedFromLibrary: editedFromLibrary,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable(table),
                  $$LegacyContractClausesTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback:
              ({contractId = false, sourceLibraryId = false}) {
                return PrefetchHooks(
                  db: db,
                  explicitlyWatchedTables: [],
                  addJoins:
                      <
                        T extends TableManagerState<
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic
                        >
                      >(state) {
                        if (contractId) {
                          state =
                              state.withJoin(
                                    currentTable: table,
                                    currentColumn: table.contractId,
                                    referencedTable:
                                        $$LegacyContractClausesTableReferences
                                            ._contractIdTable(db),
                                    referencedColumn:
                                        $$LegacyContractClausesTableReferences
                                            ._contractIdTable(db)
                                            .id,
                                  )
                                  as T;
                        }
                        if (sourceLibraryId) {
                          state =
                              state.withJoin(
                                    currentTable: table,
                                    currentColumn: table.sourceLibraryId,
                                    referencedTable:
                                        $$LegacyContractClausesTableReferences
                                            ._sourceLibraryIdTable(db),
                                    referencedColumn:
                                        $$LegacyContractClausesTableReferences
                                            ._sourceLibraryIdTable(db)
                                            .id,
                                  )
                                  as T;
                        }

                        return state;
                      },
                  getPrefetchedDataCallback: (items) async {
                    return [];
                  },
                );
              },
        ),
      );
}

typedef $$LegacyContractClausesTableProcessedTableManager =
    ProcessedTableManager<
      _$LegacyAppDatabaseV17,
      $LegacyContractClausesTable,
      LegacyContractClauseRow,
      $$LegacyContractClausesTableFilterComposer,
      $$LegacyContractClausesTableOrderingComposer,
      $$LegacyContractClausesTableAnnotationComposer,
      $$LegacyContractClausesTableCreateCompanionBuilder,
      $$LegacyContractClausesTableUpdateCompanionBuilder,
      (LegacyContractClauseRow, $$LegacyContractClausesTableReferences),
      LegacyContractClauseRow,
      PrefetchHooks Function({bool contractId, bool sourceLibraryId})
    >;

class $LegacyAppDatabaseV17Manager {
  final _$LegacyAppDatabaseV17 _db;
  $LegacyAppDatabaseV17Manager(this._db);
  $$LegacyQuotesTableTableManager get legacyQuotes =>
      $$LegacyQuotesTableTableManager(_db, _db.legacyQuotes);
  $$LegacyContractTemplatesTableTableManager get legacyContractTemplates =>
      $$LegacyContractTemplatesTableTableManager(
        _db,
        _db.legacyContractTemplates,
      );
  $$LegacyContractsTableTableManager get legacyContracts =>
      $$LegacyContractsTableTableManager(_db, _db.legacyContracts);
  $$LegacyContractClauseLibraryTableTableManager
  get legacyContractClauseLibrary =>
      $$LegacyContractClauseLibraryTableTableManager(
        _db,
        _db.legacyContractClauseLibrary,
      );
  $$LegacyContractClausesTableTableManager get legacyContractClauses =>
      $$LegacyContractClausesTableTableManager(_db, _db.legacyContractClauses);
}
