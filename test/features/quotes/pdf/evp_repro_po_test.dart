import 'dart:io';

import 'package:eventpro/features/clients/client_type.dart';
import 'package:eventpro/features/clients/models/client.dart';
import 'package:eventpro/features/clients/models/client_address.dart';
import 'package:eventpro/features/quotes/models/quote.dart';
import 'package:eventpro/features/quotes/models/quote_client_snapshot.dart';
import 'package:eventpro/features/quotes/models/quote_company_capture_status.dart';
import 'package:eventpro/features/quotes/models/quote_company_snapshot.dart';
import 'package:eventpro/features/quotes/models/quote_event_snapshot.dart';
import 'package:eventpro/features/quotes/models/quote_line_item.dart';
import 'package:eventpro/features/quotes/models/quote_status.dart';
import 'package:eventpro/features/quotes/models/quote_status_history_entry.dart';
import 'package:eventpro/features/quotes/pdf/models/quote_pdf_background_type.dart';
import 'package:eventpro/features/quotes/pdf/services/quote_pdf_generator_service.dart';
import 'package:eventpro/features/quotes/pdf/services/quote_pdf_logo_loader_service.dart';
import 'package:eventpro/features/quotes/pdf/utils/quote_pdf_document_builder.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'quote_pdf_test_helpers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const realLogoPath =
      '/Users/marcelodj/Library/Containers/com.example.eventpro/Data/Documents/'
      'quotes_company_assets/1785852105263243_1785852105263243.jpg';

  Future<Uint8List?> loadEventProLogo() async {
    final bytes = await rootBundle.load(
      DefaultQuotePdfLogoLoaderService.fallbackAsset,
    );
    return bytes.buffer.asUint8List();
  }

  Future<void> writeFile(String name, Uint8List bytes) async {
    final output = File('build/$name');
    await output.parent.create(recursive: true);
    await output.writeAsBytes(bytes, flush: true);
  }

  group('EVP branding — repro do orcamento REAL (ORC-2026-0011 FRIGOSUL)', () {
    test('gera Premium do orcamento real visto pelo PO', () async {
      final fonts = await loadQuotePdfTestFonts();
      const generator = QuotePdfGeneratorService();
      final eventProLogo = await loadEventProLogo();
      expect(eventProLogo, isNotNull);

      final issuerLogo = File(realLogoPath).existsSync()
          ? File(realLogoPath).readAsBytesSync()
          : (await rootBundle.load(
              'assets/images/logo_eventpro_v2.png',
            )).buffer.asUint8List();

      final quote = _buildRealQuote();
      final build = QuotePdfDocumentBuilder.build(quote);
      expect(build, isA<QuotePdfBuildSuccess>());

      final bytes = await generator.generate(
        data: (build as QuotePdfBuildSuccess).data,
        fonts: fonts,
        logoBytes: issuerLogo,
        eventProLogoBytes: eventProLogo,
        backgroundType: QuotePdfBackgroundType.darkPremium,
      );
      expect(bytes, isNotEmpty);
      await writeFile('evp_repro_po_orc0011_premium.pdf', bytes);
    });
  });
}

Quote _buildRealQuote() {
    final items = <QuoteLineItem>[
      QuoteLineItem(
        name: 'Painel de Led p3.9',
        unit: 'Unidade',
        quantity: 12,
        unitPriceCents: 20000,
        lineTotalCents: 240000,
      ),
      QuoteLineItem(
        name: 'Caixa SoundKing Artos 1200',
        unit: 'Unidade',
        quantity: 1,
        unitPriceCents: 50000,
        lineTotalCents: 50000,
      ),
      QuoteLineItem(
        name: 'Microfone Shure BETA',
        unit: 'Unidade',
        quantity: 1,
        unitPriceCents: 10000,
        lineTotalCents: 10000,
      ),
      QuoteLineItem(
        name: 'Ribalta P5',
        unit: 'Unidade',
        quantity: 2,
        unitPriceCents: 30000,
        lineTotalCents: 60000,
      ),
    ];
    return Quote(
      id: '1785852105263243',
      number: 'ORC-2026-0011',
      status: QuoteStatus.draft,
      clientSnapshot: QuoteClientSnapshot.fromClient(
        Client(
          id: '019fb437-b578-74ac-9f6e-656eab8d31af',
          createdAt: DateTime(2026, 8, 5),
          type: ClientType.company,
          name: 'FRIGORIFICO SUL LTDA',
          tradeName: 'FRIGOSUL',
          document: '02591772000170',
          phone: '6735659000',
          address: const ClientAddress(
            street: 'RODOVIA BR 158 KM 152',
            city: 'APARECIDA DO TABOADO',
            state: 'MS',
          ),
        ),
      ),
      eventSnapshot: QuoteEventSnapshot(
        name: 'FRIGOSUL',
        type: 'COPORATIVO',
        date: DateTime(2026, 12, 12),
        startTime: '10:00',
        endTime: '13:00',
        venueName: 'CASARAO',
        addressSummary: 'PRAÇA',
        guestCount: 1000,
      ),
      items: items,
      subtotalCents: 360000,
      discountCents: 20000,
      freightCents: 0,
      totalCents: 340000,
      statusHistory: [
        QuoteStatusHistoryEntry(
          previousStatus: null,
          newStatus: QuoteStatus.draft,
          changedAt: DateTime(2026, 8, 5),
        ),
      ],
      companySnapshot: QuoteCompanySnapshot(
        identification: const QuoteCompanyIdentification(
          tradeName: 'MARCELO PP FESTAS & EVENTOS',
          legalName: 'Marcelo Pereira Matias - ME',
          cnpjDigits: '06094656000105',
          stateRegistration: 'insento',
        ),
        contact: const QuoteCompanyContact(
          phoneDigits: '67981495959',
          whatsAppDigits: '5567981495959',
          email: 'marcelodjpp@hotmail.com',
          instagram: '@djmarcelopp_oficial',
        ),
        address: const QuoteCompanyAddress(
          street: 'Rua Das Acacias',
          number: '825',
          neighborhood: 'Jardim Ipiranga',
          city: 'Paranaíba',
          state: 'MS',
        ),
        captureStatus: QuoteCompanyCaptureStatus.configured,
        capturedAt: DateTime(2026, 8, 5),
      ),
      validUntil: DateTime(2026, 8, 11),
      createdAt: DateTime(2026, 8, 5),
      updatedAt: DateTime(2026, 8, 5),
    );
}
