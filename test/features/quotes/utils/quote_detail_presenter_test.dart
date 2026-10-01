import 'package:flutter_test/flutter_test.dart';
import 'package:eventpro/features/quotes/models/event_day_times_mode.dart';
import 'package:eventpro/features/quotes/models/quote_client_snapshot.dart';
import 'package:eventpro/features/quotes/models/quote_client_type.dart';
import 'package:eventpro/features/quotes/models/quote_company_capture_status.dart';
import 'package:eventpro/features/quotes/models/quote_company_snapshot.dart';
import 'package:eventpro/features/quotes/models/quote_event_day_time.dart';
import 'package:eventpro/features/quotes/models/quote_event_snapshot.dart';
import 'package:eventpro/features/quotes/models/quote_pix_key_type.dart';
import 'package:eventpro/features/quotes/utils/quote_detail_presenter.dart';

import '../quotes_test_helpers.dart';

void main() {
  group('QuoteDetailPresenter.formatPrimaryContact', () {
    test('formata WhatsApp com 13 dígitos e DDI 55', () {
      const client = QuoteClientSnapshot(
        type: QuoteClientType.individual,
        displayName: 'Cliente',
        whatsApp: '5567981495959',
      );

      expect(
        QuoteDetailPresenter.formatPrimaryContact(client),
        '+55 (67) 98149-5959',
      );
      expect(client.whatsApp, '5567981495959');
    });

    test('formata celular nacional com 11 dígitos', () {
      const client = QuoteClientSnapshot(
        type: QuoteClientType.individual,
        displayName: 'Cliente',
        phone: '67981495959',
      );

      expect(
        QuoteDetailPresenter.formatPrimaryContact(client),
        '(67) 98149-5959',
      );
      expect(client.phone, '67981495959');
    });

    test('formata telefone fixo com 10 dígitos', () {
      const client = QuoteClientSnapshot(
        type: QuoteClientType.individual,
        displayName: 'Cliente',
        phone: '6732321234',
      );

      expect(
        QuoteDetailPresenter.formatPrimaryContact(client),
        '(67) 3232-1234',
      );
    });

    test('formata valor desconhecido sem erro', () {
      const client = QuoteClientSnapshot(
        type: QuoteClientType.individual,
        displayName: 'Cliente',
        phone: '12345',
      );

      expect(
        () => QuoteDetailPresenter.formatPrimaryContact(client),
        returnsNormally,
      );
      expect(QuoteDetailPresenter.formatPrimaryContact(client), '(12) 345');
    });

    test('retorna e-mail sem máscara', () {
      const client = QuoteClientSnapshot(
        type: QuoteClientType.individual,
        displayName: 'Cliente',
        email: 'contato@example.com',
      );

      expect(
        QuoteDetailPresenter.formatPrimaryContact(client),
        'contato@example.com',
      );
    });

    test('prioriza WhatsApp sobre telefone e e-mail', () {
      const client = QuoteClientSnapshot(
        type: QuoteClientType.individual,
        displayName: 'Cliente',
        whatsApp: '5567981495959',
        phone: '6732321234',
        email: 'contato@example.com',
      );

      expect(
        QuoteDetailPresenter.formatPrimaryContact(client),
        '+55 (67) 98149-5959',
      );
    });
  });

  group('QuoteDetailPresenter — empresa emissora', () {
    test('formata CNPJ', () {
      expect(
        QuoteDetailPresenter.formatCompanyCnpj('11222333000181'),
        '11.222.333/0001-81',
      );
    });

    test('formata WhatsApp da empresa', () {
      const contact = QuoteCompanyContact(whatsAppDigits: '5567981495959');

      expect(
        QuoteDetailPresenter.formatCompanyPrimaryContact(contact),
        '+55 (67) 98149-5959',
      );
    });

    test('formata celular da empresa', () {
      const contact = QuoteCompanyContact(phoneDigits: '67981495959');

      expect(
        QuoteDetailPresenter.formatCompanyPrimaryContact(contact),
        '(67) 98149-5959',
      );
    });

    test('formata telefone fixo da empresa', () {
      const contact = QuoteCompanyContact(phoneDigits: '6732321234');

      expect(
        QuoteDetailPresenter.formatCompanyPrimaryContact(contact),
        '(67) 3232-1234',
      );
    });

    test('monta endereço sem separadores sobrando', () {
      const address = QuoteCompanyAddress(
        street: 'Rua Example',
        number: '100',
        city: 'Campo Grande',
        state: 'MS',
      );

      expect(
        QuoteDetailPresenter.formatCompanyAddress(address),
        'Rua Example, 100 • Campo Grande - MS',
      );
    });

    test('endereço vazio retorna null', () {
      expect(
        QuoteDetailPresenter.formatCompanyAddress(const QuoteCompanyAddress()),
        isNull,
      );
    });

    test('seção completa oculta campos vazios', () {
      final snapshot = sampleCompanySnapshot();

      final items = QuoteDetailPresenter.companyIssuerItems(snapshot);
      final labels = items.map((item) => item.label).toList();

      expect(labels, contains('Nome comercial'));
      expect(labels, contains('CNPJ'));
      expect(labels, contains('Contato'));
      expect(labels, contains('Endereço'));
      expect(labels, contains('Status dos dados'));
      expect(labels, isNot(contains('PIX')));
      expect(items.any((item) => item.value.contains('pix@')), isFalse);
    });

    test('snapshot incompleto exibe status correto', () {
      final snapshot = QuoteCompanySnapshot(
        identification: const QuoteCompanyIdentification(
          tradeName: 'DJ Marcelo PP',
        ),
        contact: const QuoteCompanyContact(phoneDigits: '67999990000'),
        address: const QuoteCompanyAddress(),
        captureStatus: QuoteCompanyCaptureStatus.incomplete,
        capturedAt: DateTime(2026, 7, 13),
      );

      final items = QuoteDetailPresenter.companyIssuerItems(snapshot);
      final statusItem = items.last;

      expect(statusItem.label, 'Status dos dados');
      expect(statusItem.value, 'Dados incompletos no momento da criação');
    });

    test('não expõe PIX nem representante legal', () {
      final snapshot = QuoteCompanySnapshot(
        identification: const QuoteCompanyIdentification(
          tradeName: 'DJ Marcelo PP',
        ),
        contact: const QuoteCompanyContact(email: 'contato@djmarcelo.com'),
        address: const QuoteCompanyAddress(),
        legalRepresentative: const QuoteCompanyLegalRepresentative(
          fullName: 'Marcelo PP',
          cpfDigits: '52998224725',
        ),
        payment: const QuoteCompanyPayment(
          pixKeyType: QuotePixKeyType.email,
          pixKey: 'pix@empresa.com',
          beneficiaryName: 'Empresa LTDA',
        ),
        captureStatus: QuoteCompanyCaptureStatus.incomplete,
        capturedAt: DateTime(2026, 7, 13),
      );

      final items = QuoteDetailPresenter.companyIssuerItems(snapshot);
      final labels = items.map((item) => item.label).toList();
      final values = items.map((item) => item.value).join(' ');

      expect(labels, isNot(contains('PIX')));
      expect(labels, isNot(contains('Representante legal')));
      expect(values.contains('pix@'), isFalse);
      expect(values.contains('52998224725'), isFalse);
    });
  });

  group('QuoteDetailPresenter.eventItems — horários por dia (v36)', () {
    final day7 = DateTime(2026, 11, 7);
    final day8 = DateTime(2026, 11, 8);
    final day9 = DateTime(2026, 11, 9);

    QuoteEventDayTime row(DateTime date, {String? start, String? end}) =>
        QuoteEventDayTime(date: date, startTime: start, endTime: end);

    List<String> labelsOf(QuoteEventSnapshot event) =>
        QuoteDetailPresenter.eventItems(
          event,
        ).map((item) => item.label).toList();

    Map<String, String> byLabel(QuoteEventSnapshot event) => {
      for (final item in QuoteDetailPresenter.eventItems(event))
        item.label: item.value,
    };

    // O caminho contínuo precisa continuar idêntico: é o detalhe de todo
    // orçamento anterior à v36 e do evento de um dia.
    test('evento contínuo lê exatamente como antes', () {
      final event = QuoteEventSnapshot(
        type: 'Social',
        date: day7,
        endDate: day9,
        startTime: '09:00',
        endTime: '18:00',
        addressSummary: 'Rua A, 1',
        guestCount: 300,
      );

      expect(labelsOf(event), [
        'Tipo',
        'Horário inicial',
        'Horário final',
        'Endereço',
        'Convidados',
      ]);
    });

    test('evento de um dia não ganha linha de modo', () {
      final event = QuoteEventSnapshot(
        date: day7,
        startTime: '19:00',
        endTime: '23:00',
      );

      expect(labelsOf(event), ['Horário inicial', 'Horário final']);
    });

    test('por dia com o MESMO horário em todos os dias', () {
      final event = QuoteEventSnapshot(
        date: day7,
        endDate: day9,
        startTime: '09:00',
        endTime: '18:00',
        dayTimesMode: EventDayTimesMode.perDay,
      );

      final items = byLabel(event);
      expect(
        items['Ocupação dos dias'],
        'Mesmo horário em todos os dias',
        reason:
            'sem essa linha, o par global seria lido como um bloco contínuo de '
            '09:00 do primeiro dia às 18:00 do último — e não é',
      );
      expect(items['Horário padrão'], '09:00 – 18:00');
      expect(
        labelsOf(event).where((label) => label.startsWith('Horário em ')),
        isEmpty,
        reason: 'nenhum dia tem horário próprio',
      );
    });

    test('por dia com horário próprio lista só os dias ajustados', () {
      final event = QuoteEventSnapshot(
        date: day7,
        endDate: day9,
        startTime: '09:00',
        endTime: '18:00',
        dayTimesMode: EventDayTimesMode.perDay,
        dayTimes: [row(day8, start: '10:00', end: '16:00')],
      );

      expect(labelsOf(event), [
        'Ocupação dos dias',
        'Horário padrão',
        'Horário em 08/11',
      ]);
      expect(byLabel(event)['Ocupação dos dias'], 'Horário por dia');
      expect(byLabel(event)['Horário em 08/11'], '10:00 – 16:00');
      expect(
        byLabel(event).containsKey('Horário em 07/11'),
        isFalse,
        reason: 'o dia sem ajuste segue o padrão — listá-lo seria repetição',
      );
    });

    test('a herança na leitura é POR CAMPO, como no motor', () {
      final event = QuoteEventSnapshot(
        date: day7,
        endDate: day9,
        startTime: '09:00',
        endTime: '18:00',
        dayTimesMode: EventDayTimesMode.perDay,
        dayTimes: [row(day8, start: '10:00')],
      );

      expect(
        byLabel(event)['Horário em 08/11'],
        '10:00 – 18:00',
        reason: 'o término não foi ajustado, então o dia herda o global',
      );
    });

    test('os dias saem em ordem CRONOLÓGICA, não na ordem da lista', () {
      final event = QuoteEventSnapshot(
        date: day7,
        endDate: day9,
        startTime: '09:00',
        endTime: '18:00',
        dayTimesMode: EventDayTimesMode.perDay,
        dayTimes: [
          row(day9, start: '11:00'),
          row(day7, start: '07:00'),
        ],
      );

      expect(
        labelsOf(event).where((label) => label.startsWith('Horário em ')),
        ['Horário em 07/11', 'Horário em 09/11'],
      );
    });

    test('linha de dia FORA da faixa não é exibida', () {
      final event = QuoteEventSnapshot(
        date: day7,
        endDate: day8,
        startTime: '09:00',
        endTime: '18:00',
        dayTimesMode: EventDayTimesMode.perDay,
        dayTimes: [row(day9, start: '10:00', end: '16:00')],
      );

      expect(
        labelsOf(event).where((label) => label.startsWith('Horário em ')),
        isEmpty,
        reason:
            'o motor ignora linha fora da faixa; exibi-la sugeriria um '
            'compromisso que a agenda não tem',
      );
    });

    test('detalhe não inventa valor ausente', () {
      final event = QuoteEventSnapshot(
        date: day7,
        endDate: day9,
        startTime: '09:00',
        dayTimesMode: EventDayTimesMode.perDay,
      );

      final items = byLabel(event);
      expect(
        items['Horário padrão'],
        'A partir de 09:00',
        reason: 'sem término, dizer só o que se sabe é melhor que um traço',
      );
      expect(items.containsKey('Horário final'), isFalse);
    });

    test('sem nenhum horário global o detalhe não cria a linha de padrão', () {
      final event = QuoteEventSnapshot(
        date: day7,
        endDate: day9,
        dayTimesMode: EventDayTimesMode.perDay,
        dayTimes: [row(day8, start: '10:00', end: '16:00')],
      );

      final items = byLabel(event);
      expect(items.containsKey('Horário padrão'), isFalse);
      expect(items['Horário em 08/11'], '10:00 – 16:00');
    });
  });
}
