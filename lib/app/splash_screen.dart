import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../core/theme/app_colors.dart';
import '../core/theme/app_text_styles.dart';
import '../core/widgets/primary_button.dart';
import 'providers/app_bootstrap_provider.dart';
import 'router/app_router.dart';

final appVersionProvider = FutureProvider<String>((ref) async {
  final info = await PackageInfo.fromPlatform();
  return info.version;
});

class SplashScreen extends ConsumerWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bootstrap = ref.watch(appBootstrapProvider);
    final version = ref.watch(appVersionProvider).value;

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const SizedBox.shrink(),
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Semantics(
                    label: 'OPPERAI — Inteligência para Eventos',
                    image: true,
                    child: Image.asset(
                      'assets/branding/operai/operai_wordmark.png',
                      key: const Key('eventpro_brand_logo_splash'),
                      width: 420,
                      fit: BoxFit.contain,
                      excludeFromSemantics: true,
                    ),
                  ),
                  const SizedBox(height: 12),
                  // Assinatura institucional. Renderizada como texto (e não
                  // recortada do lockup) porque a tagline do master é uma linha
                  // de ~50:1 de proporção — no tamanho de exibição da tela de
                  // entrada ela ficaria ilegível.
                  Text(
                    'INTELIGÊNCIA PARA EVENTOS',
                    textAlign: TextAlign.center,
                    style: AppTextStyles.caption.copyWith(
                      color: AppColors.secondaryText,
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                      letterSpacing: 3,
                    ),
                  ),
                  const SizedBox(height: 32),
                  bootstrap.when(
                    data: (_) => PrimaryButton(
                      label: 'Entrar',
                      onPressed: () => context.go(AppRoutes.dashboard),
                    ),
                    loading: () =>
                        const PrimaryButton(label: 'Entrar', isLoading: true),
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
                        PrimaryButton(
                          label: 'Tentar novamente',
                          onPressed: () => ref.invalidate(appBootstrapProvider),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              Text(
                'Versão ${version ?? '—'}',
                style: AppTextStyles.caption.copyWith(color: AppColors.white),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
