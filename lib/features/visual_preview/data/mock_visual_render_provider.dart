import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:eventpro/features/visual_preview/domain/visual_render_error.dart';
import 'package:eventpro/features/visual_preview/domain/visual_render_provider.dart';
import 'package:eventpro/features/visual_preview/models/visual_render_request.dart';
import 'package:eventpro/features/visual_preview/models/visual_render_result.dart';

/// Implementação local/demonstrativa de [VisualRenderProvider].
///
/// Não faz chamadas externas: gera uma imagem PNG determinística (gradiente
/// baseado na direção artística do brief) para validar o fluxo completo —
/// brief → request → provider → resultado — sem depender de provedor real.
/// Fica isolada atrás da interface: nenhuma outra camada conhece esta classe.
class MockVisualRenderProvider implements VisualRenderProvider {
  const MockVisualRenderProvider({
    this.delay = const Duration(milliseconds: 900),
  });

  static const String mockProviderId = 'local.mock';
  static const String mockDisplayName = 'Preview local';

  /// Pequeno atraso simulado para a UI exibir o estado "gerando" de verdade.
  final Duration delay;

  @override
  String get id => mockProviderId;

  @override
  String get displayName => mockDisplayName;

  @override
  Future<VisualRenderResponse> render(VisualRenderRequest request) async {
    await Future<void>.delayed(delay);
    try {
      final imageBytes = _generatePreview(request);
      return VisualRenderResponse(
        result: VisualRenderResult(
          imageBytes: imageBytes,
          mimeType: 'image/png',
          isMock: true,
          durationMs: delay.inMilliseconds,
        ),
      );
    } on Object catch (_) {
      return const VisualRenderResponse(
        error: VisualRenderError(
          code: 'render_failed',
          message:
              'Não foi possível preparar sua visualização agora. Tente novamente.',
          retryable: true,
        ),
      );
    }
  }

  Uint8List _generatePreview(VisualRenderRequest request) {
    final width = request.width;
    final height = request.height;
    final palette = _paletteFor(request);
    final pixels = Int32List(width * height);

    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        final t = (x + y) / (width + height);
        pixels[y * width + x] = _lerpColor(palette.top, palette.bottom, t);
      }
    }
    return _encodePng(width, height, pixels);
  }

  ({int top, int bottom}) _paletteFor(VisualRenderRequest request) {
    // Base: direção artística (mantém o comportamento já testado).
    final hue = request.brief.direction.style.index * 37 % 360;
    // Mistura o "prompt efetivo" para provar que o prompt transita o fluxo:
    // prompts diferentes (ex.: editado na Etapa 1) produzem paletas distintas,
    // de forma determinística.
    final promptShift = _promptHash(request.effectivePrompt) % 360;
    final finalHue = (hue + promptShift) % 360;
    final top = _hsvToRgb(finalHue, 0.45, 0.95);
    final bottom = _hsvToRgb((finalHue + 32) % 360, 0.6, 0.55);
    return (top: top, bottom: bottom);
  }

  /// Hash determinístico e posicional do prompt (FNV-1a 32-bit).
  static int _promptHash(String text) {
    var hash = 0x811c9dc5;
    for (final codeUnit in text.codeUnits) {
      hash ^= codeUnit;
      hash = (hash * 0x01000193) & 0xffffffff;
    }
    return hash;
  }

  int _lerpColor(int a, int b, double t) {
    final ar = (a >> 16) & 0xff, ag = (a >> 8) & 0xff, ab = a & 0xff;
    final br = (b >> 16) & 0xff, bg = (b >> 8) & 0xff, bb = b & 0xff;
    final r = (ar + (br - ar) * t).round();
    final g = (ag + (bg - ag) * t).round();
    final bl = (ab + (bb - ab) * t).round();
    return 0xff000000 | (r << 16) | (g << 8) | bl;
  }

  /// Converte HSV (hue em graus 0-360) em ARGB int.
  int _hsvToRgb(int h, double s, double v) {
    final c = v * s;
    final hp = h / 60.0;
    final x = c * (1 - (hp % 2 - 1).abs());
    double r, g, b;
    if (hp < 1) {
      r = c;
      g = x;
      b = 0;
    } else if (hp < 2) {
      r = x;
      g = c;
      b = 0;
    } else if (hp < 3) {
      r = 0;
      g = c;
      b = x;
    } else if (hp < 4) {
      r = 0;
      g = x;
      b = c;
    } else if (hp < 5) {
      r = x;
      g = 0;
      b = c;
    } else {
      r = c;
      g = 0;
      b = x;
    }
    final m = v - c;
    final rr = ((r + m) * 255).round();
    final gg = ((g + m) * 255).round();
    final bb = ((b + m) * 255).round();
    return 0xff000000 | (rr << 16) | (gg << 8) | bb;
  }

  /// Codifica um PNG 8-bit RGB simples (sem bibliotecas externas).
  Uint8List _encodePng(int width, int height, Int32List pixels) {
    final raw = BytesBuilder();
    for (var y = 0; y < height; y++) {
      raw.addByte(0); // filter: none
      for (var x = 0; x < width; x++) {
        final p = pixels[y * width + x];
        raw.addByte((p >> 16) & 0xff);
        raw.addByte((p >> 8) & 0xff);
        raw.addByte(p & 0xff);
      }
    }
    final rawBytes = raw.toBytes();
    final compressed = zlib.encode(rawBytes);

    final out = BytesBuilder();
    out.add(const [0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]);

    void chunk(String type, List<int> data) {
      final typeBytes = utf8.encode(type);
      final len = ByteData(4)..setUint32(0, data.length, Endian.big);
      out.add(len.buffer.asUint8List());
      out.add(typeBytes);
      out.add(data);
      final crcInput = <int>[...typeBytes, ...data];
      out.add(_crc32(crcInput));
    }

    final ihdr = ByteData(13)
      ..setUint32(0, width, Endian.big)
      ..setUint32(4, height, Endian.big)
      ..setUint8(8, 8) // bit depth
      ..setUint8(9, 2) // color type: truecolor RGB
      ..setUint8(10, 0)
      ..setUint8(11, 0)
      ..setUint8(12, 0);
    chunk('IHDR', ihdr.buffer.asUint8List());
    chunk('IDAT', compressed);
    chunk('IEND', const []);
    return out.toBytes();
  }

  List<int> _crc32(List<int> data) {
    const table = _crcTable;
    var crc = 0xffffffff;
    for (final byte in data) {
      crc = table[(crc ^ byte) & 0xff] ^ (crc >> 8);
    }
    crc ^= 0xffffffff;
    final bytes = ByteData(4)..setUint32(0, crc & 0xffffffff, Endian.big);
    return bytes.buffer.asUint8List();
  }

  static const List<int> _crcTable = [
    0x00000000,
    0x77073096,
    0xee0e612c,
    0x990951ba,
    0x076dc419,
    0x706af48f,
    0xe963a535,
    0x9e6495a3,
    0x0edb8832,
    0x79dcb8a4,
    0xe0d5e91e,
    0x97d2d988,
    0x09b64c2b,
    0x7eb17cbd,
    0xe7b82d07,
    0x90bf1d91,
    0x1db71064,
    0x6ab020f2,
    0xf3b97148,
    0x84be41de,
    0x1adad47d,
    0x6ddde4eb,
    0xf4d4b551,
    0x83d385c7,
    0x136c9856,
    0x646ba8c0,
    0xfd62f97a,
    0x8a65c9ec,
    0x14015c4f,
    0x63066cd9,
    0xfa0f3d63,
    0x8d080df5,
    0x3b6e20c8,
    0x4c69105e,
    0xd56041e4,
    0xa2677172,
    0x3c03e4d1,
    0x4b04d447,
    0xd20d85fd,
    0xa50ab56b,
    0x35b5a8fa,
    0x42b2986c,
    0xdbbbc9d6,
    0xacbcf940,
    0x32d86ce3,
    0x45df5c75,
    0xdcd60dcf,
    0xabd13d59,
    0x26d930ac,
    0x51de003a,
    0xc8d75180,
    0xbfd06116,
    0x21b4f4b5,
    0x56b3c423,
    0xcfba9599,
    0xb8bda50f,
    0x2802b89e,
    0x5f058808,
    0xc60cd9b2,
    0xb10be924,
    0x2f6f7c87,
    0x58684c11,
    0xc1611dab,
    0xb6662d3d,
    0x76dc4190,
    0x01db7106,
    0x98d220bc,
    0xefd5102a,
    0x71b18589,
    0x06b6b51f,
    0x9fbfe4a5,
    0xe8b8d433,
    0x7807c9a2,
    0x0f00f934,
    0x9609a88e,
    0xe10e9818,
    0x7f6a0dbb,
    0x086d3d2d,
    0x91646c97,
    0xe6635c01,
    0x6b6b51f4,
    0x1c6c6162,
    0x856530d8,
    0xf262004e,
    0x6c0695ed,
    0x1b01a57b,
    0x8208f4c1,
    0xf50fc457,
    0x65b0d9c6,
    0x12b7e950,
    0x8bbeb8ea,
    0xfcb9887c,
    0x62dd1ddf,
    0x15da2d49,
    0x8cd37cf3,
    0xfbd44c65,
    0x4db26158,
    0x3ab551ce,
    0xa3bc0074,
    0xd4bb30e2,
    0x4adfa541,
    0x3dd895d7,
    0xa4d1c46d,
    0xd3d6f4fb,
    0x4369e96a,
    0x346ed9fc,
    0xad678846,
    0xda60b8d0,
    0x44042d73,
    0x33031de5,
    0xaa0a4c5f,
    0xdd0d7cc9,
    0x5005713c,
    0x270241aa,
    0xbe0b1010,
    0xc90c2086,
    0x5768b525,
    0x206f85b3,
    0xb966d409,
    0xce61e49f,
    0x5edef90e,
    0x29d9c998,
    0xb0d09822,
    0xc7d7a8b4,
    0x59b33d17,
    0x2eb40d81,
    0xb7bd5c3b,
    0xc0ba6cad,
    0xedb88320,
    0x9abfb3b6,
    0x03b6e20c,
    0x74b1d29a,
    0xead54739,
    0x9dd277af,
    0x04db2615,
    0x73dc1683,
    0xe3630b12,
    0x94643b84,
    0x0d6d6a3e,
    0x7a6a5aa8,
    0xe40ecf0b,
    0x9309ff9d,
    0x0a00ae27,
    0x7d079eb1,
    0xf00f9344,
    0x8708a3d2,
    0x1e01f268,
    0x6906c2fe,
    0xf762575d,
    0x806567cb,
    0x196c3671,
    0x6e6b06e7,
    0xfed41b76,
    0x89d32be0,
    0x10da7a5a,
    0x67dd4acc,
    0xf9b9df6f,
    0x8ebeeff9,
    0x17b7be43,
    0x60b08ed5,
    0xd6d6a3e8,
    0xa1d1937e,
    0x38d8c2c4,
    0x4fdff252,
    0xd1bb67f1,
    0xa6bc5767,
    0x3fb506dd,
    0x48b2364b,
    0xd80d2bda,
    0xaf0a1b4c,
    0x36034af6,
    0x41047a60,
    0xdf60efc3,
    0xa867df55,
    0x316e8eef,
    0x4669be79,
    0xcb61b38c,
    0xbc66831a,
    0x256fd2a0,
    0x5268e236,
    0xcc0c7795,
    0xbb0b4703,
    0x220216b9,
    0x5505262f,
    0xc5ba3bbe,
    0xb2bd0b28,
    0x2bb45a92,
    0x5cb36a04,
    0xc2d7ffa7,
    0xb5d0cf31,
    0x2cd99e8b,
    0x5bdeae1d,
    0x9b64c2b0,
    0xec63f226,
    0x756aa39c,
    0x026d930a,
    0x9c0906a9,
    0xeb0e363f,
    0x72076785,
    0x05005713,
    0x95bf4a82,
    0xe2b87a14,
    0x7bb12bae,
    0x0cb61b38,
    0x92d28e9b,
    0xe5d5be0d,
    0x7cdcefb7,
    0x0bdbdf21,
    0x86d3d2d4,
    0xf1d4e242,
    0x68ddb3f8,
    0x1fda836e,
    0x81be16cd,
    0xf6b9265b,
    0x6fb077e1,
    0x18b74777,
    0x88085ae6,
    0xff0f6a70,
    0x66063bca,
    0x11010b5c,
    0x8f659eff,
    0xf862ae69,
    0x616bffd3,
    0x166ccf45,
    0xa00ae278,
    0xd70dd2ee,
    0x4e048354,
    0x3903b3c2,
    0xa7672661,
    0xd06016f7,
    0x4969474d,
    0x3e6e77db,
    0xaed16a4a,
    0xd9d65adc,
    0x40df0b66,
    0x37d83bf0,
    0xa9bcae53,
    0xdebb9ec5,
    0x47b2cf7f,
    0x30b5ffe9,
    0xbdbdf21c,
    0xcabac28a,
    0x53b39330,
    0x24b4a3a6,
    0xbad03605,
    0xcdd70693,
    0x54de5729,
    0x23d967bf,
    0xb3667a2e,
    0xc4614ab8,
    0x5d681b02,
    0x2a6f2b94,
    0xb40bbe37,
    0xc30c8ea1,
    0x5a05df1b,
    0x2d02ef8d,
  ];
}
