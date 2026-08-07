import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/theme/app_colors.dart';
import '../core/theme/app_text_styles.dart';
import '../core/widgets/primary_button.dart';
import 'providers/app_bootstrap_provider.dart';
import 'router/app_router.dart';

class SplashScreen extends ConsumerWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bootstrap = ref.watch(appBootstrapProvider);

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
                    label: 'EventPRO — Gestão inteligente de eventos',
                    image: true,
                    child: Image.asset(
                      'assets/branding/eventpro_logo.png',
                      key: const Key('eventpro_brand_logo_splash'),
                      width: 420,
                      fit: BoxFit.contain,
                      excludeFromSemantics: true,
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
                'Versão 0.1.0',
                style: AppTextStyles.caption.copyWith(color: AppColors.white),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
