import 'dart:math' as math;
import 'dart:typed_data';

import 'package:barcode/barcode.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../../quotes/models/event_day_times_mode.dart';
import '../../../quotes/utils/event_day_span_builder.dart';
import '../../../quotes/utils/quote_date_formatter.dart';
import '../models/contract_pdf_ready_data.dart';
import '../theme/contract_pdf_fonts.dart';
import '../theme/contract_pdf_theme.dart';
import '../utils/contract_pdf_formatter.dart';
import '../utils/contract_pdf_placeholder_resolver.dart';

/// Constrói o documento PDF do contrato seguindo a REFERÊNCIA MASTER.
///
/// Identidade: papel off-white, grafite, dourado discreto, linhas finas,
/// tipografia editorial (Playfair nos títulos) e bastante respiro.
///
/// PAGINAÇÃO EDITORIAL:
/// - Cláusulas pequenas/médias são agrupadas como blocos indivisíveis e
///   migram inteiras para a próxima página quando não há espaço (nunca
///   quebram entre páginas).
/// - Cláusulas grandes quebram naturalmente, mas o título nunca fica isolado
///   no rodapé (widow control via `NewPage(freeSpace:)`).
/// - A tabela de serviços é mantida inteira quando cabe na página; quando
///   muito grande, quebra por linhas sem cortar uma linha no meio.
/// - Assinaturas e QR Code ficam agrupados no bloco final.
class ContractPdfDocumentBuilder {
  const ContractPdfDocumentBuilder({required this.fonts, required this.data});

  final ContractPdfFonts fonts;
  final ContractPdfReadyData data;

  // A4 em pontos (210mm × 297mm): 595.28 × 841.89. Margens de 44pt.
  static const double _pageWidth = 595.28;
  static const double _pageHeight = 841.89;
  static const double _contentWidth =
      _pageWidth - 2 * ContractPdfTheme.pagePadding;

  /// Altura útil aproximada da página (desconta margens, cabeçalho e rodapé).
  static const double _pageUsableHeight =
      _pageHeight -
      2 * ContractPdfTheme.pagePadding -
      46 - // cabeçalho
      20; // rodapé

  /// Cláusulas até esta altura ficam inteiras numa única página (não quebram).
  static const double _maxKeepTogether = _pageUsableHeight * 0.42;

  pw.Document build() {
    final document = pw.Document(
      title: 'Contrato ${data.contractNumber}',
      author: data.company.displayName,
      creator: 'OPPER PRO',
      theme: pw.ThemeData.withFont(base: fonts.regular, bold: fonts.semiBold),
    );
    document.addPage(
      pw.MultiPage(
        pageTheme: pw.PageTheme(
          pageFormat: PdfPageFormat.a4,
          margin: pw.EdgeInsets.all(ContractPdfTheme.pagePadding),
          buildBackground: (context) => pw.FullPage(
            ignoreMargins: true,
            child: pw.Container(color: ContractPdfTheme.paper),
          ),
        ),
        header: _pageHeader,
        footer: _pageFooter,
        build: (context) => [
          ..._firstPageBlocks(),
          ..._clausesBlocks(),
          ..._servicesBlock(),
          ..._finalPageBlocks(),
        ],
      ),
    );
    return document;
  }

  Future<Uint8List> save() => build().save();

  // -------------------------------------------------------------------------
  // Cabeçalho / rodapé de todas as páginas
  // -------------------------------------------------------------------------

  pw.Widget _pageHeader(pw.Context context) {
    return pw.Container(
      padding: const pw.EdgeInsets.only(bottom: 10),
      decoration: const pw.BoxDecoration(
        border: pw.Border(
          bottom: pw.BorderSide(color: ContractPdfTheme.gold, width: 0.8),
        ),
      ),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.center,
        children: [
          if (data.companyLogo != null)
            pw.Container(
              width: 42,
              height: 28,
              alignment: pw.Alignment.centerLeft,
              child: pw.Image(
                pw.MemoryImage(data.companyLogo!),
                fit: pw.BoxFit.contain,
              ),
            )
          else
            pw.SizedBox(width: 0),
          if (data.companyLogo != null) pw.SizedBox(width: 10),
          pw.Expanded(
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              mainAxisAlignment: pw.MainAxisAlignment.center,
              children: [
                pw.Text(
                  data.company.displayName,
                  style: pw.TextStyle(
                    font: fonts.semiBold,
                    fontSize: 11.5,
                    color: ContractPdfTheme.ink,
                  ),
                ),
                if (data.company.document != null) ...[
                  pw.SizedBox(height: 1),
                  pw.Text(
                    'CNPJ ${ContractPdfFormatter.document(data.company.document)}',
                    style: pw.TextStyle(
                      font: fonts.regular,
                      fontSize: 8,
                      color: ContractPdfTheme.inkMuted,
                    ),
                  ),
                ],
              ],
            ),
          ),
          pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.end,
            children: [
              pw.Text(
                'CONTRATO',
                style: pw.TextStyle(
                  font: fonts.semiBold,
                  fontSize: 8.5,
                  letterSpacing: 2.2,
                  color: ContractPdfTheme.gold,
                ),
              ),
              pw.SizedBox(height: 2),
              pw.Text(
                data.contractNumber,
                style: pw.TextStyle(
                  font: fonts.semiBold,
                  fontSize: 11.5,
                  color: ContractPdfTheme.ink,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  pw.Widget _pageFooter(pw.Context context) {
    return pw.Container(
      padding: const pw.EdgeInsets.only(top: 8),
      decoration: const pw.BoxDecoration(
        border: pw.Border(
          top: pw.BorderSide(color: ContractPdfTheme.hairline, width: 0.6),
        ),
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(
            'CONTRATO ${data.contractNumber}',
            style: pw.TextStyle(
              font: fonts.regular,
              fontSize: 7.5,
              color: ContractPdfTheme.inkMuted,
            ),
          ),
          pw.Text(
            'Página ${context.pageNumber} de ${context.pagesCount}',
            style: pw.TextStyle(
              font: fonts.regular,
              fontSize: 7.5,
              color: ContractPdfTheme.inkMuted,
            ),
          ),
        ],
      ),
    );
  }

  // -------------------------------------------------------------------------
  // Blocos reutilizáveis
  // -------------------------------------------------------------------------

  pw.Widget _label(String text) {
    return pw.Text(
      text,
      style: pw.TextStyle(
        font: fonts.semiBold,
        fontSize: 8.5,
        letterSpacing: 2,
        color: ContractPdfTheme.gold,
      ),
    );
  }

  pw.Widget _sectionTitle(String number, String title) {
    return pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(
          number,
          style: pw.TextStyle(
            font: fonts.semiBold,
            fontSize: 10.5,
            color: ContractPdfTheme.gold,
          ),
        ),
        pw.SizedBox(width: 10),
        pw.Expanded(
          child: pw.Text(
            title,
            style: pw.TextStyle(
              font: fonts.semiBold,
              fontSize: 11.5,
              color: ContractPdfTheme.ink,
            ),
          ),
        ),
      ],
    );
  }

  /// DEBUG temporário: quando ativo, substitui o `NewPage` das cláusulas por
  /// uma versão que imprime o espaço disponível real no momento da quebra.
  static bool debugPrintNewPage = false;

  /// Corpo de cláusula com indentação e justificação.
  pw.Widget _clauseBody(String resolved, {bool span = false}) {
    return pw.Padding(
      padding: const pw.EdgeInsets.only(left: 26, top: 4),
      child: pw.Text(
        resolved,
        style: pw.TextStyle(
          font: fonts.regular,
          fontSize: 10,
          color: ContractPdfTheme.ink,
          height: 1.5,
        ),
        textAlign: pw.TextAlign.justify,
        overflow: span ? pw.TextOverflow.span : pw.TextOverflow.clip,
      ),
    );
  }

  ContractPdfPlaceholderResolver get _placeholders =>
      ContractPdfPlaceholderResolver(data: data);

  pw.Widget _partyBlock(ContractPdfParty party, {required bool isClient}) {
    return pw.Container(
      padding: const pw.EdgeInsets.all(12),
      decoration: pw.BoxDecoration(
        color: ContractPdfTheme.goldLight.withValues(0.45, null, null, null),
        border: pw.Border.all(color: ContractPdfTheme.hairline, width: 0.6),
        borderRadius: pw.BorderRadius.circular(4),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          _label(isClient ? 'CONTRATANTE' : 'CONTRATADA'),
          pw.SizedBox(height: 6),
          pw.Text(
            party.displayName,
            style: pw.TextStyle(
              font: fonts.semiBold,
              fontSize: 12,
              color: ContractPdfTheme.ink,
            ),
          ),
          if (party.legalName != null && party.legalName!.isNotEmpty) ...[
            pw.SizedBox(height: 2),
            pw.Text(
              party.legalName!,
              style: pw.TextStyle(
                font: fonts.regular,
                fontSize: 9.5,
                color: ContractPdfTheme.inkMuted,
              ),
            ),
          ],
          if (party.document != null && party.document!.isNotEmpty) ...[
            pw.SizedBox(height: 2),
            pw.Text(
              party.document!.length == 14
                  ? 'CNPJ ${ContractPdfFormatter.document(party.document)}'
                  : 'CPF ${ContractPdfFormatter.document(party.document)}',
              style: pw.TextStyle(
                font: fonts.regular,
                fontSize: 9.5,
                color: ContractPdfTheme.inkMuted,
              ),
            ),
          ],
          if (party.address != null && party.address!.isNotEmpty) ...[
            pw.SizedBox(height: 2),
            pw.Text(
              party.address!,
              style: pw.TextStyle(
                font: fonts.regular,
                fontSize: 9.5,
                color: ContractPdfTheme.inkMuted,
              ),
            ),
          ],
          if (party.contact != null && party.contact!.isNotEmpty) ...[
            pw.SizedBox(height: 2),
            pw.Text(
              party.contact!,
              style: pw.TextStyle(
                font: fonts.regular,
                fontSize: 9.5,
                color: ContractPdfTheme.inkMuted,
              ),
            ),
          ],
          if (party.legalRepresentative != null &&
              party.legalRepresentative!.isNotEmpty) ...[
            pw.SizedBox(height: 4),
            pw.Text(
              'Representante: ${party.legalRepresentative}'
              '${party.legalRepresentativeRole != null && party.legalRepresentativeRole!.isNotEmpty ? ' (${party.legalRepresentativeRole})' : ''}',
              style: pw.TextStyle(
                font: fonts.regular,
                fontSize: 9.5,
                color: ContractPdfTheme.ink,
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// Linhas de horário do evento, uma por dia.
  ///
  /// No caminho contínuo é a linha única de sempre — nenhum contrato anterior
  /// muda. No modo por dia, TODOS os dias abrangidos são enumerados, cada um
  /// com o horário EFETIVO daquele dia: o ajuste próprio quando existe e, no
  /// que faltar, o par global. O contrato vai ser assinado, então o leitor não
  /// deve precisar inferir herança campo a campo.
  ///
  /// O fatiamento vem do [EventDaySpanBuilder] — o mesmo ponto único que a
  /// Agenda e os cálculos de disponibilidade usam. Reimplementar a herança aqui
  /// faria o contrato e a agenda contarem histórias diferentes sobre o mesmo
  /// evento, que é justamente o que o CP-3 unificou.
  List<String> _eventTimeRows(ContractPdfEventData event) {
    if (event.dayTimesMode != EventDayTimesMode.perDay) {
      final legacy = [
        if (event.startTime != null && event.startTime!.isNotEmpty)
          event.startTime,
        if (event.endTime != null && event.endTime!.isNotEmpty)
          'às ${event.endTime}',
      ].join(' ');
      return legacy.isEmpty ? const [] : [legacy];
    }

    final spans = EventDaySpanBuilder.buildFrom(
      date: event.date,
      endDate: event.endDate,
      startTime: event.startTime,
      endTime: event.endTime,
      perDay: true,
      dayTimes: [
        for (final dayTime in event.dayTimes)
          (
            date: dayTime.date,
            startTime: dayTime.startTime,
            endTime: dayTime.endTime,
          ),
      ],
    );

    return [
      for (final span in spans)
        '${QuoteDateFormatter.formatShort(span.start)} · '
            '${_hhmm(span.start)} – ${_hhmm(span.end)}',
    ];
  }

  static String _hhmm(DateTime dateTime) {
    final hour = dateTime.hour.toString().padLeft(2, '0');
    final minute = dateTime.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }

  pw.Widget _eventRow(String label, String value) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 3),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.SizedBox(
            width: 92,
            child: pw.Text(
              label,
              style: pw.TextStyle(
                font: fonts.semiBold,
                fontSize: 9,
                letterSpacing: 1.2,
                color: ContractPdfTheme.inkMuted,
              ),
            ),
          ),
          pw.Expanded(
            child: pw.Text(
              value,
              style: pw.TextStyle(
                font: fonts.regular,
                fontSize: 10,
                color: ContractPdfTheme.ink,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // -------------------------------------------------------------------------
  // Estimativa de altura (paginação editorial)
  // -------------------------------------------------------------------------
  // Calibração com medições reais do layout do package:pdf:
  // - O avanço de linha real vem dos font metrics do TTF (Inter):
  //   fontSize × ~1,21 (10pt → 12,1pt; 11,5pt → 13,9pt), independente do
  //   `height` do TextStyle.
  // - A largura média por caractere do Inter é ~0,635×fontSize.
  // Os fatores refletem essas medições. O `MultiPage` move um `Container`
  // inteiro para a página seguinte quando ele não cabe, então subestimar
  // levemente nunca corta conteúdo — apenas evita quebras prematuras.

  /// Respiro mínimo após cada cláusula para não parecer "espremida" no
  /// rodapé (aplicado ao freeSpace do `NewPage`).
  static const double _minClauseRespite = 10;

  /// Estima o número de linhas que [text] ocupará na largura [width] com
  /// [fontSize]. Calibrado com medições reais do Inter (10pt justificado):
  /// ~75,7 caracteres por linha em 481pt de largura, ou seja, largura por
  /// caractere ~0,635×fontSize.
  int _estimateLines(
    String text, {
    required double fontSize,
    required double width,
  }) {
    if (text.isEmpty) return 1;
    final charsPerLine = (width / (fontSize * 0.635)).floor().clamp(1, 10000);
    var lines = 0;
    for (final part in text.split('\n')) {
      lines += (part.length / charsPerLine).ceil();
    }
    return lines;
  }

  double _estimateTextHeight(
    String text, {
    required double fontSize,
    required double lineHeight,
    required double width,
  }) {
    return _estimateLines(text, fontSize: fontSize, width: width) *
        fontSize *
        lineHeight;
  }

  /// Larguras das colunas da tabela de serviços (mesma configuração de
  /// `_servicesTable`), usadas para estimar a altura real da tabela.
  (double, double, double) get _servicesColumnWidths {
    // Fixas: ITEM 24, QTD 36, UNIT 44. Flex: DESCRIÇÃO 3.5, VALORES 1.5/1.5.
    const fixed = 24 + 36 + 44;
    final flexTotal = 3.5 + 1.5 + 1.5;
    final flexSpace = (_contentWidth - fixed).clamp(0, double.infinity);
    return (
      flexSpace * 3.5 / flexTotal,
      flexSpace * 1.5 / flexTotal,
      flexSpace * 1.5 / flexTotal,
    );
  }

  /// Altura estimada da tabela de serviços (cabeçalho + uma linha por item,
  /// considerando quebras de linha nas descrições e valores).
  double _estimateServicesTableHeight(List<ContractPdfServiceItem> items) {
    final (descWidth, unitWidth, totalWidth) = _servicesColumnWidths;
    const headerHeight = 22.0;
    const rowPadding = 12.0;
    var rowsHeight = 0.0;
    for (final item in items) {
      final nameLines = _estimateLines(
        item.name,
        fontSize: 9,
        width: descWidth,
      );
      final unitLines = _estimateLines(
        ContractPdfFormatter.money(item.unitPriceCents),
        fontSize: 9,
        width: unitWidth,
      );
      final totalLines = _estimateLines(
        ContractPdfFormatter.money(item.totalCents),
        fontSize: 9,
        width: totalWidth,
      );
      final lines = [nameLines, unitLines, totalLines].reduce(math.max);
      rowsHeight += lines * 9 * 1.21 + rowPadding;
    }
    return headerHeight + rowsHeight;
  }

  /// Altura estimada de uma cláusula (espaçamento + título + corpo).
  ///
  /// O avanço de linha real do Inter é ~1,21×fontSize (font metrics do TTF,
  /// independente do `height` do TextStyle). A largura por caractere é
  /// ~0,635×fontSize. Esses valores reproduzem a altura real de renderização;
  /// o `Container` + `MultiPage` garante o keep-together caso a estimativa
  /// fique curta.
  double _estimateClauseHeight({required String title, required String body}) {
    final titleHeight = _estimateTextHeight(
      title,
      fontSize: 11.5,
      lineHeight: 1.21,
      width: _contentWidth - 22,
    );
    final bodyHeight = _estimateTextHeight(
      body,
      fontSize: 10,
      lineHeight: 1.21,
      width: _contentWidth - 26,
    );
    return 16 + titleHeight + 4 + bodyHeight;
  }

  // -------------------------------------------------------------------------
  // Conteúdo
  // -------------------------------------------------------------------------

  List<pw.Widget> _firstPageBlocks() {
    final event = data.event;
    final eventDate = ContractPdfFormatter.dateRange(event.date, event.endDate);
    final eventTimeRows = _eventTimeRows(event);
    final eventLocal = [
      if (event.venueName != null && event.venueName!.isNotEmpty)
        event.venueName,
      if (event.addressSummary != null && event.addressSummary!.isNotEmpty)
        event.addressSummary,
    ].join(' • ');

    return [
      pw.SizedBox(height: 10),
      pw.Text(
        'CONTRATO DE PRESTAÇÃO DE SERVIÇOS DE EVENTOS',
        style: pw.TextStyle(
          font: fonts.semiBold,
          fontSize: 8.5,
          letterSpacing: 2.6,
          color: ContractPdfTheme.gold,
        ),
      ),
      pw.SizedBox(height: 6),
      pw.Text(
        data.event.name ?? 'Contrato de prestação de serviços de eventos',
        style: pw.TextStyle(
          font: fonts.serif,
          fontSize: 23,
          color: ContractPdfTheme.ink,
        ),
      ),
      pw.SizedBox(height: 6),
      pw.Text(
        'Contrato ${data.contractNumber}',
        style: pw.TextStyle(
          font: fonts.regular,
          fontSize: 10,
          color: ContractPdfTheme.inkMuted,
        ),
      ),
      pw.SizedBox(height: 16),
      pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Expanded(child: _partyBlock(data.client, isClient: true)),
          pw.SizedBox(width: 14),
          pw.Expanded(child: _partyBlock(data.company, isClient: false)),
        ],
      ),
      pw.SizedBox(height: 16),
      _sectionTitle('INTRODUÇÃO', ''),
      pw.SizedBox(height: 4),
      pw.Padding(
        padding: const pw.EdgeInsets.only(left: 26),
        child: pw.Text(
          'O presente contrato tem por objeto a prestação de serviços de '
          'produção e realização de eventos, conforme as condições, '
          'especificações e valores detalhados no Orçamento '
          '${data.originQuoteNumber ?? 'de origem'} vinculado a este '
          'instrumento.',
          style: pw.TextStyle(
            font: fonts.regular,
            fontSize: 10,
            color: ContractPdfTheme.ink,
            height: 1.5,
          ),
          textAlign: pw.TextAlign.justify,
        ),
      ),
      pw.SizedBox(height: 12),
      _sectionTitle('DOS DADOS DO EVENTO', ''),
      pw.SizedBox(height: 6),
      pw.Container(
        padding: const pw.EdgeInsets.all(12),
        decoration: pw.BoxDecoration(
          border: pw.Border.all(color: ContractPdfTheme.hairline, width: 0.6),
          borderRadius: pw.BorderRadius.circular(4),
        ),
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          children: [
            if (event.name != null && event.name!.isNotEmpty)
              _eventRow('EVENTO', event.name!),
            if (event.type != null && event.type!.isNotEmpty)
              _eventRow('TIPO', event.type!),
            if (event.date != null) _eventRow('DATA', eventDate),
            // Um dia por linha. No modo por dia o contrato enumera TODOS os
            // dias abrangidos — é o documento que vai ser assinado, e deixar o
            // leitor inferir a herança campo a campo seria pedir demais. O
            // rótulo aparece só na primeira linha: as seguintes são a
            // continuação da mesma informação, não uma nova.
            for (var i = 0; i < eventTimeRows.length; i++)
              _eventRow(i == 0 ? 'HORÁRIO' : '', eventTimeRows[i]),
            if (eventLocal.isNotEmpty) _eventRow('LOCAL', eventLocal),
            if (event.guestCount != null)
              _eventRow('CONVIDADOS', '${event.guestCount}'),
            // Campo genérico de homenageado (aniversariante, debutante,
            // formando…). Sem valor, nenhuma linha é impressa — o layout
            // anterior é preservado integralmente.
            if (event.honoreeName != null &&
                event.honoreeName!.trim().isNotEmpty)
              _eventRow('ANIVERSARIANTE', event.honoreeName!.trim()),
            _eventRow('ORÇAMENTO', data.originQuoteNumber ?? '—'),
            if (data.quoteRevision > 1)
              _eventRow('REVISÃO', '${data.quoteRevision}'),
            if (data.quoteResponsibleName != null &&
                data.quoteResponsibleName!.isNotEmpty)
              _eventRow('RESPONSÁVEL', data.quoteResponsibleName!),
          ],
        ),
      ),
      pw.SizedBox(height: 12),
      pw.Container(
        padding: const pw.EdgeInsets.all(12),
        decoration: pw.BoxDecoration(
          color: ContractPdfTheme.goldLight.withValues(0.55, null, null, null),
          border: pw.Border(
            left: pw.BorderSide(color: ContractPdfTheme.gold, width: 2),
          ),
        ),
        child: pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                _label('VALOR DO CONTRATO'),
                pw.SizedBox(height: 4),
                pw.Text(
                  ContractPdfFormatter.money(data.totalCents),
                  style: pw.TextStyle(
                    font: fonts.serif,
                    fontSize: 20,
                    color: ContractPdfTheme.ink,
                  ),
                ),
              ],
            ),
            pw.Text(
              'Condições comerciais no anexo a seguir.',
              style: pw.TextStyle(
                font: fonts.regular,
                fontSize: 9,
                color: ContractPdfTheme.inkMuted,
              ),
            ),
          ],
        ),
      ),
    ];
  }

  /// Cláusulas do CONTRATO PERSISTIDO — única fonte de verdade.
  ///
  /// PROIBIDO qualquer fallback para cláusulas padrão/demonstração. Quando o
  /// contrato não possui cláusulas, o PDF exibe um estado honesto orientando
  /// o usuário a adicionar cláusulas recomendadas — nunca inventa conteúdo.
  List<pw.Widget> _clausesBlocks() {
    final blocks = <pw.Widget>[];
    if (data.clauses.isEmpty) {
      blocks.add(
        pw.NewPage(
          freeSpace:
              _estimateClauseHeight(
                title: 'DAS CLÁUSULAS',
                body: _noClausesMessage,
              ) +
              _minClauseRespite,
        ),
      );
      blocks.add(_emptyClausesNotice());
    } else {
      for (final clause in data.clauses) {
        blocks.addAll(_clauseBlocks(clause));
      }
    }
    return blocks;
  }

  pw.Widget _emptyClausesNotice() {
    return pw.Container(
      padding: const pw.EdgeInsets.all(12),
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: ContractPdfTheme.hairline, width: 0.6),
        borderRadius: pw.BorderRadius.circular(4),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          _sectionTitle('DAS CLÁUSULAS', ''),
          pw.SizedBox(height: 6),
          _clauseBody(_noClausesMessage),
        ],
      ),
    );
  }

  static const _noClausesMessage =
      'Este contrato não possui cláusulas adicionadas. '
      'Adicione as cláusulas recomendadas em "Editar contrato" para que '
      'constem neste documento.';

  List<pw.Widget> _clauseBlocks(ContractPdfClause clause) {
    final number = _clauseOrdinal(clause.position);
    final titleText = '$number — ${clause.title}';
    final bodyText = _placeholders.resolve(clause.content);
    final estimatedHeight = _estimateClauseHeight(
      title: titleText,
      body: bodyText,
    );

    // Cláusula pequena/média: bloco indivisível. O NewPage quebra apenas se
    // o espaço restante não acomodar a cláusula + respiro mínimo; o Container
    // garante que o bloco inteiro migra para a próxima página (nunca quebra
    // no meio). A estimativa é calibrada para subestimar, então quebras
    // prematuras não acontecem quando ainda há espaço.
    if (estimatedHeight <= _maxKeepTogether) {
      final freeSpace = estimatedHeight + _minClauseRespite;
      return [
        if (debugPrintNewPage)
          _DebugNewPage(
            label: 'clause ${clause.position}',
            freeSpace: freeSpace,
          )
        else
          pw.NewPage(freeSpace: freeSpace),
        pw.Container(
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.SizedBox(height: 16),
              _sectionTitle(number, '— ${clause.title}'),
              _clauseBody(bodyText),
            ],
          ),
        ),
      ];
    }

    // Cláusula grande: quebra natural permitida. O título só entra na página
    // se houver espaço para ele e pelo menos 3 linhas do corpo (widow control).
    const bodyLineHeight = 10 * 1.21;
    final keepWithTitle =
        _estimateTextHeight(
          titleText,
          fontSize: 11.5,
          lineHeight: 1.21,
          width: _contentWidth - 22,
        ) +
        4 +
        bodyLineHeight * 3;

    return [
      pw.NewPage(freeSpace: keepWithTitle),
      pw.SizedBox(height: 16),
      _sectionTitle(number, '— ${clause.title}'),
      _clauseBody(bodyText, span: true),
    ];
  }

  List<pw.Widget> _servicesBlock() {
    final items = data.services;
    if (items.isEmpty) {
      final note =
          'A relação detalhada de itens e serviços consta no Orçamento '
          '${data.originQuoteNumber ?? 'de origem'}.';
      // Nenhum pw.Container/pw.Column (não divisíveis) envolve o bloco: o
      // MultiPage precisa poder dividir o conteúdo entre páginas (ver
      // comentário no fim de `_servicesBlock`).
      return [
        pw.NewPage(
          freeSpace:
              _estimateClauseHeight(
                title: 'DA TABELA DE SERVIÇOS',
                body: note,
              ) +
              _minClauseRespite,
        ),
        pw.SizedBox(height: 16),
        _sectionTitle('DA TABELA DE SERVIÇOS', ''),
        _clauseBody(note),
      ];
    }

    final table = _servicesTable(items);

    // Estimativa da altura da tabela considerando quebras de linha.
    final estimatedTableHeight = _estimateServicesTableHeight(items);
    final estimatedTotalHeight = 18 + 16 + 8 + estimatedTableHeight;

    // `freeSpace` aqui é apenas estético: quando a estimativa indica que a
    // tabela cabe numa página, o `NewPage` migra o bloco inteiro para a
    // página seguinte em vez de partir a tabela. Pedir mais que o espaço útil
    // de uma página não tem efeito, então o teto abaixo apenas evita o
    // "keep-together" para tabelas que não caberiam de todo modo.
    const double maxKeepTogetherFreeSpace = _pageUsableHeight - 24;
    // Título + espaçamento + cabeçalho da tabela + uma linha de item: garante
    // que o título da seção nunca fique órfão no fim da página.
    const double sectionTitleGuard = 18 + 16 + 8 + 22;

    final freeSpace = estimatedTotalHeight + 4 <= maxKeepTogetherFreeSpace
        ? estimatedTotalHeight + 4
        : sectionTitleGuard;

    // A tabela é emitida DIRETAMENTE como filha do MultiPage: `pw.Table` é um
    // SpanningWidget divisível, então o MultiPage quebra a tabela ENTRE LINHAS
    // quando ela não cabe numa página.
    //
    // Envolver a tabela em pw.Container/pw.Column (não divisíveis) obrigava o
    // MultiPage a migrar o bloco inteiro para a página seguinte. Quando a
    // altura REAL do bloco ficava acima do espaço útil da página — mas ainda
    // abaixo de uma página "nua" —, o MultiPage reiniciava a página para o
    // mesmo child indefinidamente até estourar a guarda de 20 páginas
    // (`PdfTooBigPageException`). Era a causa de "Não foi possível gerar o PDF
    // do contrato" em contratos com ~20 a ~27 itens na tabela de serviços.
    return [
      pw.NewPage(freeSpace: freeSpace),
      pw.SizedBox(height: 18),
      _sectionTitle('DA TABELA DE SERVIÇOS', ''),
      pw.SizedBox(height: 8),
      table,
    ];
  }

  pw.Widget _servicesTable(List<ContractPdfServiceItem> items) {
    return pw.TableHelper.fromTextArray(
      headers: [
        'ITEM',
        'DESCRIÇÃO',
        'QTD.',
        'UNIT.',
        'VALOR UNITÁRIO',
        'VALOR TOTAL',
      ],
      data: [
        for (var i = 0; i < items.length; i++)
          [
            i + 1,
            items[i].name,
            ContractPdfFormatter.quantity(items[i].quantity),
            items[i].unit,
            ContractPdfFormatter.money(items[i].unitPriceCents),
            ContractPdfFormatter.money(items[i].totalCents),
          ],
      ],
      columnWidths: {
        0: const pw.FixedColumnWidth(24),
        1: const pw.FlexColumnWidth(3.5),
        2: const pw.FixedColumnWidth(36),
        3: const pw.FixedColumnWidth(44),
        4: const pw.FlexColumnWidth(1.5),
        5: const pw.FlexColumnWidth(1.5),
      },
      headerStyle: pw.TextStyle(
        font: fonts.semiBold,
        fontSize: 8,
        letterSpacing: 0.6,
        color: ContractPdfTheme.gold,
      ),
      headerAlignments: const {
        0: pw.Alignment.center,
        1: pw.Alignment.centerLeft,
        2: pw.Alignment.center,
        3: pw.Alignment.center,
        4: pw.Alignment.centerRight,
        5: pw.Alignment.centerRight,
      },
      headerDecoration: const pw.BoxDecoration(
        border: pw.Border(
          bottom: pw.BorderSide(color: ContractPdfTheme.gold, width: 0.6),
        ),
      ),
      headerCellDecoration: pw.BoxDecoration(
        color: ContractPdfTheme.goldLight.withValues(0.55, null, null, null),
      ),
      cellStyle: pw.TextStyle(
        font: fonts.regular,
        fontSize: 9,
        color: ContractPdfTheme.ink,
      ),
      cellAlignments: const {
        0: pw.Alignment.center,
        1: pw.Alignment.centerLeft,
        2: pw.Alignment.center,
        3: pw.Alignment.center,
        4: pw.Alignment.centerRight,
        5: pw.Alignment.centerRight,
      },
      cellPadding: const pw.EdgeInsets.symmetric(vertical: 6, horizontal: 6),
      border: pw.TableBorder(
        horizontalInside: pw.BorderSide(
          color: ContractPdfTheme.hairline,
          width: 0.6,
        ),
      ),
      oddRowDecoration: const pw.BoxDecoration(
        color: PdfColor.fromInt(0x59F0E9D8),
      ),
    );
  }

  List<pw.Widget> _finalPageBlocks() {
    final disposicoesText =
        'O presente contrato, após assinado pelas partes, constitui '
        'instrumento particular de prestação de serviços e regula, em '
        'definitivo, as condições pactuadas, inclusive quanto ao disposto '
        'no Orçamento ${data.originQuoteNumber ?? 'de origem'} e no '
        'conjunto de cláusulas que o integram. Fica eleito o foro da '
        'comarca da sede da CONTRATADA para dirimir quaisquer dúvidas '
        'oriundas deste instrumento.';

    final notes = data.contractNotes;

    final disposicoesHeight = _estimateTextHeight(
      disposicoesText,
      fontSize: 10,
      lineHeight: 1.21,
      width: _contentWidth - 26,
    );
    final notesHeight = notes.isEmpty
        ? 0.0
        : 14 +
              _estimateTextHeight(
                notes,
                fontSize: 10,
                lineHeight: 1.21,
                width: _contentWidth - 26,
              );
    // Disposições + observações (sem a área de assinaturas).
    final disposicoesBlockHeight = 4 + 16 + 6 + disposicoesHeight + notesHeight;
    // Altura fixa do bloco final (divisor + assinaturas + validação + rodapé).
    // Distribui o conteúdo da página 4 verticalmente com `spaceBetween`,
    // eliminando o vazio excessivo abaixo do QR sem criar quinta página.
    const double signatureBlockHeight = 460;

    // Disposições e assinaturas são blocos independentes. Cada NewPage decide
    // dinamicamente se o bloco entra na página atual ou migra, aproveitando o
    // espaço restante sem isolar assinaturas nem criar grandes vazios.
    if (disposicoesBlockHeight <= _pageUsableHeight) {
      return [
        pw.NewPage(freeSpace: disposicoesBlockHeight + 4),
        pw.Container(
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: _disposicoesWidgets(disposicoesText, notes),
          ),
        ),
        ..._signatureBlock(signatureBlockHeight),
      ];
    }

    // Observações muito longas: disposições fluem naturalmente e as
    // assinaturas permanecem agrupadas na página seguinte.
    return [
      ..._disposicoesWidgets(disposicoesText, notes, span: true),
      ..._signatureBlock(signatureBlockHeight),
    ];
  }

  List<pw.Widget> _disposicoesWidgets(
    String disposicoesText,
    String notes, {
    bool span = false,
  }) {
    return [
      _sectionTitle('DAS DISPOSIÇÕES FINAIS', ''),
      pw.SizedBox(height: 6),
      _clauseBody(disposicoesText, span: span),
      if (notes.isNotEmpty) ...[
        pw.SizedBox(height: 14),
        _sectionTitle('DAS OBSERVAÇÕES', ''),
        pw.SizedBox(height: 4),
        _clauseBody(notes, span: span),
      ],
    ];
  }

  List<pw.Widget> _signatureBlock(double freeSpace) {
    return [
      if (debugPrintNewPage)
        _DebugNewPage(label: 'signatures', freeSpace: freeSpace)
      else
        pw.NewPage(freeSpace: freeSpace + 4),
      // Altura fixa com `spaceBetween`: divisor+assinaturas no topo e a área
      // de validação na parte inferior, distribuindo o conteúdo da página 4.
      pw.Container(
        height: freeSpace,
        child: pw.Column(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          children: [
            pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.stretch,
              children: [
                pw.SizedBox(height: 10),
                pw.Container(height: 0.6, color: ContractPdfTheme.gold),
                pw.SizedBox(height: 26),
                _signatureRow(),
              ],
            ),
            pw.Column(
              children: [
                _qrBlock(),
                pw.SizedBox(height: 14),
                _generatedByLine(),
              ],
            ),
          ],
        ),
      ),
    ];
  }

  pw.Widget _signatureRow() {
    return pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Expanded(
          child: _signatureColumn(
            label: 'CONTRATANTE',
            name: data.client.displayName,
            document: data.client.document,
          ),
        ),
        pw.Expanded(
          child: _signatureColumn(
            label: 'CONTRATADA',
            name: [
              data.company.displayName,
              if (data.company.legalRepresentative != null &&
                  data.company.legalRepresentative!.isNotEmpty)
                data.company.legalRepresentative!,
            ].join('\n'),
            document: data.company.document,
          ),
        ),
      ],
    );
  }

  pw.Widget _qrBlock() {
    return pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.center,
      children: [
        pw.Column(
          children: [
            pw.Text(
              'VALIDAÇÃO DO DOCUMENTO',
              style: pw.TextStyle(
                font: fonts.semiBold,
                fontSize: 8,
                letterSpacing: 1.6,
                color: ContractPdfTheme.gold,
              ),
            ),
            pw.SizedBox(height: 12),
            pw.BarcodeWidget(
              barcode: Barcode.qrCode(),
              data: data.verificationCode,
              width: 76,
              height: 76,
              color: ContractPdfTheme.ink,
            ),
            pw.SizedBox(height: 8),
            pw.Text(
              'Número de verificação: ${data.contractNumber}',
              style: pw.TextStyle(
                font: fonts.regular,
                fontSize: 8,
                color: ContractPdfTheme.inkMuted,
              ),
            ),
          ],
        ),
      ],
    );
  }

  pw.Widget _generatedByLine() {
    return pw.Center(
      child: pw.Text(
        'Documento gerado por OPPER PRO • Inteligência para Eventos em '
        '${data.generatedAt != null ? ContractPdfFormatter.date(data.generatedAt) : ''}',
        style: pw.TextStyle(
          font: fonts.regular,
          fontSize: 8,
          color: ContractPdfTheme.inkMuted,
        ),
      ),
    );
  }

  pw.Widget _signatureColumn({
    required String label,
    required String name,
    String? document,
  }) {
    final documentLabel = (document == null || document.isEmpty)
        ? null
        : (document.length == 14
              ? 'CNPJ ${ContractPdfFormatter.document(document)}'
              : 'CPF ${ContractPdfFormatter.document(document)}');
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.center,
      children: [
        pw.Text(
          label,
          textAlign: pw.TextAlign.center,
          style: pw.TextStyle(
            font: fonts.semiBold,
            fontSize: 8,
            letterSpacing: 1.8,
            color: ContractPdfTheme.gold,
          ),
        ),
        pw.SizedBox(height: 16),
        pw.Container(width: 200, height: 0.9, color: ContractPdfTheme.ink),
        pw.SizedBox(height: 8),
        pw.Text(
          name.trim(),
          textAlign: pw.TextAlign.center,
          style: pw.TextStyle(
            font: fonts.semiBold,
            fontSize: 10.5,
            color: ContractPdfTheme.ink,
          ),
        ),
        if (documentLabel != null) ...[
          pw.SizedBox(height: 4),
          pw.Text(
            documentLabel,
            textAlign: pw.TextAlign.center,
            style: pw.TextStyle(
              font: fonts.regular,
              fontSize: 8.5,
              color: ContractPdfTheme.inkMuted,
            ),
          ),
        ],
      ],
    );
  }

  /// Converte a posição real da cláusula (1, 2, 3…) em ordinal por extenso:
  /// PRIMEIRA, SEGUNDA, TERCEIRA … DÉCIMA SEXTA, VIGÉSIMA, etc.
  ///
  /// A numeração acompanha a posição persistida — após reordenação ou edição
  /// de título, o número do documento reflete sempre a posição atual.
  String _clauseOrdinal(int n) {
    if (n <= 0) return 'CLÁUSULA $n';
    const units = [
      '',
      'PRIMEIRA',
      'SEGUNDA',
      'TERCEIRA',
      'QUARTA',
      'QUINTA',
      'SEXTA',
      'SÉTIMA',
      'OITAVA',
      'NONA',
    ];
    if (n < 10) return 'CLÁUSULA ${units[n]}';
    const teens = [
      'DÉCIMA',
      'DÉCIMA PRIMEIRA',
      'DÉCIMA SEGUNDA',
      'DÉCIMA TERCEIRA',
      'DÉCIMA QUARTA',
      'DÉCIMA QUINTA',
      'DÉCIMA SEXTA',
      'DÉCIMA SÉTIMA',
      'DÉCIMA OITAVA',
      'DÉCIMA NONA',
    ];
    if (n < 20) return 'CLÁUSULA ${teens[n - 10]}';
    const tens = [
      '',
      '',
      'VIGÉSIMA',
      'TRIGÉSIMA',
      'QUADRAGÉSIMA',
      'QUINQUAGÉSIMA',
      'SEXAGÉSIMA',
      'SEPTUAGÉSIMA',
      'OCTOGÉSIMA',
      'NONAGÉSIMA',
    ];
    final ten = n ~/ 10;
    final unit = n % 10;
    if (unit == 0) return 'CLÁUSULA ${tens[ten]}';
    return 'CLÁUSULA ${tens[ten]} ${units[unit]}';
  }
}

/// DEBUG temporário: `NewPage` que imprime o espaço disponível real.
class _DebugNewPage extends pw.NewPage {
  _DebugNewPage({required this.label, required super.freeSpace});

  final String label;

  @override
  bool newPageNeeded(double availableSpace) {
    // ignore: avoid_print
    print(
      'DBG-NP $label: available=$availableSpace freeSpace=$freeSpace '
      'quebra=${availableSpace < freeSpace!}',
    );
    return super.newPageNeeded(availableSpace);
  }
}
