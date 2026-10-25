import 'dart:typed_data';

import 'package:eventpro/features/assistant/domain/play_generated_image/play_generated_image.dart';
import 'package:eventpro/features/assistant/domain/play_generated_image/play_generated_image_inbox.dart';
import 'package:flutter_test/flutter_test.dart';

/// A caixa de entrada de turno é o que faz a imagem gerada **dentro** do Agent
/// Core aparecer na mensagem certa do chat.
///
/// Ela existe porque o resultado do tool é serializado como evidência do
/// reasoner: passar megabytes de base64 por ali encareceria e degradaria todo
/// turno. O canal é lateral e de escopo de turno — uma imagem nunca é anexada a
/// duas mensagens.
void main() {
  PlayGeneratedImage image(String id) {
    return PlayGeneratedImage(
      id: id,
      bytes: Uint8List.fromList(const [0x89, 0x50, 0x4E, 0x47]),
      mimeType: 'image/png',
      prompt: 'Palco premium',
      providerId: 'openai.gpt-image',
      createdAt: DateTime.utc(2026, 10, 14),
    );
  }

  test('começa vazia', () {
    final inbox = PlayGeneratedImageInbox();

    expect(inbox.pendingCount, 0);
    expect(inbox.take(), isEmpty);
  });

  test('deposita e retira na ordem de chegada', () {
    final inbox = PlayGeneratedImageInbox();

    inbox.add(image('a'));
    inbox.add(image('b'));

    expect(inbox.pendingCount, 2);

    final taken = inbox.take();

    expect(taken.map((i) => i.id), ['a', 'b']);
    expect(inbox.pendingCount, 0);
  });

  test('retirar duas vezes não entrega a mesma imagem de novo', () {
    final inbox = PlayGeneratedImageInbox();
    inbox.add(image('a'));

    expect(inbox.take(), hasLength(1));
    expect(inbox.take(), isEmpty);
    expect(inbox.pendingCount, 0);
  });

  test('descarta o que estiver pendente sem entregar', () {
    final inbox = PlayGeneratedImageInbox();
    inbox.add(image('a'));

    inbox.discard();

    expect(inbox.pendingCount, 0);
    expect(inbox.take(), isEmpty);
  });

  test('o que foi retirado não é mutável por quem recebeu', () {
    final inbox = PlayGeneratedImageInbox();
    inbox.add(image('a'));

    final taken = inbox.take();

    expect(() => taken.add(image('b')), throwsUnsupportedError);
  });
}
