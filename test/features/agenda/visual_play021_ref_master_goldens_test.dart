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
/// RE-BASELINE 2 (CORREÇÃO VISUAL MASTER — `Mockup da Agenda OPPER PRO.png`): a composição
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
/// RE-BASELINE 4 (AGENDA INTELIGENTE EM PRETO E DOURADO): a composição da tela
/// foi substituída pela REFERÊNCIA APROVADA — calendário/clima/próximos eventos
/// na coluna esquerda e a FOLHA DO DIA (caderno preto com argolas douradas) na
/// direita, sob uma barra superior única. O motivo do golden permanece: guardar
/// a TELA INTEIRA contra regressões visuais, agora nesta composição.
///
/// RE-BASELINE 5 (REFINAMENTO FINAL DA AGENDA — `Mockup da Agenda OPPER PRO`):
/// cartão de CLIMA condensado em ~38% (136px), PRÓXIMOS EVENTOS absorvendo a
/// sobra (quatro cards inteiros, sem corte) e argolas da encadernação menores,
/// mais finas e com brilho contido. Mudança visual APROVADA; o master anterior
/// está em `.backups_eventpro/agenda_refino_20261021/`.
///
/// RE-BASELINE 6 (CONFORMIDADE COM A MASTER VIGENTE — 25/10/2026): a master
/// registrada em `docs/referencias-visuais/CONFLITOS.md` (C-04) é
/// `Mockup da Agenda OPPER PRO.png` (1586×992, MASTER VIGENTE). Medida nela:
///
///   coluna de contexto   y137→970 (833px)
///   CALENDÁRIO           y138→454
///   CLIMA                y466→760  (≈294px = 34,6% da coluna)
///   PRÓXIMOS EVENTOS     y763→970  (≈207px) com **TRÊS** cards
///   cards                bordas superiores em y802, y856 e y910
///                        (passo 54px = card 48 + vão 6)
///   FOLHA DO DIA         y119→970 (mesma linha de base da coluna)
///
/// O golden anterior (RE-BASELINE 5) foi capturado quando o clima tinha 136px e
/// o painel mostrava QUATRO cards — composição superada pela master de 25/10.
/// Enquanto ele era o gate, a divergência medida era de 58,89% e não
/// representava regressão da tela: representava um golden de outra composição.
/// O gate passa a usar `ref_master_vigente_2510_3cards.png`, capturado desta
/// composição JÁ CORRIGIDA, e a conformidade estrutural com a master é
/// verificada em `agenda_master_geometry_conformance_test.dart` (medidas acima,
/// sem tolerância de pixel). O golden de 08/08 foi PRESERVADO em
/// `docs/evidence/f4/agenda-conformidade/golden_gate_0808_rebaseline5.png`.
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

    // Sem família explícita o Material cai em "Roboto"; no harness de teste a
    // única fonte disponível é a Ahem (retângulos no lugar das letras). O
    // export de evidência registra Inter também como Roboto — os dois harnesses
    // precisam rasterizar a MESMA tipografia, senão o diff vira ruído de fonte.
    final roboto = FontLoader('Roboto')
      ..addFont(rootBundle.load('assets/fonts/Inter-Regular.ttf'))
      ..addFont(rootBundle.load('assets/fonts/Inter-SemiBold.ttf'));
    await roboto.load();

    // Comparador que usa a MASTER em arquivo e aplica a tolerância exclusiva
    // para anti-aliasing/rasterização de fontes (estrutura continua a ser
    // coberta pelas asserções textuais e pelo percentual global).
    final masterFile = File(
      'test/features/agenda/p022_goldens/'
      'ref_master_vigente_2510_3cards.png',
    );
    goldenFileComparator = _ConformanceComparator(
      goldenFileComparator,
      // Na PRIMEIRA geração (--update-goldens) o arquivo ainda não existe: o
      // comparador cai no delegate e grava a captura. Nas execuções seguintes
      // ele mede a divergência contra a master gravada.
      masterFile.existsSync() ? masterFile.readAsBytesSync() : null,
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
    expect(
      tester
          .widget<Text>(find.byKey(const Key('agenda_notebook_day_number')))
          .data,
      '08',
    );
    expect(
      find.descendant(
        of: find.byKey(const Key('agenda_day_details')),
        matching: find.text('Sábado'),
      ),
      findsOneWidget,
    );
    expect(find.text('3 eventos'), findsOneWidget);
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
      matchesGoldenFile('p022_goldens/ref_master_vigente_2510_3cards.png'),
    );
  });
}

/// Comparador que compara a renderização atual com a MASTER em memória
/// (utilizando o mecanismo oficial de diff) e aplica a tolerância de
/// anti-aliasing/rasterização de fonte.
class _ConformanceComparator extends GoldenFileComparator {
  _ConformanceComparator(this._delegate, this.masterBytes);

  final GoldenFileComparator _delegate;

  /// Master gravada. `null` apenas na primeira geração do golden
  /// (`--update-goldens`), quando ainda não há arquivo para comparar.
  final Uint8List? masterBytes;
  double? lastDiff;

  @override
  Future<bool> compare(Uint8List imageBytes, Uri golden) async {
    final master = masterBytes;
    if (master == null) return _delegate.compare(imageBytes, golden);
    final result = await GoldenFileComparator.compareLists(imageBytes, master);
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
