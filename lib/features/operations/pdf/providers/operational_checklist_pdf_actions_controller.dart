import 'package:eventpro/features/contracts/pdf/models/contract_pdf_export_result.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'operational_checklist_pdf_providers.dart';

/// Estado de geração/exportação do PDF operacional do checklist.
class OperationalChecklistPdfActionsState {
  const OperationalChecklistPdfActionsState({this.busy = false});

  final bool busy;
}

/// Dispara a geração do PDF a partir dos dados reais do lote e a exportação
/// (salvar em desktop / compartilhar em mobile) pela infraestrutura existente.
class OperationalChecklistPdfActionsController
    extends Notifier<OperationalChecklistPdfActionsState> {
  OperationalChecklistPdfActionsController(this.lotId);

  final String lotId;
  var _operationInFlight = false;

  @override
  OperationalChecklistPdfActionsState build() {
    return const OperationalChecklistPdfActionsState();
  }

  Future<ContractPdfExportResult> generateAndExport() async {
    if (_operationInFlight) {
      return ContractPdfExportResult.cancelled();
    }

    _operationInFlight = true;
    state = const OperationalChecklistPdfActionsState(busy: true);

    try {
      final generation = await ref
          .read(operationalChecklistPdfGeneratorServiceProvider)
          .generate(lotId);

      if (!ref.mounted) {
        return ContractPdfExportResult.cancelled();
      }

      if (!generation.isSuccess || generation.bytes == null) {
        return ContractPdfExportResult.failed();
      }

      return await ref.read(operationalChecklistPdfExportServiceProvider).export(
            bytes: generation.bytes!,
            filename: generation.filename!,
          );
    } finally {
      _operationInFlight = false;
      if (ref.mounted) {
        state = const OperationalChecklistPdfActionsState(busy: false);
      }
    }
  }
}

final operationalChecklistPdfActionsControllerProvider =
    NotifierProvider.autoDispose.family<
        OperationalChecklistPdfActionsController,
        OperationalChecklistPdfActionsState,
        String>(
  OperationalChecklistPdfActionsController.new,
);
