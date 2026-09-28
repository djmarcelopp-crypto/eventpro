import 'package:eventpro/core/lookup/providers/http_client_provider.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../equipment/models/equipment.dart';
import '../../equipment/models/equipment_category.dart';
import '../../equipment/providers/equipment_category_provider.dart';
import '../../equipment/providers/equipment_provider.dart';
import '../../equipment/providers/quote_equipment_provider.dart';
import '../../quotes/providers/quotes_provider.dart';
import '../data/alibaba_cloud_secret_provider.dart';
import '../data/alibaba_cloud_visual_config.dart';
import '../data/alibaba_cloud_visual_render_provider.dart';
import '../data/mock_visual_render_provider.dart';
import '../data/visual_preview_image_exporter.dart';
import '../domain/visual_render_provider.dart';
import '../models/visual_brief.dart';
import '../models/visual_direction.dart';
import '../models/visual_render_request.dart';
import '../models/visual_render_result.dart';
import '../models/visual_scene.dart';
import '../services/visual_brief_builder.dart';
import '../services/visual_scene_builder.dart';

/// Fonte da configuração Alibaba Cloud (workspace + região).
final alibabaCloudVisualConfigResolverProvider =
    Provider<AlibabaCloudVisualConfigResolver>((ref) {
      return const EnvAlibabaCloudVisualConfigResolver();
    });

/// Fonte da API key Alibaba Cloud (build-time, fail-closed).
final alibabaCloudSecretProviderProvider = Provider<AlibabaCloudSecretProvider>(
  (ref) {
    return const LocalAlibabaCloudSecretProvider();
  },
);

/// Adapter real do Alibaba Cloud Model Studio (`wan2.7-image-pro`).
///
/// Só é usado quando a configuração (workspace) está presente na seleção
/// abaixo — nenhuma outra camada conhece esta classe.
final alibabaCloudVisualRenderProvider = Provider<VisualRenderProvider>((ref) {
  return AlibabaCloudVisualRenderProvider(
    client: ref.watch(httpClientProvider),
    configResolver: ref.watch(alibabaCloudVisualConfigResolverProvider),
    secretProvider: ref.watch(alibabaCloudSecretProviderProvider),
  );
});

/// Proveedor da interface de renderização visual.
///
/// Seleciona o adapter Alibaba Cloud quando workspace **e** API key estão
/// configurados no build; caso contrário mantém o [MockVisualRenderProvider]
/// para que a experiência continue funcional sem credenciais reais.
final visualRenderProvider = Provider<VisualRenderProvider>((ref) {
  final config = ref.watch(alibabaCloudVisualConfigResolverProvider).resolve();
  final credential = ref.watch(alibabaCloudSecretProviderProvider).resolve();
  // Diagnóstico temporário (FASE 2) — nunca imprime a chave, apenas presença.
  final keyConfigured = credential != null && credential.isUsable;
  debugPrint(
    '[Alibaba render] api_key=${keyConfigured ? "SIM" : "NAO"} '
    'workspace=${config?.workspaceId ?? "VAZIO"} '
    'regiao=${config?.region ?? "N/A"} '
    'modelo=${config?.modelId ?? "N/A"} '
    'provider=${keyConfigured && config != null ? "ALIBABA_REAL" : "MOCK"}',
  );
  if (config != null && credential != null && credential.isUsable) {
    return ref.watch(alibabaCloudVisualRenderProvider);
  }
  return const MockVisualRenderProvider();
});

/// Exportação da imagem premium gerada (diálogo de destino + gravação em disco).
final visualPreviewImageExporterProvider = Provider<VisualPreviewImageExporter>(
  (ref) {
    return const PlatformVisualPreviewImageExporter();
  },
);

final visualSceneBuilderProvider = Provider<VisualSceneBuilder>((ref) {
  return const VisualSceneBuilder();
});

final visualBriefBuilderProvider = Provider<VisualBriefBuilder>((ref) {
  return const VisualBriefBuilder();
});

/// Direção artística selecionada na UI (estilo, ambiente, período, atmosfera).
class VisualDirectionNotifier extends Notifier<VisualDirection> {
  @override
  VisualDirection build() => VisualDirection.defaults;

  void update(VisualDirection direction) {
    state = direction;
  }
}

final visualDirectionProvider =
    NotifierProvider<VisualDirectionNotifier, VisualDirection>(
      VisualDirectionNotifier.new,
    );

/// Cena do evento montada a partir dos dados reais do orçamento e dos
/// equipamentos planejados.
final visualSceneProvider = FutureProvider.family<VisualScene, String>((
  ref,
  quoteId,
) async {
  final quote = ref.read(quotesProvider.notifier).findById(quoteId);
  if (quote == null) {
    throw StateError('quote_not_found');
  }

  final direction = ref.watch(visualDirectionProvider);
  final equipmentAsync = ref.watch(quoteEquipmentProvider(quoteId));
  final equipment = equipmentAsync.value ?? const [];

  final equipmentByIdAsync = ref.watch(equipmentProvider);
  final equipmentById = <String, Equipment>{};
  for (final item in equipmentByIdAsync.value ?? const <Equipment>[]) {
    equipmentById[item.id] = item;
  }

  final categoriesAsync = ref.watch(equipmentCategoryProvider);
  final categoriesById = <String, EquipmentCategory>{};
  for (final category in categoriesAsync.value ?? const <EquipmentCategory>[]) {
    categoriesById[category.id] = category;
  }

  return ref
      .read(visualSceneBuilderProvider)
      .build(
        quote: quote,
        direction: direction,
        equipment: equipment,
        equipmentById: equipmentById,
        categoriesById: categoriesById,
      );
});

/// Brief visual estruturado a partir da cena (factual + elementos + direção +
/// prompt final).
final visualBriefProvider = FutureProvider.family<VisualBrief, String>((
  ref,
  quoteId,
) async {
  final scene = await ref.watch(visualSceneProvider(quoteId).future);
  return ref.read(visualBriefBuilderProvider).build(scene);
});

/// Estados da experiência de geração visual.
sealed class VisualRenderUiState {
  const VisualRenderUiState();
}

class VisualRenderIdle extends VisualRenderUiState {
  const VisualRenderIdle();
}

class VisualRenderPreparing extends VisualRenderUiState {
  const VisualRenderPreparing();
}

class VisualRenderGenerating extends VisualRenderUiState {
  const VisualRenderGenerating();
}

class VisualRenderReady extends VisualRenderUiState {
  const VisualRenderReady(this.result);

  final VisualRenderResult result;
}

class VisualRenderFailed extends VisualRenderUiState {
  const VisualRenderFailed({this.retryable = true});

  final bool retryable;
}

/// Controla a geração visual de uma quote (estado máquina: idle → preparing →
/// generating → ready/failed).
class VisualRenderController extends Notifier<VisualRenderUiState> {
  VisualRenderController(this._quoteId);

  final String _quoteId;
  var _running = false;

  @override
  VisualRenderUiState build() => const VisualRenderIdle();

  Future<void> generate({String? prompt}) async {
    if (_running) {
      return;
    }
    _running = true;
    state = const VisualRenderPreparing();

    try {
      final VisualBrief brief;
      try {
        brief = await ref.read(visualBriefProvider(_quoteId).future);
      } catch (_) {
        if (!ref.mounted) {
          return;
        }
        state = const VisualRenderFailed(retryable: false);
        return;
      }
      if (!ref.mounted) {
        return;
      }

      state = const VisualRenderGenerating();
      final provider = ref.read(visualRenderProvider);
      final response = await provider.render(
        VisualRenderRequest(brief: brief, promptOverride: prompt),
      );
      if (!ref.mounted) {
        return;
      }

      if (response.isSuccess && response.result != null) {
        state = VisualRenderReady(response.result!);
      } else {
        state = VisualRenderFailed(
          retryable: response.error?.retryable ?? true,
        );
      }
    } finally {
      // Libera a trava para que "Tentar novamente" (retry) possa executar.
      _running = false;
    }
  }

  void reset() {
    state = const VisualRenderIdle();
  }
}

final visualRenderControllerProvider = NotifierProvider.autoDispose
    .family<VisualRenderController, VisualRenderUiState, String>(
      VisualRenderController.new,
    );

/// Estado da Etapa 1 — PROMPT ATUAL da visualização.
///
/// É a fonte de verdade do prompt usado pelo botão "✨ Gerar Imagem Premium".
/// Inicialmente alimentado pelo prompt gerado pela fundação ([visualBriefProvider]);
/// se o usuário editar na Etapa 1, [currentPrompt] reflete a edição (não mais
/// apenas `brief.prompt`). A UI da Etapa 1 continua renderizando com seu estado
/// local; este provider apenas expõe o prompt efetivo para a geração, sem
/// alterar o layout.
class VisualConceptPromptState {
  const VisualConceptPromptState({
    this.generatedPrompt = '',
    this.currentPrompt = '',
  });

  /// Prompt originalmente gerado pela `VisualBriefBuilder`.
  final String generatedPrompt;

  /// Prompt efetivo exibido na Etapa 1 (gerado ou editado pelo usuário).
  final String currentPrompt;

  bool get hasPrompt => currentPrompt.trim().isNotEmpty;

  VisualConceptPromptState copyWith({
    String? generatedPrompt,
    String? currentPrompt,
  }) {
    return VisualConceptPromptState(
      generatedPrompt: generatedPrompt ?? this.generatedPrompt,
      currentPrompt: currentPrompt ?? this.currentPrompt,
    );
  }
}

/// Controller da Etapa 1 para a fonte do prompt de geração.
class VisualConceptPromptController extends Notifier<VisualConceptPromptState> {
  VisualConceptPromptController(this._quoteId);

  final String _quoteId;

  @override
  VisualConceptPromptState build() {
    // Cobre mudanças futuras do prompt gerado (ex.: mudança de direção).
    ref.listen(visualBriefProvider(_quoteId), (previous, next) {
      final prompt = next.value?.prompt;
      if (prompt != null && prompt.trim().isNotEmpty) {
        ingest(prompt: prompt);
      }
    });

    // Inicializa com o prompt já resolvido (caso o brief tenha carregado antes
    // deste provider ser construído), mantendo a Etapa 1 como fonte do prompt.
    final resolved = ref.read(visualBriefProvider(_quoteId)).value?.prompt;
    final initial = resolved?.trim() ?? '';
    return VisualConceptPromptState(
      generatedPrompt: initial,
      currentPrompt: initial,
    );
  }

  /// Sincroniza com o prompt gerado pela fundação. Só atualiza [generatedPrompt];
  /// não sobrescreve uma edição do usuário em [currentPrompt].
  void ingest({required String prompt}) {
    final trimmed = prompt.trim();
    if (state.generatedPrompt == trimmed) {
      return;
    }
    final current = state.currentPrompt;
    state = state.copyWith(
      generatedPrompt: trimmed,
      currentPrompt: current.isEmpty ? trimmed : current,
    );
  }

  /// Atualiza o prompt conforme o usuário digita na Etapa 1.
  void setCurrentPrompt(String text) {
    final next = text.trim();
    if (next == state.currentPrompt) {
      return;
    }
    state = state.copyWith(currentPrompt: next);
  }

  /// Restaura o prompt para o gerado automaticamente ("Regenerar" / "Cancelar").
  void resetToGenerated() {
    state = state.copyWith(currentPrompt: state.generatedPrompt);
  }
}

final visualConceptPromptProvider = NotifierProvider.autoDispose
    .family<VisualConceptPromptController, VisualConceptPromptState, String>(
      VisualConceptPromptController.new,
    );
