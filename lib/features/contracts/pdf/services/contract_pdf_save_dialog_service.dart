import 'package:file_picker/file_picker.dart';

/// Diálogo de salvar arquivo para o PDF do contrato.
abstract class ContractPdfSaveDialogService {
  Future<String?> pickSavePath({required String filename});
}

class FilePickerContractPdfSaveDialogService
    implements ContractPdfSaveDialogService {
  const FilePickerContractPdfSaveDialogService();

  @override
  Future<String?> pickSavePath({required String filename}) {
    return FilePicker.platform.saveFile(
      dialogTitle: 'Salvar PDF do contrato',
      fileName: filename,
      type: FileType.custom,
      allowedExtensions: const ['pdf'],
    );
  }
}
