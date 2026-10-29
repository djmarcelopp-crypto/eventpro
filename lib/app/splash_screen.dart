import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../core/theme/app_colors.dart';
import '../core/theme/app_text_styles.dart';
import 'providers/app_bootstrap_provider.dart';
import 'router/app_router.dart';

final appVersionProvider = FutureProvider<String>((ref) async {
  final info = await PackageInfo.fromPlatform();
  return info.version;
});

/// TELA DE INICIALIZAÇÃO — composição da prancha `Tela de Abertura OPPERPRO
/// Minimalista.png`.
///
/// Usa **somente** o arquivo oficial da marca com a engrenagem dourada
/// (`opper_pro_lockup_metal.png`, byte a byte igual ao master entregue por
/// Marcelo), na proporção original, sem recorte, sem recolorir e sem tipografia
/// recriada. A assinatura "INTELIGÊNCIA PARA EVENTOS" já faz parte desse
/// arquivo — por isso ela não é desenhada de novo como texto aqui.
///
/// O trabalho aqui é só de ENCAIXE: escala, respiro e alinhamento — é isso que
/// dá presença à logo sem tocar na identidade.
///
/// Ordem da prancha: marca no centro óptico (~41% da altura), "Entrar" a ~75%
/// e a versão no rodapé.
class SplashScreen extends ConsumerWidget {
  const SplashScreen({super.key});

  /// Logo oficial OPPER PRO com a engrenagem dourada. Arquivo original.
  static const String logoAsset =
      'assets/branding/opper_pro/opper_pro_lockup_metal.png';

  /// Proporção real do arquivo (largura / altura). Nunca distorcida.
  static const double logoAspect = 2172 / 724;

  /// Fração do arquivo que a ARTE ocupa em largura (1837 de 2172) — o resto é
  /// margem preta que já vem no PNG. Usada só para converter "largura da arte"
  /// em "largura da caixa", sem recortar nada.
  static const double _artWidthShare = 1837 / 2172;

  /// A arte (lettering + assinatura) em 74% da tela, como na prancha. Teto de
  /// altura evita estouro em janelas baixas (desktop, paisagem, split view).
  static const double _artWidthFactor = 0.74;
  static const double _logoHeightBudget = 0.22;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bootstrap = ref.watch(appBootstrapProvider);
    final version = ref.watch(appVersionProvider).value;

    return Scaffold(
      // Preto puro: mesmo fundo dos PNGs oficiais, sem emenda e sem efeito.
      backgroundColor: Colors.black,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            final logoW = _logoWidth(
              width: width,
              height: constraints.maxHeight,
            );
            return Padding(
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 16),
              child: Column(
                children: [
                  // A marca ocupa o centro óptico da tela — um pouco acima do
                  // meio, como na prancha.
                  const Spacer(flex: 41),
                  _SplashBrand(
                    logoWidth: logoW,
                    logoHeight: logoW / logoAspect,
                  ),
                  const Spacer(flex: 25),
                  // ENTRADA — leva à tela de login (rota que já existe).
                  bootstrap.when(
                    data: (_) => _SplashEnterButton(
                      label: 'Entrar',
                      onPressed: () => context.go(AppRoutes.login),
                    ),
                    loading: () => const _SplashEnterButton(
                      label: 'Entrar',
                      isLoading: true,
                    ),
                    error: (error, stackTrace) => Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Não foi possível carregar os dados salvos.',
                          textAlign: TextAlign.center,
                          style: AppTextStyles.bodyLarge.copyWith(
                            color: AppColors.white,
                          ),
                        ),
                        const SizedBox(height: 16),
                        _SplashEnterButton(
                          label: 'Tentar novamente',
                          onPressed: () => ref.invalidate(appBootstrapProvider),
                        ),
                      ],
                    ),
                  ),
                  const Spacer(flex: 18),
                  Text(
                    'Versão ${version ?? '—'}',
                    style: AppTextStyles.caption.copyWith(
                      fontSize: 9.5,
                      letterSpacing: 1.4,
                      color: AppColors.white.withValues(alpha: 0.32),
                    ),
                  ),
                  const Spacer(flex: 7),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  /// Largura da caixa da logo: a ARTE ocupa [_artWidthFactor] da tela, mas a
  /// caixa do arquivo é maior porque o PNG traz margem preta. O teto por altura
  /// mantém a marca dentro da tela em janelas baixas, sempre na proporção do
  /// arquivo.
  double _logoWidth({required double width, required double height}) {
    final byWidth = (width * _artWidthFactor) / _artWidthShare;
    final byHeight = height * _logoHeightBudget * logoAspect;
    return byWidth < byHeight ? byWidth : byHeight;
  }
}

/// Marca: logo oficial com a engrenagem dourada, na proporção do arquivo.
///
/// A assinatura "INTELIGÊNCIA PARA EVENTOS" já vem dentro do PNG oficial, então
/// não é repetida como texto — o arquivo original é a única fonte da marca.
///
/// A entrada em cena é um fade curto e sem transformação geométrica. Ver
/// `docs/evidence/f4/splash-2610/RELATORIO.md`.
class _SplashBrand extends StatefulWidget {
  const _SplashBrand({required this.logoWidth, required this.logoHeight});

  final double logoWidth;
  final double logoHeight;

  @override
  State<_SplashBrand> createState() => _SplashBrandState();
}

class _SplashBrandState extends State<_SplashBrand>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 700),
  );

  late final Animation<double> _fade = CurvedAnimation(
    parent: _controller,
    curve: Curves.easeOut,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.value = 1;
    } else if (_controller.status == AnimationStatus.dismissed) {
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _fade,
      child: Image.asset(
        SplashScreen.logoAsset,
        // Chave preservada da abertura anterior (teste de homologação).
        key: const Key('eventpro_brand_logo_splash'),
        width: widget.logoWidth,
        height: widget.logoHeight,
        fit: BoxFit.contain,
        filterQuality: FilterQuality.high,
        semanticLabel: 'OPPER PRO — Inteligência para eventos',
      ),
    );
  }
}

/// Botão de entrada no estilo minimalista aprovado: contorno dourado fino,
/// fundo preto e texto dourado. Deliberadamente NÃO usa o `PrimaryButton`
/// compartilhado, que é preenchido e de largura total — aquele estilo continua
/// valendo nas demais telas.
class _SplashEnterButton extends StatelessWidget {
  const _SplashEnterButton({
    required this.label,
    this.onPressed,
    this.isLoading = false,
  });

  static const double width = 226;
  static const double height = 46;

  final String label;
  final VoidCallback? onPressed;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    const gold = AppColors.primary;
    return SizedBox(
      width: width,
      height: height,
      child: OutlinedButton(
        onPressed: isLoading ? null : onPressed,
        style: OutlinedButton.styleFrom(
          foregroundColor: gold,
          disabledForegroundColor: gold.withValues(alpha: 0.45),
          backgroundColor: Colors.black,
          side: BorderSide(color: gold.withValues(alpha: 0.55), width: 1),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
          padding: EdgeInsets.zero,
          textStyle: const TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w500,
            letterSpacing: 2.8,
          ),
        ),
        child: isLoading
            ? const SizedBox(
                height: 16,
                width: 16,
                child: CircularProgressIndicator(
                  strokeWidth: 1.5,
                  color: gold,
                ),
              )
            : Text(label),
      ),
    );
  }
}
