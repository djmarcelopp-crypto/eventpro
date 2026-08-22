import 'dart:typed_data';

import 'package:eventpro/features/contracts/pdf/theme/contract_pdf_fonts.dart';
import 'package:eventpro/features/contracts/pdf/theme/contract_pdf_theme.dart';
import 'package:eventpro/features/contracts/pdf/utils/contract_pdf_formatter.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../models/operational_checklist_pdf_ready_data.dart';

/// Constrói o PDF operacional do checklist do lote.
///
/// Identidade: papel off-white, grafite, dourado discreto, linhas finas,
/// tipografia editorial (Playfair nos títulos) e bastante respiro — o mesmo
/// padrão premium já usado pelo PDF de contrato (MASTER REFERENCE do PO).
///
/// PAGINAÇÃO EDITORIAL:
/// - Seções pequenas são agrupadas como blocos indivisíveis e migram inteiras
///   para a próxima página quando não há espaço (nunca quebram no meio).
/// - Tabelas que cabem na página ficam inteiras; quando muito grandes, quebram
///   por linhas sem cortar uma linha no meio.
/// - O título de seção nunca fica isolado no rodapé (widow control via
///   `NewPage(freeSpace:)`).
class OperationalChecklistPdfDocumentBuilder {
  const OperationalChecklistPdfDocumentBuilder({
    required this.fonts,
    required this.data,
  });

  final ContractPdfFonts fonts;
  final OperationalChecklistPdfData data;

  // A4 em pontos (210mm × 297mm): 595.28 × 841.89. Margens de 44pt.
  static const double _pageWidth = 595.28;
  static const double _pageHeight = 841.89;
  static const double _contentWidth =
      _pageWidth - 2 * ContractPdfTheme.pagePadding;

  /// Altura útil aproximada da página (desconta margens, cabeçalho e rodapé).
  static const double _pageUsableHeight = _pageHeight -
      2 * ContractPdfTheme.pagePadding -
      52 - // cabeçalho
      22; // rodapé

  /// Seções até esta altura ficam inteiras numa única página (não quebram).
  static const double _maxKeepTogether = _pageUsableHeight * 0.5;

  /// Respiro mínimo após cada bloco para não parecer "espremida" no rodapé.
  static const double _minRespite = 8;

  /// Altura estimada do bloco final ASSINATURAS + OBSERVAÇÕES OPERACIONAIS.
  ///
  /// As duas seções migram JUNTAS: ocupam o espaço restante da página atual
  /// quando couberem integralmente e só quebram para a página seguinte quando
  /// realmente não houver espaço — evitando página exclusiva de OBSERVAÇÕES
  /// ou título órfão no rodapé. Calibrado pela altura renderizada do bloco
  /// (~310pt: título + colunas de assinatura + container fixo de 120pt das
  /// observações) com folga para variações de texto.
  static const double _closingBlockHeight = 320;

  pw.Document build() {
    final document = pw.Document(
      title: 'Checklist operacional ${data.lotNumber}',
      author: 'EventPRO',
      creator: 'EventPRO',
      theme: pw.ThemeData.withFont(
        base: fonts.regular,
        bold: fonts.semiBold,
      ),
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
          ..._titleBlocks(),
          ..._identificationBlock(),
          ..._summaryBlock(),
          ..._equipmentBlock(),
          ..._checklistBlock(),
          ..._pendingBlock(),
          ..._teamBlock(),
          ..._vehiclesBlock(),
          ..._movementsBlock(),
          ..._closingBlocks(),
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
          if (data.eventProLogo != null) ...[
            pw.Container(
              width: 118,
              height: 26,
              alignment: pw.Alignment.centerLeft,
              child: pw.Image(
                pw.MemoryImage(data.eventProLogo!),
                fit: pw.BoxFit.contain,
              ),
            ),
            pw.SizedBox(width: 10),
          ],
          pw.Expanded(
            child: pw.Text(
              'CHECKLIST OPERACIONAL',
              style: pw.TextStyle(
                font: fonts.semiBold,
                fontSize: 8.5,
                letterSpacing: 2.2,
                color: ContractPdfTheme.gold,
              ),
            ),
          ),
          pw.Text(
            data.lotNumber,
            style: pw.TextStyle(
              font: fonts.semiBold,
              fontSize: 11.5,
              color: ContractPdfTheme.ink,
            ),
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
            'EVENTPRO  •  Checklist Operacional  •  ${data.lotNumber}',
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
  // Helpers de tipografia
  // -------------------------------------------------------------------------

  pw.Widget _goldLabel(String text, {double fontSize = 8.5}) {
    return pw.Text(
      text,
      style: pw.TextStyle(
        font: fonts.semiBold,
        fontSize: fontSize,
        letterSpacing: 2,
        color: ContractPdfTheme.gold,
      ),
    );
  }

  pw.Widget _sectionTitle(String title) {
    return pw.Container(
      padding: const pw.EdgeInsets.only(top: 16, bottom: 6),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.center,
        children: [
          pw.Container(width: 26, height: 1.4, color: ContractPdfTheme.gold),
          pw.SizedBox(width: 8),
          pw.Text(
            title,
            style: pw.TextStyle(
              font: fonts.semiBold,
              fontSize: 10,
              letterSpacing: 1.4,
              color: ContractPdfTheme.ink,
            ),
          ),
        ],
      ),
    );
  }

  pw.TextStyle get _bodyStyle => pw.TextStyle(
        font: fonts.regular,
        fontSize: 9.5,
        color: ContractPdfTheme.ink,
      );

  pw.TextStyle get _bodyMutedStyle => pw.TextStyle(
        font: fonts.regular,
        fontSize: 8.5,
        color: ContractPdfTheme.inkMuted,
      );

  // -------------------------------------------------------------------------
  // Estimativa de altura (paginação editorial)
  // -------------------------------------------------------------------------
  // Fatores calibrados com as mesmas medições do PDF de contrato (Inter):
  // avanço de linha ~1,21×fontSize e largura por caractere ~0,635×fontSize.

  /// Altura estimada de uma tabela de N linhas com [rowHeight] por linha.
  double _estimateTableHeight(int rowCount,
      {double headerHeight = 22, double rowHeight = 20}) {
    return headerHeight + rowCount * rowHeight;
  }

  List<pw.Widget> _keepTogether(
    double estimatedHeight, {
    required List<pw.Widget> children,
  }) {
    return [
      pw.NewPage(freeSpace: estimatedHeight + _minRespite),
      ...children,
    ];
  }

  // -------------------------------------------------------------------------
  // Conteúdo
  // -------------------------------------------------------------------------

  List<pw.Widget> _titleBlocks() {
    final eventName = data.eventName;
    return [
      pw.SizedBox(height: 8),
      _goldLabel('CHECKLIST OPERACIONAL', fontSize: 9),
      pw.SizedBox(height: 6),
      pw.Text(
        eventName != null && eventName.trim().isNotEmpty
            ? eventName
            : 'Checklist operacional do lote',
        style: pw.TextStyle(
          font: fonts.serif,
          fontSize: 23,
          color: ContractPdfTheme.ink,
        ),
      ),
      pw.SizedBox(height: 6),
      pw.Text(
        'LOTE OPERACIONAL  ${data.lotNumber}',
        style: pw.TextStyle(
          font: fonts.regular,
          fontSize: 10,
          color: ContractPdfTheme.inkMuted,
        ),
      ),
    ];
  }

  List<pw.Widget> _identificationBlock() {
    return _keepTogether(
      120,
      children: [
        _sectionTitle('IDENTIFICAÇÃO DO LOTE'),
        pw.Container(
          width: double.infinity,
          padding: const pw.EdgeInsets.all(12),
          decoration: pw.BoxDecoration(
            border: pw.Border.all(
              color: ContractPdfTheme.hairline,
              width: 0.6,
            ),
            borderRadius: pw.BorderRadius.circular(4),
          ),
          child: pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Expanded(
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                  children: [
                    _idRow('EVENTO', data.eventName),
                    _idRow('CLIENTE', data.clientName),
                    _idRow(
                      'DATA',
                      data.eventDate == null
                          ? null
                          : ContractPdfFormatter.date(data.eventDate),
                    ),
                  ],
                ),
              ),
              pw.SizedBox(width: 14),
              pw.Expanded(
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                  children: [
                    _idRow('LOCAL', data.venueName),
                    _idRow('RESPONSÁVEL', data.responsibleName),
                    _idRow(
                      'STATUS',
                      data.statusLabel,
                      badge: data.statusLabel,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  pw.Widget _idRow(String label, String? value, {String? badge}) {
    final textValue = value != null && value.trim().isNotEmpty ? value : '—';
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 3),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.SizedBox(
            width: 84,
            child: pw.Text(
              label,
              style: pw.TextStyle(
                font: fonts.semiBold,
                fontSize: 7.5,
                letterSpacing: 1,
                color: ContractPdfTheme.inkMuted,
              ),
            ),
          ),
          pw.Expanded(
            child: badge != null
                ? pw.Container(
                    padding: const pw.EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 2,
                    ),
                    decoration: pw.BoxDecoration(
                      color: ContractPdfTheme.goldLight,
                      border: pw.Border.all(
                        color: ContractPdfTheme.gold,
                        width: 0.6,
                      ),
                      borderRadius: pw.BorderRadius.circular(3),
                    ),
                    child: pw.Text(
                      badge.toUpperCase(),
                      style: pw.TextStyle(
                        font: fonts.semiBold,
                        fontSize: 7.5,
                        letterSpacing: 0.8,
                        color: ContractPdfTheme.ink,
                      ),
                    ),
                  )
                : pw.Text(textValue, style: _bodyStyle),
          ),
        ],
      ),
    );
  }

  List<pw.Widget> _summaryBlock() {
    final progress = data.progress;
    final metrics = <(String, String)>[
      (
        'EQUIPAMENTOS',
        '${progress.equipmentSeparated}/${progress.equipmentTotal}',
      ),
      ('EQUIPE', '${progress.teamCount}'),
      ('VEÍCULOS', '${progress.vehiclesCount}'),
      ('CHECKLIST', '${progress.checklistDone}/${progress.checklistTotal}'),
      ('PROGRESSO', '${progress.overallPercent}%'),
    ];

    final cellWidth =
        (_contentWidth - 2 * 10 - 4 * 8) / 3; // padding + espaçamentos

    return _keepTogether(
      120,
      children: [
        _sectionTitle('RESUMO OPERACIONAL'),
        pw.Container(
          width: double.infinity,
          padding: const pw.EdgeInsets.all(10),
          decoration: pw.BoxDecoration(
            color: ContractPdfTheme.goldLight.withValues(0.4, null, null, null),
            border: pw.Border.all(color: ContractPdfTheme.hairline, width: 0.6),
            borderRadius: pw.BorderRadius.circular(4),
          ),
          child: pw.Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final (label, value) in metrics)
                pw.Container(
                  width: cellWidth,
                  padding: const pw.EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 8,
                  ),
                  decoration: pw.BoxDecoration(
                    color: ContractPdfTheme.paper,
                    border: pw.Border.all(
                      color: ContractPdfTheme.hairline,
                      width: 0.6,
                    ),
                    borderRadius: pw.BorderRadius.circular(3),
                  ),
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        label,
                        style: pw.TextStyle(
                          font: fonts.semiBold,
                          fontSize: 6.5,
                          letterSpacing: 1.2,
                          color: ContractPdfTheme.gold,
                        ),
                      ),
                      pw.SizedBox(height: 3),
                      pw.Text(
                        value,
                        style: pw.TextStyle(
                          font: fonts.semiBold,
                          fontSize: 14,
                          color: ContractPdfTheme.ink,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  List<pw.Widget> _equipmentBlock() {
    final items = data.equipmentItems;
    final table = _equipmentTable(items);

    if (items.isEmpty) {
      return _keepTogether(
        90,
        children: [
          _sectionTitle('EQUIPAMENTOS PARA SEPARAÇÃO'),
          _emptyNotice('Nenhum equipamento registrado neste lote.'),
        ],
      );
    }

    final estimatedHeight = _estimateTableHeight(items.length) + 22;
    if (estimatedHeight <= _maxKeepTogether) {
      return _keepTogether(
        estimatedHeight,
        children: [
          _sectionTitle('EQUIPAMENTOS PARA SEPARAÇÃO'),
          pw.SizedBox(height: 4),
          table,
        ],
      );
    }

    // Tabela grande: quebra por linhas, com o título protegido.
    return [
      pw.NewPage(freeSpace: 44.0),
      _sectionTitle('EQUIPAMENTOS PARA SEPARAÇÃO'),
      pw.SizedBox(height: 4),
      table,
    ];
  }

  pw.Widget _equipmentTable(List<OperationalChecklistPdfEquipmentItem> items) {
    return pw.TableHelper.fromTextArray(
      headers: const [
        'ITEM',
        'PLANEJADO',
        'SEPARADO',
        'CONFERIDO',
        'SAÍDA',
        'RETORNO',
      ],
      data: [
        for (final item in items)
          [
            item.name,
            '${item.plannedQuantity}',
            '${item.separatedQuantity}',
            '${item.checkedQuantity}',
            '${item.departureQuantity}',
            '${item.returnQuantity}',
          ],
      ],
      columnWidths: const {
        0: pw.FlexColumnWidth(3.2),
        1: pw.FlexColumnWidth(0.9),
        2: pw.FlexColumnWidth(0.9),
        3: pw.FlexColumnWidth(0.9),
        4: pw.FlexColumnWidth(0.9),
        5: pw.FlexColumnWidth(0.9),
      },
      headerStyle: pw.TextStyle(
        font: fonts.semiBold,
        fontSize: 7,
        letterSpacing: 0.5,
        color: ContractPdfTheme.gold,
      ),
      headerAlignments: const {
        0: pw.Alignment.centerLeft,
        1: pw.Alignment.center,
        2: pw.Alignment.center,
        3: pw.Alignment.center,
        4: pw.Alignment.center,
        5: pw.Alignment.center,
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
        fontSize: 8.5,
        color: ContractPdfTheme.ink,
      ),
      cellAlignments: const {
        0: pw.Alignment.centerLeft,
        1: pw.Alignment.center,
        2: pw.Alignment.center,
        3: pw.Alignment.center,
        4: pw.Alignment.center,
        5: pw.Alignment.center,
      },
      cellPadding: const pw.EdgeInsets.symmetric(vertical: 5, horizontal: 6),
      border: pw.TableBorder(
        horizontalInside: pw.BorderSide(
          color: ContractPdfTheme.hairline,
          width: 0.5,
        ),
      ),
      oddRowDecoration: pw.BoxDecoration(
        color: ContractPdfTheme.paper.withValues(0.6, null, null, null),
      ),
    );
  }

  List<pw.Widget> _checklistBlock() {
    final groups = data.checklistGroups;
    if (groups.isEmpty) {
      return _keepTogether(
        90,
        children: [
          _sectionTitle('CHECKLIST OPERACIONAL'),
          _emptyNotice('Nenhum item de checklist registrado neste lote.'),
        ],
      );
    }

    final done = data.progress.checklistDone;
    final total = data.progress.checklistTotal;

    final blocks = <pw.Widget>[
      _sectionTitle('CHECKLIST OPERACIONAL'),
      pw.Text(
        '$done de $total itens concluídos',
        style: _bodyMutedStyle,
      ),
      pw.SizedBox(height: 6),
    ];

    for (final group in groups) {
      blocks.add(_checklistGroup(group));
    }

    // Lista de itens: estimativa com linha por item + cabeçalho do grupo.
    final totalItems = groups.fold<int>(
      0,
      (acc, group) => acc + group.items.length,
    );
    final estimated = 34.0 + totalItems * 16 + groups.length * 20;
    if (estimated <= _maxKeepTogether) {
      return _keepTogether(estimated, children: blocks);
    }
    return [
      pw.NewPage(freeSpace: 40),
      ...blocks,
    ];
  }

  pw.Widget _checklistGroup(OperationalChecklistPdfChecklistGroup group) {
    return pw.Container(
      width: double.infinity,
      margin: const pw.EdgeInsets.only(bottom: 8),
      padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: pw.BoxDecoration(
        color: ContractPdfTheme.paper.withValues(0.7, null, null, null),
        border: pw.Border.all(color: ContractPdfTheme.hairline, width: 0.5),
        borderRadius: pw.BorderRadius.circular(3),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
        children: [
          _goldLabel(group.categoryLabel, fontSize: 7),
          pw.SizedBox(height: 4),
          for (final entry in group.items)
            pw.Padding(
              padding: const pw.EdgeInsets.symmetric(vertical: 2.5),
              child: pw.Row(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    entry.isDone ? '✓' : '□',
                    style: pw.TextStyle(
                      font: fonts.semiBold,
                      fontSize: 10,
                      color: entry.isDone
                          ? ContractPdfTheme.success
                          : ContractPdfTheme.inkMuted,
                    ),
                  ),
                  pw.SizedBox(width: 7),
                  pw.Expanded(
                    child: pw.Text(
                      entry.title,
                      style: entry.isDone
                          ? _bodyStyle.copyWith(
                              color: ContractPdfTheme.inkMuted,
                            )
                          : _bodyStyle,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  List<pw.Widget> _pendingBlock() {
    final pending = data.pendingItems;
    final isEmpty = pending.isEmpty;

    final blocks = <pw.Widget>[
      _sectionTitle('PENDÊNCIAS OPERACIONAIS'),
      if (isEmpty)
        pw.Container(
          padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: pw.BoxDecoration(
            color: ContractPdfTheme.goldLight.withValues(0.4, null, null, null),
            border: pw.Border.all(color: ContractPdfTheme.gold, width: 0.7),
            borderRadius: pw.BorderRadius.circular(3),
          ),
          child: pw.Row(
            children: [
              pw.Text(
                '✓',
                style: pw.TextStyle(
                  font: fonts.semiBold,
                  fontSize: 11,
                  color: ContractPdfTheme.success,
                ),
              ),
              pw.SizedBox(width: 7),
              pw.Text(
                'SEM PENDÊNCIAS REGISTRADAS',
                style: pw.TextStyle(
                  font: fonts.semiBold,
                  fontSize: 9.5,
                  color: ContractPdfTheme.ink,
                ),
              ),
            ],
          ),
        )
      else
        pw.Container(
          padding: const pw.EdgeInsets.all(10),
          decoration: pw.BoxDecoration(
            border: pw.Border.all(color: ContractPdfTheme.hairline, width: 0.6),
            borderRadius: pw.BorderRadius.circular(3),
          ),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.stretch,
            children: [
              for (final item in pending)
                pw.Padding(
                  padding: const pw.EdgeInsets.symmetric(vertical: 2.5),
                  child: pw.Row(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text('•', style: _bodyStyle),
                      pw.SizedBox(width: 7),
                      pw.Expanded(child: pw.Text(item, style: _bodyStyle)),
                    ],
                  ),
                ),
            ],
          ),
        ),
    ];

    return _keepTogether(70.0 + pending.length * 14, children: blocks);
  }

  List<pw.Widget> _teamBlock() {
    final members = data.teamMembers;
    if (members.isEmpty) {
      return const [];
    }

    final table = _teamTable(members);
    final estimatedHeight = _estimateTableHeight(members.length) + 22;
    if (estimatedHeight <= _maxKeepTogether) {
      return _keepTogether(
        estimatedHeight,
        children: [
          _sectionTitle('EQUIPE'),
          pw.SizedBox(height: 4),
          table,
        ],
      );
    }
    return [
      pw.NewPage(freeSpace: 44.0),
      _sectionTitle('EQUIPE'),
      pw.SizedBox(height: 4),
      table,
    ];
  }

  pw.Widget _teamTable(List<OperationalChecklistPdfTeamMember> members) {
    return pw.TableHelper.fromTextArray(
      headers: const [
        'NOME',
        'FUNÇÃO',
        'DIÁRIA',
        'AVALIAÇÃO',
        'RESPONSÁVEL',
      ],
      data: [
        for (final member in members)
          [
            member.name,
            member.roleName,
            ContractPdfFormatter.money(member.dailyRateCents),
            member.professionalRating == null
                ? '—'
                : _ratingStars(member.professionalRating!),
            member.isResponsible ? 'Sim' : '',
          ],
      ],
      columnWidths: const {
        0: pw.FlexColumnWidth(2.2),
        1: pw.FlexColumnWidth(1.5),
        2: pw.FlexColumnWidth(0.9),
        3: pw.FlexColumnWidth(1.1),
        4: pw.FlexColumnWidth(1.1),
      },
      headerStyle: pw.TextStyle(
        font: fonts.semiBold,
        fontSize: 7,
        letterSpacing: 0.5,
        color: ContractPdfTheme.gold,
      ),
      headerAlignments: const {
        0: pw.Alignment.centerLeft,
        1: pw.Alignment.centerLeft,
        2: pw.Alignment.centerRight,
        3: pw.Alignment.center,
        4: pw.Alignment.center,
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
        fontSize: 8.5,
        color: ContractPdfTheme.ink,
      ),
      cellAlignments: const {
        0: pw.Alignment.centerLeft,
        1: pw.Alignment.centerLeft,
        2: pw.Alignment.centerRight,
        3: pw.Alignment.center,
        4: pw.Alignment.center,
      },
      cellPadding: const pw.EdgeInsets.symmetric(vertical: 5, horizontal: 6),
      border: pw.TableBorder(
        horizontalInside: pw.BorderSide(
          color: ContractPdfTheme.hairline,
          width: 0.5,
        ),
      ),
      oddRowDecoration: pw.BoxDecoration(
        color: ContractPdfTheme.paper.withValues(0.6, null, null, null),
      ),
    );
  }

  String _ratingStars(int rating) {
    final clamped = rating.clamp(1, 5);
    return '★' * clamped + '☆' * (5 - clamped);
  }

  List<pw.Widget> _vehiclesBlock() {
    final vehicles = data.vehicles;
    if (vehicles.isEmpty) {
      return const [];
    }

    final table = _vehiclesTable(vehicles);
    final estimatedHeight = _estimateTableHeight(vehicles.length) + 22;
    if (estimatedHeight <= _maxKeepTogether) {
      return _keepTogether(
        estimatedHeight,
        children: [
          _sectionTitle('VEÍCULOS'),
          pw.SizedBox(height: 4),
          table,
        ],
      );
    }
    return [
      pw.NewPage(freeSpace: 44.0),
      _sectionTitle('VEÍCULOS'),
      pw.SizedBox(height: 4),
      table,
    ];
  }

  pw.Widget _vehiclesTable(List<OperationalChecklistPdfVehicle> vehicles) {
    return pw.TableHelper.fromTextArray(
      headers: const [
        'VEÍCULO',
        'PLACA',
        'MOTORISTA',
        'SAÍDA',
        'RETORNO',
      ],
      data: [
        for (final vehicle in vehicles)
          [
            vehicle.vehicleName,
            vehicle.plate,
            vehicle.driverName ?? '—',
            vehicle.plannedDepartureAt == null
                ? '—'
                : _dateTimeLabel(vehicle.plannedDepartureAt!),
            vehicle.plannedReturnAt == null
                ? '—'
                : _dateTimeLabel(vehicle.plannedReturnAt!),
          ],
      ],
      columnWidths: const {
        0: pw.FlexColumnWidth(2.0),
        1: pw.FlexColumnWidth(1.1),
        2: pw.FlexColumnWidth(1.7),
        3: pw.FlexColumnWidth(1.3),
        4: pw.FlexColumnWidth(1.3),
      },
      headerStyle: pw.TextStyle(
        font: fonts.semiBold,
        fontSize: 7,
        letterSpacing: 0.5,
        color: ContractPdfTheme.gold,
      ),
      headerAlignments: const {
        0: pw.Alignment.centerLeft,
        1: pw.Alignment.center,
        2: pw.Alignment.centerLeft,
        3: pw.Alignment.center,
        4: pw.Alignment.center,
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
        fontSize: 8.5,
        color: ContractPdfTheme.ink,
      ),
      cellAlignments: const {
        0: pw.Alignment.centerLeft,
        1: pw.Alignment.center,
        2: pw.Alignment.centerLeft,
        3: pw.Alignment.center,
        4: pw.Alignment.center,
      },
      cellPadding: const pw.EdgeInsets.symmetric(vertical: 5, horizontal: 6),
      border: pw.TableBorder(
        horizontalInside: pw.BorderSide(
          color: ContractPdfTheme.hairline,
          width: 0.5,
        ),
      ),
      oddRowDecoration: pw.BoxDecoration(
        color: ContractPdfTheme.paper.withValues(0.6, null, null, null),
      ),
    );
  }

  String _dateTimeLabel(DateTime at) {
    final local = at.toLocal();
    final hour = local.hour.toString().padLeft(2, '0');
    final minute = local.minute.toString().padLeft(2, '0');
    return '${ContractPdfFormatter.date(local)} $hour:$minute';
  }

  List<pw.Widget> _movementsBlock() {
    final movements = data.movements;
    if (movements.isEmpty) {
      return const [];
    }

    final rows = <pw.Widget>[
      _sectionTitle('MOVIMENTAÇÃO OPERACIONAL'),
      pw.SizedBox(height: 4),
    ];

    for (final movement in movements) {
      rows.add(_movementRow(movement));
    }

    return _keepTogether(60.0 + movements.length * 30, children: rows);
  }

  pw.Widget _movementRow(OperationalChecklistPdfMovement movement) {
    final details = <String>[
      if (movement.vehiclePlate != null) movement.vehiclePlate!,
      if (movement.responsibleName != null) movement.responsibleName!,
      if (movement.notes != null && movement.notes!.trim().isNotEmpty)
        movement.notes!,
    ];

    return pw.Container(
      width: double.infinity,
      margin: const pw.EdgeInsets.only(bottom: 6),
      padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: pw.BoxDecoration(
        border: pw.Border(
          left: pw.BorderSide(color: ContractPdfTheme.gold, width: 2),
        ),
        color: ContractPdfTheme.paper.withValues(0.7, null, null, null),
      ),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.SizedBox(
            width: 74,
            child: pw.Text(
              movement.kindLabel.toUpperCase(),
              style: pw.TextStyle(
                font: fonts.semiBold,
                fontSize: 8,
                letterSpacing: 0.8,
                color: ContractPdfTheme.gold,
              ),
            ),
          ),
          pw.SizedBox(
            width: 92,
            child: pw.Text(
              _dateTimeLabel(movement.occurredAt),
              style: _bodyStyle,
            ),
          ),
          pw.Expanded(
            child: pw.Text(
              details.isEmpty ? '—' : details.join('  •  '),
              style: _bodyMutedStyle,
            ),
          ),
        ],
      ),
    );
  }

  /// Conteúdo da seção ASSINATURAS (sem quebra forçada — o agrupamento final
  /// decide a página).
  List<pw.Widget> _signatureContent() {
    return [
      pw.Container(
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          children: [
            _sectionTitle('ASSINATURAS'),
            pw.SizedBox(height: 6),
            pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Expanded(
                  child: _signatureColumn('RESPONSÁVEL PELA SEPARAÇÃO'),
                ),
                pw.SizedBox(width: 16),
                pw.Expanded(
                  child: _signatureColumn('RESPONSÁVEL PELA CONFERÊNCIA'),
                ),
              ],
            ),
            pw.SizedBox(height: 12),
            pw.Text(
              'Assinatura manual — sem valor de assinatura digital.',
              style: pw.TextStyle(
                font: fonts.regular,
                fontSize: 7.5,
                color: ContractPdfTheme.inkMuted,
              ),
            ),
          ],
        ),
      ),
    ];
  }

  pw.Widget _signatureColumn(String label) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.center,
      children: [
        pw.Text(
          label,
          textAlign: pw.TextAlign.center,
          style: pw.TextStyle(
            font: fonts.semiBold,
            fontSize: 8,
            letterSpacing: 1.4,
            color: ContractPdfTheme.gold,
          ),
        ),
        pw.SizedBox(height: 18),
        pw.Container(width: 200, height: 0.9, color: ContractPdfTheme.ink),
        pw.SizedBox(height: 22),
        pw.Row(
          children: [
            pw.Expanded(child: pw.Container(width: 90, height: 0.6, color: ContractPdfTheme.hairline)),
            pw.SizedBox(width: 10),
            pw.Text('Nome', style: _bodyMutedStyle),
          ],
        ),
        pw.SizedBox(height: 16),
        pw.Row(
          children: [
            pw.Expanded(child: pw.Container(width: 90, height: 0.6, color: ContractPdfTheme.hairline)),
            pw.SizedBox(width: 10),
            pw.Text('Data', style: _bodyMutedStyle),
          ],
        ),
      ],
    );
  }

  /// Conteúdo da seção OBSERVAÇÕES OPERACIONAIS (sem quebra forçada — o
  /// agrupamento final decide a página).
  List<pw.Widget> _observationsContent() {
    final observed = <String>[
      if (data.lotNotes != null && data.lotNotes!.trim().isNotEmpty)
        'Lote: ${data.lotNotes!.trim()}',
      for (final movement in data.movements)
        if (movement.notes != null && movement.notes!.trim().isNotEmpty)
          '${movement.kindLabel} — ${movement.notes!.trim()}',
    ];

    return [
      pw.SizedBox(height: 10),
      _sectionTitle('OBSERVAÇÕES OPERACIONAIS'),
      pw.Container(
        height: 120,
        width: double.infinity,
        padding: const pw.EdgeInsets.all(10),
        decoration: pw.BoxDecoration(
          border: pw.Border.all(
            color: ContractPdfTheme.hairline,
            width: 0.6,
          ),
          borderRadius: pw.BorderRadius.circular(3),
        ),
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          children: [
            if (observed.isNotEmpty) ...[
              for (final note in observed)
                pw.Padding(
                  padding: const pw.EdgeInsets.only(bottom: 5),
                  child: pw.Text(note, style: _bodyStyle),
                ),
              pw.SizedBox(height: 6),
              pw.Container(height: 0.6, color: ContractPdfTheme.hairline),
              pw.SizedBox(height: 8),
            ],
            pw.Expanded(
              child: pw.Text(
                'Espaço para anotações manuais durante a operação.',
                style: _bodyMutedStyle,
              ),
            ),
          ],
        ),
      ),
    ];
  }

  /// Bloco final ASSINATURAS + OBSERVAÇÕES OPERACIONAIS.
  ///
  /// Migram juntos: se o espaço restante da página atual comportar o bloco
  /// inteiro, ele permanece ali (sem página extra); caso contrário, o bloco
  /// completo inicia na página seguinte. Nunca uma seção sem a outra.
  List<pw.Widget> _closingBlocks() {
    return _keepTogether(
      _closingBlockHeight,
      children: [
        ..._signatureContent(),
        ..._observationsContent(),
      ],
    );
  }

  pw.Widget _emptyNotice(String message) {
    return pw.Container(
      width: double.infinity,
      padding: const pw.EdgeInsets.all(10),
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: ContractPdfTheme.hairline, width: 0.6),
        borderRadius: pw.BorderRadius.circular(3),
      ),
      child: pw.Text(message, style: _bodyMutedStyle),
    );
  }
}
