import 'dart:math' as math;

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

/// TELA DE INICIALIZAÇÃO — identidade visual aprovada.
///
/// A composição (símbolo + nome + assinatura "INTELIGÊNCIA PARA EVENTOS") é a
/// ARTE APROVADA, exibida sem recorte e sem reescala não proporcional. Aqui só
/// se ajusta o ENCAIXE: a arte mantém o tamanho aprovado, o botão Entrar fica
/// logo abaixo dela e a versão continua discreta no rodapé.
class SplashScreen extends ConsumerWidget {
  const SplashScreen({super.key});

  /// Arte aprovada (1586×992, mesma proporção do mockup de referência).
  static const String _artAsset =
      'assets/branding/opper_pro/opper_pro_splash.png';

  /// Proporção do arquivo (largura / altura), usada para limitar o encaixe.
  static const double _artAspect = 1586 / 992;

  /// Largura máxima da arte — mantém o tamanho aprovado da logo (~358 px
  /// visíveis em 1584 px de janela).
  static const double _maxArtWidth = 620;

  /// Respiro entre a assinatura da logo e o botão Entrar.
  static const double _artToButtonGap = 48;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bootstrap = ref.watch(appBootstrapProvider);
    final version = ref.watch(appVersionProvider).value;

    return Scaffold(
      // O master é preto puro: com o fundo igual, a arte encosta na janela sem
      // emenda visível (o #121212 do tema abriria um retângulo em volta).
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 26),
          child: Column(
            children: [
              // MARCA + ENTRADA — grupo único, centrado: é isso que aproxima o
              // botão da logo sem mexer no tamanho da arte.
              Expanded(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    const groupPadding = 20.0;
                    final availableForArt = math.max(
                      120.0,
                      constraints.maxHeight -
                          _artToButtonGap -
                          _SplashEnterButton.height -
                          groupPadding * 2,
                    );
                    final byWidth = math.min(
                      _maxArtWidth,
                      constraints.maxWidth * 0.42,
                    );
                    final width = math.min(byWidth, availableForArt * _artAspect);
                    return Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Image.asset(
                            _artAsset,
                            key: const Key('eventpro_brand_logo_splash'),
                            width: width,
                            fit: BoxFit.contain,
                            alignment: Alignment.center,
                            filterQuality: FilterQuality.high,
                            semanticLabel:
                                'OPPER PRO — Inteligência para Eventos',
                          ),
                          const SizedBox(height: _artToButtonGap),
                          // ENTRADA — mesmo fluxo de navegação de antes.
                          bootstrap.when(
                            data: (_) => _SplashEnterButton(
                              label: 'Entrar',
                              onPressed: () =>
                                  context.go(AppRoutes.dashboard),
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
                                  onPressed: () =>
                                      ref.invalidate(appBootstrapProvider),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
              Text(
                'Versão ${version ?? '—'}',
                style: AppTextStyles.caption.copyWith(
                  color: AppColors.white.withValues(alpha: 0.75),
                ),
              ),
            ],
          ),
        ),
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

  static const double width = 236;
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
          side: BorderSide(color: gold.withValues(alpha: 0.6), width: 1),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(6),
          ),
          padding: EdgeInsets.zero,
          textStyle: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w500,
            letterSpacing: 2.6,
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
