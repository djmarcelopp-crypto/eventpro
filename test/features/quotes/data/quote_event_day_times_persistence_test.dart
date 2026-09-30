// CP-3 (v36) — persistência dos horários por dia.
//
// Estes testes provam o que a auditoria prometeu à compatibilidade:
// 1. um evento POR DIA volta do banco com os mesmos dias e o mesmo modo;
// 2. um evento CONTÍNUO (o legado, e o caso do casamento que atravessa a
//    meia-noite) grava modo nulo e nenhuma linha — byte-for-byte o de antes;
// 3. editar remove as linhas que deixaram de existir (substituição integral,
//    não acumulação);
// 4. a fotografia do contrato é uma cópia PROFUNDA — mexer no orçamento vivo
//    depois de congelar não pode alterar o contrato.
import 'package:drift/native.dart';
import 'package:eventpro/core/database/app_database.dart';
import 'package:eventpro/features/contracts/data/repositories/drift_contract_event_snapshot_repository.dart';
import 'package:eventpro/features/contracts/data/repositories/drift_contract_repository.dart';
import 'package:eventpro/features/contracts/models/contract.dart';
import 'package:eventpro/features/contracts/models/contract_event_day_time.dart';
import 'package:eventpro/features/contracts/models/contract_status.dart';
import 'package:eventpro/features/contracts/utils/contract_event_snapshot_freezer.dart';
import 'package:eventpro/features/quotes/data/repositories/drift_quote_repository.dart';
import 'package:eventpro/features/quotes/models/event_day_times_mode.dart';
import 'package:eventpro/features/quotes/models/quote.dart';
import 'package:eventpro/features/quotes/models/quote_client_snapshot.dart';
import 'package:eventpro/features/quotes/models/quote_client_type.dart';
import 'package:eventpro/features/quotes/models/quote_event_day_time.dart';
import 'package:eventpro/features/quotes/models/quote_event_snapshot.dart';
import 'package:eventpro/features/quotes/models/quote_line_item.dart';
import 'package:eventpro/features/quotes/models/quote_status.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase database;
  late DriftQuoteRepository quoteRepository;

  setUp(() {
    database = AppDatabase(NativeDatabase.memory());
    quoteRepository = DriftQuoteRepository(database);
  });

  tearDown(() async {
    await database.close();
  });

  Quote buildQuote({
    String id = 'quote-1',
    QuoteEventSnapshot event = const QuoteEventSnapshot(
      name: 'Casamento Aurora',
      date: null,
    ),
  }) {
    return Quote(
      id: id,
      number: 'IGNORED',
      status: QuoteStatus.approved,
      clientSnapshot: const QuoteClientSnapshot(
        sourceClientId: 'client-1',
        type: QuoteClientType.individual,
        displayName: 'Maria Silva',
      ),
      eventSnapshot: event,
      items: [
        QuoteLineItem(
          catalogItemId: 'item-1',
          name: 'Caixa de som',
          unit: 'Unidade',
          quantity: 1,
          unitPriceCents: 15000,
          lineTotalCents: 15000,
        ),
      ],
      subtotalCents: 15000,
      discountCents: 0,
      freightCents: 0,
      totalCents: 15000,
      statusHistory: const [],
      createdAt: DateTime(2026, 9, 30),
      updatedAt: DateTime(2026, 9, 30),
    );
  }

  /// Evento de 3 dias com programação própria — o caso do congresso, que é o
  /// que a v36 existe para atender.
  QuoteEventSnapshot congressEvent() {
    return QuoteEventSnapshot(
      name: 'Congresso',
      date: DateTime(2026, 11, 7),
      endDate: DateTime(2026, 11, 9),
      startTime: '09:00',
      endTime: '18:00',
      dayTimesMode: EventDayTimesMode.perDay,
      dayTimes: [
        QuoteEventDayTime(
          date: DateTime(2026, 11, 8),
          startTime: '10:00',
          endTime: '16:00',
        ),
        QuoteEventDayTime(
          date: DateTime(2026, 11, 9),
          startTime: '08:00',
          endTime: '12:00',
        ),
      ],
    );
  }

  group('QuoteRepository — round trip dos horários por dia', () {
    test('evento por dia volta com modo e dias idênticos', () async {
      await quoteRepository.insert(buildQuote(event: congressEvent()));

      final loaded = await quoteRepository.findById('quote-1');
      final event = loaded!.eventSnapshot;

      expect(event.dayTimesMode, EventDayTimesMode.perDay);
      expect(event.usesPerDayTimes, isTrue);
      expect(
        event.dayTimes,
        equals([
          QuoteEventDayTime(
            date: DateTime(2026, 11, 8),
            startTime: '10:00',
            endTime: '16:00',
          ),
          QuoteEventDayTime(
            date: DateTime(2026, 11, 9),
            startTime: '08:00',
            endTime: '12:00',
          ),
        ]),
        reason: 'os dias voltam em ordem cronológica e sem alteração',
      );
    });

    test('a faixa de datas multi-dia continua intacta ao lado dos dias', () async {
      await quoteRepository.insert(buildQuote(event: congressEvent()));

      final loaded = await quoteRepository.findById('quote-1');

      expect(loaded!.eventSnapshot.date, DateTime(2026, 11, 7));
      expect(loaded.eventSnapshot.endDate, DateTime(2026, 11, 9));
      expect(loaded.eventSnapshot.isMultiDay, isTrue);
    });

    test('evento contínuo (legado) grava modo nulo e ZERO linhas', () async {
      await quoteRepository.insert(
        buildQuote(
          event: QuoteEventSnapshot(
            name: 'Casamento Aurora',
            date: DateTime(2026, 11, 7),
            endDate: DateTime(2026, 11, 8),
            startTime: '18:00',
            endTime: '02:00',
          ),
        ),
      );

      final loaded = await quoteRepository.findById('quote-1');
      final event = loaded!.eventSnapshot;

      expect(
        event.dayTimesMode,
        isNull,
        reason:
            'o casamento que atravessa a meia-noite é UM compromisso '
            'contínuo: gravar `per_day` o transformaria em duas noites',
      );
      expect(event.dayTimes, isEmpty);

      // E nenhuma linha foi criada no banco, apesar do evento ser multi-dia.
      final rows = await database
          .customSelect('SELECT COUNT(*) AS total FROM quote_event_day_times')
          .getSingle();
      expect(rows.read<int>('total'), 0);
    });

    test('insert e listAll concordam sobre os dias', () async {
      await quoteRepository.insert(buildQuote(event: congressEvent()));

      final all = await quoteRepository.listAll();

      expect(all, hasLength(1));
      expect(all.first.eventSnapshot.dayTimes, hasLength(2));
      expect(
        all.first.eventSnapshot.dayTimesMode,
        EventDayTimesMode.perDay,
      );
    });

    test('update SUBSTITUI os dias — um dia removido não sobrevive', () async {
      final inserted = await quoteRepository.insert(
        buildQuote(event: congressEvent()),
      );

      // Reescreve o evento com UM único dia próprio: o dia 09 sai da coleção.
      await quoteRepository.update(
        inserted.copyWith(
          eventSnapshot: QuoteEventSnapshot(
            name: 'Congresso',
            date: DateTime(2026, 11, 7),
            endDate: DateTime(2026, 11, 9),
            startTime: '09:00',
            endTime: '18:00',
            dayTimesMode: EventDayTimesMode.perDay,
            dayTimes: [
              QuoteEventDayTime(
                date: DateTime(2026, 11, 8),
                startTime: '10:00',
                endTime: '16:00',
              ),
            ],
          ),
        ),
      );

      final loaded = await quoteRepository.findById('quote-1');

      expect(
        loaded!.eventSnapshot.dayTimes,
        hasLength(1),
        reason:
            'sem o delete prévio, o dia 09 ficaria no banco para sempre e o '
            'evento recuperaria um horário que o usuário apagou',
      );
      expect(loaded.eventSnapshot.dayTimes.first.date, DateTime(2026, 11, 8));
    });

    test('update pode voltar de por dia para contínuo (limpa modo e linhas)', () async {
      final inserted = await quoteRepository.insert(
        buildQuote(event: congressEvent()),
      );

      await quoteRepository.update(
        inserted.copyWith(
          eventSnapshot: QuoteEventSnapshot(
            name: 'Congresso',
            date: DateTime(2026, 11, 7),
            endDate: DateTime(2026, 11, 9),
            startTime: '09:00',
            endTime: '18:00',
          ),
        ),
      );

      final loaded = await quoteRepository.findById('quote-1');

      expect(loaded!.eventSnapshot.dayTimesMode, isNull);
      expect(loaded.eventSnapshot.dayTimes, isEmpty);

      final rows = await database
          .customSelect('SELECT COUNT(*) AS total FROM quote_event_day_times')
          .getSingle();
      expect(rows.read<int>('total'), 0);
    });
  });

  group('ContractEventSnapshotFreezer — congelamento profundo', () {
    test('copia modo e dias do orçamento', () {
      final frozen = const ContractEventSnapshotFreezer().freeze(
        contractId: 'contract-1',
        event: congressEvent(),
        frozenAt: DateTime(2026, 9, 30),
      );

      expect(frozen.dayTimesMode, EventDayTimesMode.perDay);
      expect(frozen.dayTimes, hasLength(2));
      expect(frozen.dayTimes.first.startTime, '10:00');
    });

    test('a fotografia NÃO acompanha mudanças posteriores no orçamento', () {
      final event = congressEvent();
      final frozen = const ContractEventSnapshotFreezer().freeze(
        contractId: 'contract-1',
        event: event,
        frozenAt: DateTime(2026, 9, 30),
      );

      // O orçamento é editado depois do congelamento: o horário do dia 09
      // muda e um dia novo entra na lista viva.
      event.dayTimes[0] = QuoteEventDayTime(
        date: DateTime(2026, 11, 8),
        startTime: '23:00',
        endTime: '23:30',
      );
      event.dayTimes.add(
        QuoteEventDayTime(
          date: DateTime(2026, 11, 10),
          startTime: '07:00',
          endTime: '09:00',
        ),
      );

      expect(
        frozen.dayTimes,
        hasLength(2),
        reason:
            'a cópia precisa ser PROFUNDA: compartilhar a lista deixaria o '
            'contrato mudar junto com o orçamento',
      );
      expect(frozen.dayTimes.first.startTime, '10:00');
      expect(
        () => frozen.dayTimes.add(
          ContractEventDayTime(date: DateTime(2026, 11, 11)),
        ),
        throwsUnsupportedError,
        reason: 'a coleção congelada é imutável',
      );
    });
  });

  group('ContractEventSnapshotRepository — round trip do congelado', () {
    late DriftContractEventSnapshotRepository snapshotRepository;
    late DriftContractRepository contractRepository;

    setUp(() {
      snapshotRepository = DriftContractEventSnapshotRepository(database);
      contractRepository = DriftContractRepository(database);
    });

    Future<void> insertContract(String quoteId) async {
      final now = DateTime(2026, 9, 30);
      await contractRepository.insert(
        Contract(
          id: 'contract-1',
          quoteId: quoteId,
          contractNumber: 'CT-2026-0001',
          status: ContractStatus.draft,
          notes: '',
          createdAt: now,
          updatedAt: now,
        ),
      );
    }

    test('modo e dias congelados voltam idênticos', () async {
      await quoteRepository.insert(buildQuote(event: congressEvent()));
      await insertContract('quote-1');

      final frozen = const ContractEventSnapshotFreezer().freeze(
        contractId: 'contract-1',
        event: congressEvent(),
        frozenAt: DateTime(2026, 9, 30),
      );
      await snapshotRepository.insert(frozen);

      final loaded = await snapshotRepository.findByContractId('contract-1');

      expect(loaded!.dayTimesMode, EventDayTimesMode.perDay);
      expect(
        loaded.dayTimes,
        equals([
          ContractEventDayTime(
            date: DateTime(2026, 11, 8),
            startTime: '10:00',
            endTime: '16:00',
          ),
          ContractEventDayTime(
            date: DateTime(2026, 11, 9),
            startTime: '08:00',
            endTime: '12:00',
          ),
        ]),
      );
    });

    test('fotografia contínua grava modo nulo e nenhuma linha', () async {
      await quoteRepository.insert(buildQuote());
      await insertContract('quote-1');

      await snapshotRepository.insert(
        const ContractEventSnapshotFreezer().freeze(
          contractId: 'contract-1',
          event: QuoteEventSnapshot(
            name: 'Casamento Aurora',
            date: DateTime(2026, 11, 7),
            endDate: DateTime(2026, 11, 8),
            startTime: '18:00',
            endTime: '02:00',
          ),
          frozenAt: DateTime(2026, 9, 30),
        ),
      );

      final loaded = await snapshotRepository.findByContractId('contract-1');

      expect(loaded!.dayTimesMode, isNull);
      expect(loaded.dayTimes, isEmpty);
    });
  });
}
