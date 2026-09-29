import 'package:eventpro/features/contracts/pdf/models/contract_pdf_ready_data.dart';
import 'package:eventpro/features/contracts/pdf/utils/contract_pdf_formatter.dart';
import 'package:eventpro/features/contracts/pdf/utils/contract_pdf_placeholder_resolver.dart';
import 'package:flutter_test/flutter_test.dart';

ContractPdfReadyData _buildData({
  String? originQuoteNumber,
  String? paymentTerms,
  DateTime? eventDate,
  DateTime? eventEndDate,
  String? eventName,
  String? venueName,
  String? addressSummary,
  String? honoreeName,
  int totalCents = 890000,
}) {
  return ContractPdfReadyData(
    contractNumber: 'CTR-2026-0001',
    contractStatusLabel: 'Gerado',
    contractNotes: '',
    contractId: 'ctr-1',
    company: const ContractPdfParty(
      displayName: 'DJ Marcelo PP',
      document: '11222333000181',
    ),
    client: const ContractPdfParty(
      displayName: 'Marcelo PP Produções',
      document: '11222333000181',
    ),
    event: ContractPdfEventData(
      name: eventName ?? 'Festa Corporativa Anual',
      date: eventDate ?? DateTime(2026, 9, 20),
      endDate: eventEndDate,
      venueName: venueName ?? 'Espaço Garden',
      addressSummary: addressSummary ?? 'Av. Central, 500 • Campo Grande - MS',
      honoreeName: honoreeName,
    ),
    originQuoteNumber: originQuoteNumber ?? 'ORC-2026-0016',
    quoteRevision: 1,
    totalCents: totalCents,
    paymentTerms:
        paymentTerms ??
        '50% de sinal na reserva e saldo em até 30 dias após o evento.',
    services: const [],
    clauses: const [],
    verificationCode: 'EVENTPRO|CONTRATO|CTR-2026-0001|ctr-1',
  );
}

/// Dados sem orçamento/evento: todos os placeholders opcionais ficam vazios.
ContractPdfReadyData _buildDataComDadosAusentes() {
  return ContractPdfReadyData(
    contractNumber: 'CTR-2026-0001',
    contractStatusLabel: 'Gerado',
    contractNotes: '',
    contractId: 'ctr-1',
    company: const ContractPdfParty(displayName: 'DJ Marcelo PP'),
    client: const ContractPdfParty(displayName: 'Marcelo PP Produções'),
    event: const ContractPdfEventData(),
    originQuoteNumber: null,
    quoteRevision: 1,
    totalCents: 0,
    paymentTerms: null,
    services: const [],
    clauses: const [],
    verificationCode: 'EVENTPRO|CONTRATO|CTR-2026-0001|ctr-1',
  );
}

void main() {
  group('ContractPdfPlaceholderResolver', () {
    test('resolve todos os placeholders com os dados reais', () {
      final resolver = ContractPdfPlaceholderResolver(data: _buildData());

      final resolved = resolver.resolve(
        'A CONTRATANTE {{cliente}} contrata a {{contratada}} para o evento '
        '{{evento}} em {{data_evento}} no local {{local_evento}} pelo valor '
        'de {{valor_total}}, referente ao contrato {{numero_contrato}} e ao '
        'orçamento {{numero_orcamento}}, com {{forma_pagamento}}.',
      );

      expect(resolved, isNot(contains('{{')));
      expect(resolved, contains('Marcelo PP Produções'));
      expect(resolved, contains('DJ Marcelo PP'));
      expect(resolved, contains('Festa Corporativa Anual'));
      expect(resolved, contains('20/09/2026'));
      expect(resolved, contains('Espaço Garden'));
      expect(resolved, contains('R\$ 8.900,00'));
      expect(resolved, contains('CTR-2026-0001'));
      expect(resolved, contains('ORC-2026-0016'));
      expect(resolved, contains('50% de sinal na reserva'));
    });

    test('dado ausente vira texto vazio e normaliza espaços', () {
      final resolver = ContractPdfPlaceholderResolver(
        data: _buildDataComDadosAusentes(),
      );

      final resolved = resolver.resolve(
        'Evento {{evento}} no local {{local_evento}} conforme o orçamento '
        '{{numero_orcamento}} e as condições {{forma_pagamento}} pactuadas.',
      );

      expect(resolved, isNot(contains('{{')));
      expect(resolved, isNot(contains('  ')));
      expect(
        resolved.trim(),
        'Evento no local conforme o orçamento e as '
        'condições pactuadas.',
      );
    });

    test('placeholder desconhecido é removido do documento final', () {
      final resolver = ContractPdfPlaceholderResolver(data: _buildData());

      final resolved = resolver.resolve(
        'Termo {{variavel_desconhecida}} entre as partes.',
      );

      expect(resolved, isNot(contains('{{')));
      expect(resolved, contains('Termo entre as partes.'));
    });

    test('data do evento ausente não deixa espaço residual visível', () {
      final base = _buildData();
      final resolver = ContractPdfPlaceholderResolver(
        data: ContractPdfReadyData(
          contractNumber: base.contractNumber,
          contractStatusLabel: base.contractStatusLabel,
          contractNotes: base.contractNotes,
          contractId: base.contractId,
          company: base.company,
          client: base.client,
          event: ContractPdfEventData(
            name: base.event.name,
            venueName: base.event.venueName,
          ),
          originQuoteNumber: base.originQuoteNumber,
          quoteRevision: base.quoteRevision,
          totalCents: base.totalCents,
          paymentTerms: base.paymentTerms,
          services: base.services,
          clauses: base.clauses,
          verificationCode: base.verificationCode,
        ),
      );

      final resolved = resolver.resolve('Evento marcado para {{data_evento}}.');

      expect(resolved, isNot(contains('{{')));
      expect(resolved.trim(), 'Evento marcado para.');
    });

    test('formata valor e data como no restante do documento', () {
      final resolver = ContractPdfPlaceholderResolver(
        data: _buildData(totalCents: 1234567),
      );

      expect(resolver.resolve('{{valor_total}}'), 'R\$ 12.345,67');
      expect(
        resolver.resolve('{{data_evento}}'),
        ContractPdfFormatter.date(DateTime(2026, 9, 20)),
      );
    });

    // CP-F, caso 11 — `{{aniversariante}}` alimentado pelo `honoreeName` do
    // `ContractEventSnapshot`. O placeholder é aditivo: só resolve quando a
    // cláusula o usa, e as cláusulas existentes seguem intactas.
    // CP-1 (v34) — `{{data_evento}}` com evento de MÚLTIPLOS DIAS. A faixa
    // precisa aparecer no corpo das cláusulas para não contradizer o cabeçalho
    // "DATA" do contrato.
    group('{{data_evento}} em evento multi-dia', () {
      test('renderiza a faixa quando termina em outro dia', () {
        final resolver = ContractPdfPlaceholderResolver(
          data: _buildData(
            eventDate: DateTime(2026, 11, 7),
            eventEndDate: DateTime(2026, 11, 8),
          ),
        );

        expect(resolver.resolve('{{data_evento}}'), '07/11/2026 a 08/11/2026');
      });

      test('data final igual à inicial mantém data única (sem faixa)', () {
        final resolver = ContractPdfPlaceholderResolver(
          data: _buildData(
            eventDate: DateTime(2026, 11, 7),
            eventEndDate: DateTime(2026, 11, 7),
          ),
        );

        expect(resolver.resolve('{{data_evento}}'), '07/11/2026');
      });

      test('fotografia congelada antes da v34 (endDate nulo) segue idêntica', () {
        final resolver = ContractPdfPlaceholderResolver(
          data: _buildData(
            eventDate: DateTime(2026, 11, 7),
            eventEndDate: null,
          ),
        );

        expect(
          resolver.resolve('{{data_evento}}'),
          ContractPdfFormatter.date(DateTime(2026, 11, 7)),
        );
        expect(resolver.resolve('{{data_evento}}'), '07/11/2026');
      });

      test('a faixa não interfere nos demais placeholders da cláusula', () {
        final resolver = ContractPdfPlaceholderResolver(
          data: _buildData(
            eventDate: DateTime(2026, 11, 7),
            eventEndDate: DateTime(2026, 11, 8),
            honoreeName: 'Maria',
          ),
        );

        final resolved = resolver.resolve(
          '{{cliente}} contrata {{contratada}} para {{evento}} em '
          '{{data_evento}} no {{local_evento}} por {{valor_total}}, '
          'homenageando {{aniversariante}}.',
        );

        expect(resolved, contains('07/11/2026 a 08/11/2026'));
        expect(resolved, contains('Marcelo PP Produções'));
        expect(resolved, contains('DJ Marcelo PP'));
        expect(resolved, contains('Espaço Garden'));
        expect(resolved, contains('R\$ 8.900,00'));
        expect(resolved, contains('Maria'));
        expect(resolved, isNot(contains('{{')));
      });
    });

    group('{{aniversariante}}', () {
      test('resolve para o homenageado congelado no snapshot', () {
        final resolver = ContractPdfPlaceholderResolver(
          data: _buildData(honoreeName: 'Maria'),
        );

        final resolved = resolver.resolve(
          'O evento {{evento}} é em homenagem a {{aniversariante}}.',
        );

        expect(resolved, 'O evento Festa Corporativa Anual é em homenagem a '
            'Maria.');
        expect(resolved, isNot(contains('{{')));
      });

      test('sem homenageado o placeholder é removido sem deixar resíduo', () {
        final resolver = ContractPdfPlaceholderResolver(data: _buildData());

        final resolved = resolver.resolve(
          'Evento {{evento}}, homenageado {{aniversariante}}.',
        );

        expect(resolved, 'Evento Festa Corporativa Anual, homenageado.');
        expect(resolved, isNot(contains('{{')));
        expect(resolved, isNot(contains('  ')));
      });

      test('homenageado só com espaços não deixa valor residual', () {
        final resolver = ContractPdfPlaceholderResolver(
          data: _buildData(honoreeName: '   '),
        );

        final resolved = resolver.resolve('Homenagem a {{aniversariante}}.');

        expect(resolved, 'Homenagem a.');
        expect(resolved, isNot(contains('{{')));
      });

      test('não interfere nos demais placeholders da cláusula', () {
        final resolver = ContractPdfPlaceholderResolver(
          data: _buildData(honoreeName: 'Maria'),
        );

        final resolved = resolver.resolve(
          '{{cliente}} contrata {{contratada}} para {{evento}} em '
          '{{data_evento}} no {{local_evento}} por {{valor_total}}, '
          'homenageando {{aniversariante}}.',
        );

        expect(resolved, contains('Maria'));
        expect(resolved, contains('Marcelo PP Produções'));
        expect(resolved, contains('DJ Marcelo PP'));
        expect(resolved, contains('20/09/2026'));
        expect(resolved, contains('Espaço Garden'));
        expect(resolved, contains('R\$ 8.900,00'));
        expect(resolved, isNot(contains('{{')));
      });
    });
  });
}
