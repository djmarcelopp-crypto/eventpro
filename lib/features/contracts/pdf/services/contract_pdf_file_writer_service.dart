import 'dart:io';
import 'dart:typed_data';

/// Grava os bytes do PDF em disco.
abstract class ContractPdfFileWriterService {
  Future<bool> writeBytes({
    required String path,
    required Uint8List bytes,
  });
}

class LocalContractPdfFileWriterService implements ContractPdfFileWriterService {
  const LocalContractPdfFileWriterService();

  @override
  Future<bool> writeBytes({
    required String path,
    required Uint8List bytes,
  }) async {
    final file = File(path);
    await file.writeAsBytes(bytes, flush: true);

    if (!await file.exists()) {
      return false;
    }

    final writtenLength = await file.length();
    return writtenLength == bytes.length;
  }
}
