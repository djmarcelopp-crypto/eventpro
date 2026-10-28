import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../theme/app_colors.dart';
import '../theme/app_icons.dart';
import 'app_shell_destination.dart';
import 'app_shell_shortcuts.dart';

/// Editor dos atalhos da barra inferior.
///
/// Aberto pela gaveta ("Personalizar atalhos"). Quatro vagas fixas, ordem por
/// arraste. Tipografia ampliada: o público do produto tem 45+ e esta é uma tela
/// de configuração — nada de microtexto.
Future<void> showAppShellShortcutsEditor(BuildContext context, WidgetRef ref) {
  final current = ref.read(appShellShortcutsProvider).value;
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black.withValues(alpha: 0.75),
    builder: (_) => _ShortcutsSheet(initial: current),
  );
}

class _ShortcutsSheet extends ConsumerStatefulWidget {
  const _ShortcutsSheet({required this.initial});

  final List<String>? initial;

  @override
  ConsumerState<_ShortcutsSheet> createState() => _ShortcutsSheetState();
}

class _ShortcutsSheetState extends ConsumerState<_ShortcutsSheet> {
  late List<String> _selected = List.of(
    widget.initial ?? defaultAppShellShortcutRoutes,
  );
  bool _saving = false;

  static const _line = Color(0x1AFFFFFF);

  AppShellDestination _destination(String route) =>
      appShellDestinations.firstWhere(
        (destination) => destination.route == route,
        orElse: () => appShellDestinations.first,
      );

  List<AppShellDestination> get _available => [
    for (final destination in appShellShortcutCandidates)
      if (!_selected.contains(destination.route)) destination,
  ];

  bool get _canSave => _selected.length == appShellShortcutSlots && !_saving;

  void _remove(String route) {
    if (_selected.length <= 1) return;
    setState(() => _selected = List.of(_selected)..remove(route));
  }

  void _add(String route) {
    if (_selected.length >= appShellShortcutSlots) return;
    if (_selected.contains(route)) return;
    setState(() => _selected = List.of(_selected)..add(route));
  }

  /// `onReorderItem` já entrega o índice de destino ajustado.
  void _reorder(int oldIndex, int newIndex) {
    setState(() {
      final next = List.of(_selected);
      next.insert(newIndex, next.removeAt(oldIndex));
      _selected = next;
    });
  }

  Future<void> _save() async {
    if (!_canSave) return;
    setState(() => _saving = true);
    bool ok;
    try {
      ok = await ref
          .read(appShellShortcutsProvider.notifier)
          .save(_selected);
    } catch (error) {
      debugPrint('[app-shell-shortcuts] falha ao salvar atalhos: $error');
      ok = false;
    }
    if (!mounted) return;
    setState(() => _saving = false);
    if (ok) Navigator.of(context).pop();
  }

  void _reset() {
    setState(() => _selected = List.of(defaultAppShellShortcutRoutes));
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Container(
        margin: const EdgeInsets.fromLTRB(10, 0, 10, 10),
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.88,
        ),
        decoration: BoxDecoration(
          color: const Color(0xFF0B0B0C),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.primary.withValues(alpha: 0.28)),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 8),
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.white.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 14, 10, 0),
              child: Row(
                children: [
                  Icon(Icons.tune_rounded, size: 18, color: AppColors.primary),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Text(
                      'Atalhos da barra',
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: AppColors.white,
                      ),
                    ),
                  ),
                  IconButton(
                    key: const Key('app_shell_shortcuts_close'),
                    onPressed: () => Navigator.of(context).pop(),
                    tooltip: 'Fechar',
                    iconSize: 22,
                    color: AppColors.white.withValues(alpha: 0.55),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 2, 18, 12),
              child: Text(
                'Escolha quatro atalhos. Arraste para mudar a ordem. '
                'A Visão Geral fica sempre no primeiro item.',
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 13,
                  height: 1.4,
                  color: AppColors.white.withValues(alpha: 0.62),
                ),
              ),
            ),
            // Corpo rolável único: em telas baixas (ou com o teclado aberto) as
            // quatro vagas, o aviso e a lista de módulos precisam rolar juntos —
            // um Column rígido estourava o sheet.
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ReorderableListView.builder(
                      key: const Key('app_shell_shortcuts_editor'),
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      buildDefaultDragHandles: false,
                      itemCount: _selected.length,
                      onReorderItem: _reorder,
                      proxyDecorator: (child, index, animation) =>
                          Material(color: Colors.transparent, child: child),
                      itemBuilder: (context, index) {
                        final destination = _destination(_selected[index]);
                        return _SlotTile(
                          key: ValueKey('slot_${destination.route}'),
                          index: index,
                          destination: destination,
                          onRemove: () => _remove(destination.route),
                        );
                      },
                    ),
                    if (_selected.length < appShellShortcutSlots)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(18, 8, 18, 0),
                        child: Text(
                          'Faltam ${appShellShortcutSlots - _selected.length} '
                          'para poder salvar.',
                          key: const Key('app_shell_shortcuts_pending'),
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 12.5,
                            color: AppColors.primary.withValues(alpha: 0.9),
                          ),
                        ),
                      ),
                    const SizedBox(height: 14),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 18),
                      child: Row(
                        children: [
                          Text(
                            'ADICIONAR',
                            style: TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 1.6,
                              color: AppColors.white.withValues(alpha: 0.5),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(child: Container(height: 1, color: _line)),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(14, 0, 14, 6),
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final destination in _available)
                            _AddChip(
                              key: Key(
                                'app_shell_shortcut_add_${destination.label}',
                              ),
                              destination: destination,
                              enabled: _selected.length < appShellShortcutSlots,
                              onTap: () => _add(destination.route),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Container(height: 1, color: _line),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 16, 12),
              child: Row(
                children: [
                  TextButton(
                    key: const Key('app_shell_shortcuts_reset'),
                    onPressed: _reset,
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.white.withValues(alpha: 0.7),
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      minimumSize: const Size(0, 46),
                      textStyle: const TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 13,
                      ),
                    ),
                    child: const Text('Restaurar padrão'),
                  ),
                  const Spacer(),
                  SizedBox(
                    height: 46,
                    width: 140,
                    child: FilledButton(
                      key: const Key('app_shell_shortcuts_save'),
                      onPressed: _canSave ? _save : null,
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        disabledBackgroundColor: AppColors.primary.withValues(
                          alpha: 0.22,
                        ),
                        foregroundColor: Colors.black,
                        disabledForegroundColor: Colors.black.withValues(
                          alpha: 0.45,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                        textStyle: const TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.2,
                        ),
                      ),
                      child: _saving
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 1.8,
                                color: Colors.black,
                              ),
                            )
                          : const Text('SALVAR'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Um dos quatro slots: posição, módulo, remover e alça de arraste.
class _SlotTile extends StatelessWidget {
  const _SlotTile({
    super.key,
    required this.index,
    required this.destination,
    required this.onRemove,
  });

  final int index;
  final AppShellDestination destination;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Container(
        padding: const EdgeInsets.fromLTRB(10, 8, 4, 8),
        decoration: BoxDecoration(
          color: AppColors.white.withValues(alpha: 0.024),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.white.withValues(alpha: 0.07)),
        ),
        child: Row(
          children: [
            SizedBox(
              width: 16,
              child: Text(
                '${index + 1}',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: AppColors.primary.withValues(alpha: 0.8),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Container(
              width: 38,
              height: 38,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: AppColors.primary.withValues(alpha: 0.32),
                ),
              ),
              child: AppIcon(
                destination.glyph,
                size: 18,
                color: AppColors.primary,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                destination.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: AppColors.white.withValues(alpha: 0.92),
                ),
              ),
            ),
            IconButton(
              key: Key('app_shell_shortcut_remove_${destination.label}'),
              onPressed: onRemove,
              iconSize: 20,
              tooltip: 'Remover',
              color: AppColors.white.withValues(alpha: 0.45),
              icon: const Icon(Icons.close_rounded),
            ),
            ReorderableDragStartListener(
              index: index,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Icon(
                  Icons.drag_handle_rounded,
                  size: 22,
                  color: AppColors.white.withValues(alpha: 0.4),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Destino disponível para ocupar uma das quatro vagas.
class _AddChip extends StatelessWidget {
  const _AddChip({
    super.key,
    required this.destination,
    required this.enabled,
    required this.onTap,
  });

  final AppShellDestination destination;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: enabled ? onTap : null,
      borderRadius: BorderRadius.circular(9),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(9),
          border: Border.all(
            color: AppColors.primary.withValues(alpha: enabled ? 0.22 : 0.08),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.add_rounded,
              size: 15,
              color: AppColors.primary.withValues(alpha: enabled ? 0.9 : 0.3),
            ),
            const SizedBox(width: 6),
            Text(
              destination.label,
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 13,
                color: AppColors.white.withValues(alpha: enabled ? 0.78 : 0.3),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
