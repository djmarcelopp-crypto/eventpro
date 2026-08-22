import 'dart:io';

/// Abre um arquivo PDF local no visualizador padrão do sistema operacional.
abstract class ContractPdfOpenerService {
  Future<bool> open(String filePath);
}

class PlatformContractPdfOpenerService implements ContractPdfOpenerService {
  const PlatformContractPdfOpenerService();

  @override
  Future<bool> open(String filePath) async {
    if (!File(filePath).existsSync()) return false;
    try {
      if (Platform.isWindows) {
        await Process.start('cmd', ['/c', 'start', '', filePath]);
        return true;
      }
      if (Platform.isLinux) {
        final result = await Process.start('xdg-open', [filePath]);
        await result.exitCode;
        return true;
      }
      // macOS.
      final result = await Process.start('open', [filePath]);
      await result.exitCode;
      return true;
    } catch (_) {
      return false;
    }
  }
}
