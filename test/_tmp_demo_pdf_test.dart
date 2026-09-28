import 'dart:io';

import 'package:eventpro/features/contracts/pdf/models/contract_pdf_ready_data.dart';
import 'package:eventpro/features/contracts/pdf/services/contract_pdf_document_builder.dart';
import 'package:eventpro/features/contracts/pdf/theme/contract_pdf_font_loader.dart';
import 'package:eventpro/features/contracts/pdf/theme/contract_pdf_fonts.dart';
import 'package:flutter_test/flutter_test.dart';

Future<ContractPdfFonts> _loadFonts() {
  return ContractPdfFontLoader.loadFromProjectFiles(
    serifPath: 'assets/fonts/PlayfairDisplay.ttf',
    regularPath: 'assets/fonts/Inter-Regular.ttf',
    semiBoldPath: 'assets/fonts/Inter-SemiBold.ttf',
  );
}

const _company = ContractPdfParty(
  displayName: 'DJ Marcelo PP',
  legalName: 'Marcelo PP Festas LTDA',
  document: '11222333000181',
  address: 'Rua Example, 100 • Campo Grande - MS',
  contact: 'contato@djmarcelo.com',
  legalRepresentative: 'Marcelo PP',
  legalRepresentativeRole: 'Sócio',
);

const _client = ContractPdfParty(
  displayName: 'Marcelo PP Produções',
  document: '11222333000181',
  address: 'Rua das Flores, 100 • Campo Grande - MS',
);

final _event = ContractPdfEventData(
  name: 'Festa Corporativa Anual',
  type: 'Corporativo',
  date: DateTime(2026, 9, 20),
  startTime: '18:00',
  endTime: '23:00',
  venueName: 'Espaço Garden',
  addressSummary: 'Av. Central, 500 • Campo Grande - MS',
  guestCount: 120,
);

ContractPdfReadyData _data({
  required int clauseCount,
  required int itemCount,
  required String contractNumber,
  bool missingData = false,
}) {
  return ContractPdfReadyData(
    contractNumber: contractNumber,
    contractStatusLabel: 'Gerado',
    contractNotes: missingData
        ? ''
        : 'Observações comerciais pactuadas entre as partes: condições de '
              'montagem, desmontagem e acessos ao local do evento.',
    contractId: 'ctr-demo',
    company: missingData
        ? const ContractPdfParty(displayName: 'DJ Marcelo PP')
        : _company,
    client: missingData
        ? const ContractPdfParty(displayName: 'Cliente do evento')
        : _client,
    event: missingData
        ? ContractPdfEventData(
            name: 'Evento corporativo',
            date: DateTime(2026, 9, 20),
          )
        : _event,
    originQuoteNumber: missingData ? null : 'ORC-2026-0016',
    quoteRevision: 1,
    totalCents: itemCount * 890000,
    paymentTerms: missingData
        ? null
        : '50% de sinal na reserva e saldo em até 30 dias após o evento.',
    services: [
      for (var i = 1; i <= itemCount; i++)
        ContractPdfServiceItem(
          name: itemCount > 8
              ? 'Pacote de produção e infraestrutura do evento — descrição '
                    'detalhada com todos os serviços inclusos no item $i'
              : 'Pacote premium $i',
          quantity: i == 3 ? 2.5 : 1,
          unit: 'Evento',
          unitPriceCents: 890000,
          totalCents: 890000,
        ),
    ],
    clauses: [
      for (var i = 1; i <= clauseCount; i++)
        ContractPdfClause(
          position: i,
          title: i % 3 == 0
              ? 'DA EXECUÇÃO DOS SERVIÇOS'
              : 'DAS OBRIGAÇÕES DAS PARTES',
          content: clauseCount > 10
              ? 'A CONTRATADA compromete-se a prestar os serviços contratados '
                    'com qualidade, pontualidade e profissionalismo, fornecendo '
                    'equipe técnica qualificada, equipamentos adequados e toda a '
                    'estrutura necessária à realização do evento objeto deste '
                    'instrumento, observadas as especificações do orçamento de '
                    'referência e as cláusulas deste contrato. A CONTRATANTE, '
                    'por sua vez, compromete-se a disponibilizar o local, a '
                    'infraestrutura de acesso e as informações necessárias, bem '
                    'como a efetuar os pagamentos nas datas pactuadas. '
                    'Eventuais aditamentos deverão ser formalizados por escrito '
                    'e assinados por ambas as partes.'
              : 'Cláusula $i do contrato: as partes pactuam as condições '
                    'descritas neste instrumento, conforme orçamento de '
                    'referência e legislação aplicável.',
          isFromLibrary: true,
        ),
    ],
    verificationCode: 'EVENTPRO|CONTRATO|$contractNumber|ctr-demo',
    generatedAt: DateTime(2026, 8, 19),
  );
}

Future<void> _write(String fileName, ContractPdfReadyData data) async {
  final fonts = await _loadFonts();
  final builder = ContractPdfDocumentBuilder(fonts: fonts, data: data);
  final bytes = await builder.save();
  final file = File(fileName);
  await file.writeAsBytes(bytes);
  // ignore: avoid_print
  print('Gerado: $fileName (${bytes.length} bytes)');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    final dir = Directory('.tmp_ref');
    if (!dir.existsSync()) dir.createSync(recursive: true);
  });

  test('gera cenário com 3 cláusulas', () async {
    await _write(
      '.tmp_ref/demo_3_clausulas.pdf',
      _data(clauseCount: 3, itemCount: 2, contractNumber: 'CTR-2026-0001'),
    );
  });

  test('gera cenário com 8 cláusulas', () async {
    await _write(
      '.tmp_ref/demo_8_clausulas.pdf',
      _data(clauseCount: 8, itemCount: 3, contractNumber: 'CTR-2026-0002'),
    );
  });

  test('gera cenário com 16 cláusulas', () async {
    await _write(
      '.tmp_ref/demo_16_clausulas.pdf',
      _data(clauseCount: 16, itemCount: 4, contractNumber: 'CTR-2026-0003'),
    );
  });

  test('gera cenário com tabela grande (24 itens)', () async {
    await _write(
      '.tmp_ref/demo_tabela_grande.pdf',
      _data(clauseCount: 6, itemCount: 24, contractNumber: 'CTR-2026-0004'),
    );
  });

  test('gera cenário com dados ausentes', () async {
    await _write(
      '.tmp_ref/demo_dados_ausentes.pdf',
      _data(
        clauseCount: 5,
        itemCount: 2,
        contractNumber: 'CTR-2026-0005',
        missingData: true,
      ),
    );
  });
}
