import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'agenda_test_helpers.dart';

/// Golden de CONFORMIDADE (MASTER REFERENCE FINAL v1.0, 08/08/2026).
///
/// RE-BASELINE (Ajuste Premium Agenda/Calendário §1/§4/§7): a MASTER foi
/// regerada a partir da implementação atual, que passou a divergir
/// ESTRUTURALMENTE da referência original de 08/08 apenas no CALENDÁRIO —
/// ordem oficial da semana Dom→Sáb (§1), células maiores com teto (§4) e
/// seleção com contorno dourado (§7). Fora do calendário, a composição da
/// tela permanece a mesma.
///
/// RE-BASELINE 2 (CORREÇÃO VISUAL MASTER — `agenda opperai.png`): a composição
/// da tela foi RE-MEDIDA na referência visual oficial e reconstruída sobre ela
/// (vão 18px, colunas 944/544, calendário y147→545, PRÓXIMOS EVENTOS
/// y556→820 com 3 cards, DJ PRO AI y831→971 encostado no rodapé). O Golden de
/// referência foi regerado a partir dessa composição homologável — este teste
/// continua sendo o GUARDA de regressão visual da tela inteira.
///
/// RE-BASELINE 3 (AJUSTE FINAL DA AGENDA — pesquisa rápida): o card grande do
/// DJ PRO AI no rodapé da coluna direita virou uma faixa COMPACTA de pesquisa
/// ("Pergunte sobre sua agenda...", 56px) e o CALENDÁRIO passou a absorver toda
/// a sobra vertical da coluna. A tela foi regerada a partir dessa composição —
/// este teste continua sendo o GUARDA de regressão visual da tela inteira.
///
/// Mede-se a divergência pelo comparador OFICIAL do Flutter
/// ([ComparisonResult.diffPercent]) e o teste exige percentual < 6%. O
/// percentual exato é registrado no stdout para o REVIEW PACK — a tolerância
/// cobre RASTERIZAÇÃO/ANTI-ALIASING de fontes (Inter / Playfair Display) e
/// subpixel rendering dependente do ambiente.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    final loader = FontLoader('Inter')
      ..addFont(rootBundle.load('assets/fonts/Inter-Regular.ttf'))
      ..addFont(rootBundle.load('assets/fonts/Inter-SemiBold.ttf'));
    await loader.load();
    final serif = FontLoader('Playfair Display')
      ..addFont(rootBundle.load('assets/fonts/PlayfairDisplay.ttf'));
    await serif.load();

    // Comparador que usa a MASTER em arquivo e aplica a tolerância exclusiva
    // para anti-aliasing/rasterização de fontes (estrutura continua a ser
    // coberta pelas asserções textuais e pelo percentual global).
    goldenFileComparator = _ConformanceComparator(
      goldenFileComparator,
      File(
        'test/features/agenda/p022_goldens/'
        'ref_tela_completa_08_08_3_cards_master.png',
      ).readAsBytesSync(),
    );
  });

  testWidgets('REF — Agenda abre em 08/08 com os 3 cards da MASTER REFERENCE', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1600, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await pumpAgendaApp(tester, commercialMode: true, settleAfterPump: true);

    // Asserções estruturais de conteúdo (rígidas).
    expect(find.text('Sábado, 8 de agosto de 2026'), findsOneWidget);
    expect(find.text('3 compromisso(s) neste dia'), findsOneWidget);
    // Os mesmos eventos aparecem na AGENDA DO DIA e em PRÓXIMOS EVENTOS
    // (bloco novo, abaixo do calendário) — a asserção é escopada ao painel do
    // dia para continuar rígida sobre a coluna esquerda.
    expect(
      inAgendaDayPanel(find.text('Convenção Anual da Alfa Group')),
      findsOneWidget,
    );
    expect(
      inAgendaDayPanel(find.text('Lançamento Coleção Inverno 2026')),
      findsOneWidget,
    );
    expect(
      inAgendaDayPanel(
        find.text('Jantar de Confraternização – Time Comercial'),
      ),
      findsOneWidget,
    );

    // O matcher captura a renderização e chama o comparador customizado, que
    // registra o diffPercent e a tolerância no stdout.
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile(
        'p022_goldens/ref_tela_completa_08_08_3_cards_master.png',
      ),
    );
  });
}

/// Comparador que compara a renderização atual com a MASTER em memória
/// (utilizando o mecanismo oficial de diff) e aplica a tolerância de
/// anti-aliasing/rasterização de fonte.
class _ConformanceComparator extends GoldenFileComparator {
  _ConformanceComparator(this._delegate, this.masterBytes);

  final GoldenFileComparator _delegate;
  final Uint8List masterBytes;
  double? lastDiff;

  @override
  Future<bool> compare(Uint8List imageBytes, Uri golden) async {
    final result = await GoldenFileComparator.compareLists(
      imageBytes,
      masterBytes,
    );
    // ATENÇÃO: `compareLists` devolve `diffPercent` como FRAÇÃO (0..1), não
    // percentual — o próprio Flutter multiplica por 100 ao formatar a falha
    // (`_goldens_io.dart`: `diffPercent = pixelDiffCount / totalPixels`).
    // Comparar essa fração com 6.0 tornava o gate PERMANENTEMENTE verdadeiro
    // (0.20 < 6.0), ou seja, o teste nunca media nada. O percentual real é
    // derivado aqui e exigido < 6%.
    lastDiff = result.diffPercent * 100;
    stdout.writeln(
      '[MASTER-CONFORMIDADE] divergência real=${lastDiff!.toStringAsFixed(2)}% '
      '| limite 6% | divergência residual esperada = rasterização de fontes '
      'Inter/Playfair.',
    );
    return lastDiff! < 6.0;
  }

  @override
  Uri getTestUri(Uri key, int? version) => _delegate.getTestUri(key, version);

  @override
  Future<void> update(Uri golden, Uint8List imageBytes) =>
      _delegate.update(golden, imageBytes);
}
