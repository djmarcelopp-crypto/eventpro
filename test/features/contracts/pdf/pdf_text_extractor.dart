import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

/// Extrator de texto de PDF para testes.
///
/// O gerador usa fontes embarcadas (Playfair/Inter) com codificação por
/// glifos: o texto nos streams de conteúdo aparece como códigos hex
/// (`[<0001...>]TJ`) mapeados por tabelas ToUnicode (CMap) por fonte. Este
/// extrator:
///  1. localiza os objetos do PDF;
///  2. associa cada fonte (`/F5`, `/F6`, …) ao seu CMap ToUnicode;
///  3. descomprime os streams de conteúdo e decodifica os glifos.
///
/// Uso exclusivo em testes de integração do PDF do contrato.
String extractPdfText(Uint8List bytes) => extractPdfPagesText(bytes).join('\n');

/// Igual a [extractPdfText], mas devolve o texto de CADA página separadamente,
/// na ordem dos objetos de página do arquivo.
///
/// Existe para provar invariantes de paginação: uma seção cujo título está numa
/// página e cujos cards estão na seguinte aparece partida aqui, enquanto
/// [extractPdfText] (que concatena tudo) não distinguiria os dois casos.
List<String> extractPdfPagesText(Uint8List bytes) {
  // latin1.decode preserva 1 caractere por byte, então os índices de string
  // correspondem aos índices de bytes.
  final s = latin1.decode(bytes, allowInvalid: true);

  final objects = <int, _Range>{};
  for (final m in RegExp(r'(\d+)\s+0\s+obj', multiLine: true).allMatches(s)) {
    final number = int.parse(m.group(1)!);
    final bodyStart = m.end;
    final bodyEnd = s.indexOf('endobj', bodyStart);
    if (bodyEnd < 0) continue;
    objects[number] = _Range(bodyStart, bodyEnd);
  }

  // Objeto de fonte → objeto ToUnicode (CMap).
  final fontToUnicode = <int, int>{};
  for (final entry in objects.entries) {
    final body = s.substring(entry.value.start, entry.value.end);
    if (!body.contains('/ToUnicode')) {
      continue;
    }
    final ref = RegExp(r'/ToUnicode\s*(\d+)\s+0\s+R').firstMatch(body);
    if (ref != null) fontToUnicode[entry.key] = int.parse(ref.group(1)!);
  }

  // Objeto ToUnicode → mapa glifo (código → caractere).
  final toUnicodeMap = <int, Map<int, String>>{};
  for (final entry in fontToUnicode.entries) {
    final range = objects[entry.value];
    if (range == null) continue;
    final body = s.substring(range.start, range.end);
    toUnicodeMap[entry.value] = _parseCmap(body);
  }

  final pages = <String>[];
  for (final entry in objects.entries) {
    final body = s.substring(entry.value.start, entry.value.end);
    if (!RegExp(r'/Type\s*/Page(?!s)').hasMatch(body)) continue;

    // Recursos de fonte da página: /F5 <obj> 0 R.
    final pageFonts = <int, int>{};
    for (final r in RegExp(r'/F(\d+)\s+(\d+)\s+0\s+R').allMatches(body)) {
      pageFonts[int.parse(r.group(1)!)] = int.parse(r.group(2)!);
    }

    // Streams de conteúdo da página: /Contents n 0 R ou [n 0 R m 0 R].
    final contentsMatch = RegExp(
      r'/Contents\s*(\[.*?\]|\d+\s+0\s+R)',
    ).firstMatch(body);
    if (contentsMatch == null) continue;
    final contentObjects = <int>[];
    for (final r in RegExp(
      r'(\d+)\s+0\s+R',
    ).allMatches(contentsMatch.group(1)!)) {
      contentObjects.add(int.parse(r.group(1)!));
    }

    final pageOutput = StringBuffer();
    for (final contentObject in contentObjects) {
      final range = objects[contentObject];
      if (range == null) continue;
      final decoded = _decompressStream(s.substring(range.start, range.end));
      if (decoded == null) continue;
      pageOutput.write(
        _decodeContent(decoded, pageFonts, fontToUnicode, toUnicodeMap),
      );
      pageOutput.write('\n');
    }
    pages.add(pageOutput.toString());
  }
  return pages;
}

class _Range {
  const _Range(this.start, this.end);
  final int start;
  final int end;
}

/// Descomprime o stream de um objeto (`stream ... endstream`).
String? _decompressStream(String body) {
  final streamStart = body.indexOf('stream');
  if (streamStart < 0) return null;
  final streamEnd = body.indexOf('endstream', streamStart);
  if (streamEnd < 0) return null;
  var raw = body.substring(streamStart + 'stream'.length, streamEnd);
  // Remove quebras de linha que delimitam o stream.
  if (raw.startsWith('\r\n')) raw = raw.substring(2);
  if (raw.startsWith('\n')) raw = raw.substring(1);
  if (raw.endsWith('\r\n')) raw = raw.substring(0, raw.length - 2);
  if (raw.endsWith('\n')) raw = raw.substring(0, raw.length - 1);
  if (!RegExp(r'/Filter\s*/FlateDecode').hasMatch(body)) return null;
  try {
    final decoded = ZLibDecoder().convert(latin1.encode(raw));
    return String.fromCharCodes(decoded);
  } catch (_) {
    return null;
  }
}

/// Lê as tabelas `beginbfchar`/`beginbfrange` de um CMap ToUnicode.
Map<int, String> _parseCmap(String body) {
  final map = <int, String>{};
  final text = _decompressStream(body);
  if (text == null) return map;

  for (final m in RegExp(
    r'beginbfchar(.*?)endbfchar',
    dotAll: true,
  ).allMatches(text)) {
    for (final e in RegExp(
      r'<([0-9A-Fa-f]+)>\s*<([0-9A-Fa-f]+)>',
    ).allMatches(m.group(1)!)) {
      map[int.parse(e.group(1)!, radix: 16)] = _hexToUnicode(e.group(2)!);
    }
  }
  for (final m in RegExp(
    r'beginbfrange(.*?)endbfrange',
    dotAll: true,
  ).allMatches(text)) {
    for (final line in m.group(1)!.split('\n')) {
      final multi = RegExp(
        r'<([0-9A-Fa-f]+)>\s+<([0-9A-Fa-f]+)>\s+\[(.*?)\]',
      ).firstMatch(line);
      if (multi != null) {
        final lo = int.parse(multi.group(1)!, radix: 16);
        final hi = int.parse(multi.group(2)!, radix: 16);
        final dsts = RegExp(r'<([0-9A-Fa-f]+)>')
            .allMatches(multi.group(3)!)
            .map((e) => _hexToUnicode(e.group(1)!))
            .toList();
        for (var c = lo, i = 0; c <= hi && i < dsts.length; c++, i++) {
          map[c] = dsts[i];
        }
      } else {
        final single = RegExp(
          r'<([0-9A-Fa-f]+)>\s+<([0-9A-Fa-f]+)>\s+<([0-9A-Fa-f]+)>',
        ).firstMatch(line);
        if (single != null) {
          final lo = int.parse(single.group(1)!, radix: 16);
          final hi = int.parse(single.group(2)!, radix: 16);
          var dst = int.parse(single.group(3)!, radix: 16);
          for (var c = lo; c <= hi; c++, dst++) {
            map[c] = String.fromCharCode(dst);
          }
        }
      }
    }
  }
  return map;
}

String _hexToUnicode(String hex) {
  final buffer = StringBuffer();
  for (var i = 0; i + 4 <= hex.length; i += 4) {
    buffer.writeCharCode(int.parse(hex.substring(i, i + 4), radix: 16));
  }
  return buffer.toString();
}

/// Decodifica o texto de um stream de conteúdo respeitando a fonte ativa.
String _decodeContent(
  String text,
  Map<int, int> pageFonts,
  Map<int, int> fontToUnicode,
  Map<int, Map<int, String>> toUnicodeMap,
) {
  final output = StringBuffer();
  var currentFontResource = -1;
  var i = 0;
  while (i < text.length) {
    final ch = text[i];
    if (ch == '/') {
      final m = RegExp(r'/F(\d+)').firstMatch(text.substring(i));
      if (m != null) {
        currentFontResource = int.parse(m.group(1)!);
        i += m.end;
        continue;
      }
      i++;
      continue;
    }
    if (ch == '[') {
      final end = text.indexOf(']', i);
      if (end < 0) break;
      final inner = text.substring(i + 1, end);
      final glyphMap = _glyphMapFor(
        currentFontResource,
        pageFonts,
        fontToUnicode,
        toUnicodeMap,
      );
      for (final hex in RegExp(r'<([0-9A-Fa-f]+)>').allMatches(inner)) {
        final code = hex.group(1)!;
        for (var j = 0; j + 4 <= code.length; j += 4) {
          final value = int.parse(code.substring(j, j + 4), radix: 16);
          output.write(glyphMap[value] ?? '');
        }
      }
      for (final lit in RegExp(
        r'\(([^()\\]*(?:\\.[^()\\]*)*)\)',
      ).allMatches(inner)) {
        output.write(_unescape(lit.group(1)!));
      }
      i = end + 1;
      continue;
    }
    if (ch == '(') {
      final end = _literalEnd(text, i);
      if (end < 0) break;
      output.write(_unescape(text.substring(i + 1, end)));
      i = end + 1;
      continue;
    }
    i++;
  }
  return output.toString();
}

Map<int, String> _glyphMapFor(
  int fontResource,
  Map<int, int> pageFonts,
  Map<int, int> fontToUnicode,
  Map<int, Map<int, String>> toUnicodeMap,
) {
  final fontObject = pageFonts[fontResource];
  if (fontObject == null) return const {};
  final toUnicodeObject = fontToUnicode[fontObject];
  if (toUnicodeObject == null) return const {};
  return toUnicodeMap[toUnicodeObject] ?? const {};
}

int _literalEnd(String text, int start) {
  var depth = 1;
  for (var i = start + 1; i < text.length; i++) {
    final ch = text[i];
    if (ch == '\\') {
      i++;
      continue;
    }
    if (ch == '(') depth++;
    if (ch == ')') {
      depth--;
      if (depth == 0) return i;
    }
  }
  return -1;
}

String _unescape(String value) {
  return value
      .replaceAll(r'\(', '(')
      .replaceAll(r'\)', ')')
      .replaceAll(r'\\', r'\');
}
