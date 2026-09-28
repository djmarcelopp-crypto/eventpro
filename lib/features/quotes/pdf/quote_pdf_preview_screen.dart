import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:printing/printing.dart';

import '../../../app/router/app_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/primary_button.dart';
import '../utils/quotes_navigation.dart';
import '../widgets/quote_not_found_state.dart';
import 'models/quote_pdf_background_type.dart';
import 'models/quote_pdf_export_result.dart';
import 'models/quote_pdf_preview_state.dart';
import 'providers/quote_pdf_preview_controller.dart';
import 'services/quote_pdf_export_service.dart';

class QuotePdfPreviewScreen extends ConsumerWidget {
  const QuotePdfPreviewScreen({super.key, required this.quoteId});

  final String quoteId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(quotePdfPreviewControllerProvider(quoteId));

    return Scaffold(
      key: const Key('quote_pdf_preview_screen'),
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          tooltip: 'Voltar',
          onPressed: () => QuotesNavigation.leaveQuotePdf(context),
        ),
        title: Text(
          _appBarTitle(state),
          style: AppTextStyles.headlineMedium.copyWith(fontSize: 20),
        ),
        backgroundColor: AppColors.background,
        foregroundColor: AppColors.white,
        elevation: 0,
      ),
      backgroundColor: AppColors.background,
      body: _buildBody(context, ref, state),
      bottomNavigationBar: _buildExportBar(context, ref, state),
    );
  }

  String _appBarTitle(QuotePdfPreviewState state) {
    if (state is QuotePdfPreviewReady) {
      // O número do orçamento permanece apenas dentro do documento; o
      // cabeçalho da interface fica simples.
      return 'ORÇAMENTO';
    }

    return 'PDF do orçamento';
  }

  Widget? _buildExportBar(
    BuildContext context,
    WidgetRef ref,
    QuotePdfPreviewState state,
  ) {
    if (state is! QuotePdfPreviewReady) {
      return null;
    }

    return Container(
      key: const Key('quote_pdf_export_bar'),
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  key: const Key('quote_pdf_edit_quote_button'),
                  onPressed: () => _openEdit(context, ref),
                  icon: const Icon(Icons.edit_outlined, size: 18),
                  label: const Text('Editar orçamento'),
                ),
              ),
              const SizedBox(height: 10),
              PrimaryButton(
                key: const Key('quote_pdf_export_button'),
                label: 'Gerar PDF',
                isLoading: state.isExporting,
                onPressed: state.isExporting
                    ? null
                    : () => _handleExport(context, ref),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBody(
    BuildContext context,
    WidgetRef ref,
    QuotePdfPreviewState state,
  ) {
    return switch (state) {
      QuotePdfPreviewLoading() => const Center(
        key: Key('quote_pdf_preview_loading'),
        child: CircularProgressIndicator(color: AppColors.primary),
      ),
      QuotePdfPreviewNotFound() => QuoteNotFoundState(
        key: const Key('quote_pdf_preview_not_found'),
        onBack: () => QuotesNavigation.leaveQuotePdf(context),
      ),
      QuotePdfPreviewBlocked(:final message) => _BlockedState(
        key: const Key('quote_pdf_preview_blocked'),
        message: message,
        onBack: () => QuotesNavigation.leaveQuotePdf(context),
      ),
      QuotePdfPreviewError() => _ErrorState(
        key: const Key('quote_pdf_preview_error'),
        onBack: () => QuotesNavigation.leaveQuotePdf(context),
      ),
      QuotePdfPreviewReady(:final bytes, :final filename) => Column(
        children: [
          _buildBackgroundSelector(context, ref),
          Expanded(
            child: PdfPreview(
              key: const Key('quote_pdf_preview'),
              build: (_) async => bytes,
              pdfFileName: filename,
              allowPrinting: false,
              allowSharing: false,
              useActions: false,
              canChangePageFormat: false,
              canChangeOrientation: false,
              canDebug: false,
              scrollViewDecoration: const BoxDecoration(
                color: AppColors.background,
              ),
              pdfPreviewPageDecoration: BoxDecoration(
                color: Colors.white,
                border: Border.all(
                  color: AppColors.primary.withValues(alpha: 0.45),
                  width: 1,
                ),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x66000000),
                    blurRadius: 14,
                    offset: Offset(0, 6),
                  ),
                ],
              ),
              previewPageMargin: const EdgeInsets.symmetric(
                horizontal: 28,
                vertical: 20,
              ),
            ),
          ),
        ],
      ),
    };
  }

  Widget _buildBackgroundSelector(BuildContext context, WidgetRef ref) {
    final controller = ref.read(
      quotePdfPreviewControllerProvider(quoteId).notifier,
    );
    final current = controller.backgroundType;

    return Container(
      key: const Key('quote_pdf_background_selector'),
      width: double.infinity,
      color: AppColors.surface,
      padding: const EdgeInsets.fromLTRB(16, 12, 0, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Row(
              children: [
                const Icon(
                  Icons.palette_outlined,
                  size: 20,
                  color: AppColors.secondaryText,
                ),
                const SizedBox(width: 8),
                Text(
                  'Estilo do documento',
                  style: AppTextStyles.bodyMedium.copyWith(
                    color: AppColors.white,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 108,
            child: ListView.builder(
              key: const Key('quote_pdf_style_list'),
              scrollDirection: Axis.horizontal,
              itemCount: QuotePdfBackgroundType.values.length,
              itemBuilder: (context, index) {
                final type = QuotePdfBackgroundType.values[index];
                return _BackgroundCard(
                  type: type,
                  selected: type == current,
                  onTap: () => controller.setBackgroundType(type),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _handleExport(BuildContext context, WidgetRef ref) async {
    final controller = ref.read(
      quotePdfPreviewControllerProvider(quoteId).notifier,
    );

    // Garante que o PDF esteja gerado e atualizado antes de salvar/exportar.
    await controller.regeneratePdf();
    if (!context.mounted) {
      return;
    }

    final result = await controller.exportPdf();

    if (!context.mounted) {
      return;
    }

    if (result is QuotePdfExportFailed) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          key: Key('quote_pdf_export_error_snackbar'),
          content: Text(PlatformQuotePdfExportService.genericErrorMessage),
        ),
      );
    }
  }

  Future<void> _openEdit(BuildContext context, WidgetRef ref) async {
    final updated = await context.push<bool>(AppRoutes.quotesEdit(quoteId));

    if (!context.mounted) {
      return;
    }

    if (updated == true) {
      await ref
          .read(quotePdfPreviewControllerProvider(quoteId).notifier)
          .regeneratePdf();
    }
  }
}

class _BlockedState extends StatelessWidget {
  const _BlockedState({super.key, required this.message, required this.onBack});

  final String message;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              message,
              style: AppTextStyles.bodyLarge,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            PrimaryButton(
              key: const Key('quote_pdf_blocked_back_button'),
              label: 'Voltar',
              onPressed: onBack,
            ),
          ],
        ),
      ),
    );
  }
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({super.key, required this.onBack});

  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Não foi possível gerar o PDF deste orçamento.',
              style: AppTextStyles.bodyLarge,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            PrimaryButton(
              key: const Key('quote_pdf_error_back_button'),
              label: 'Voltar',
              onPressed: onBack,
            ),
          ],
        ),
      ),
    );
  }
}

class _BackgroundCard extends StatelessWidget {
  const _BackgroundCard({
    required this.type,
    required this.selected,
    required this.onTap,
  });

  final QuotePdfBackgroundType type;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 14),
      child: AnimatedContainer(
        key: Key('quote_pdf_background_${type.name}'),
        duration: const Duration(milliseconds: 200),
        width: 150,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: const Color(0xFF1A1A1E),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected ? type.accent : const Color(0xFF2C2C30),
            width: selected ? 2 : 1,
          ),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: type.accent.withValues(alpha: 0.30),
                    blurRadius: 12,
                    spreadRadius: 1,
                  ),
                ]
              : const [],
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Icon(
                    type.icon,
                    color: selected ? type.accent : Colors.grey,
                    size: 22,
                  ),
                  if (selected)
                    Icon(
                      Icons.check_circle_rounded,
                      color: type.accent,
                      size: 16,
                    ),
                ],
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    type.label,
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: selected ? FontWeight.bold : FontWeight.w500,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    type.summary,
                    style: const TextStyle(color: Colors.grey, fontSize: 10),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
