import 'dart:async';

import 'package:eventpro/features/assistant/domain/play_local_speech/play_local_speech.dart';
import 'package:eventpro/features/assistant/services/macos_on_device_speech_adapter.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> _emitNativeEvent({
  required String sessionId,
  required String type,
  String? text,
  String? code,
}) async {
  const codec = StandardMethodCodec();
  final completer = Completer<void>();
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .handlePlatformMessage(
        PlayLocalSpeechLimits.methodChannelName,
        codec.encodeMethodCall(
          MethodCall('onEvent', <String, Object?>{
            'sessionId': sessionId,
            'type': type,
            'text': ?text,
            'code': ?code,
          }),
        ),
        (_) => completer.complete(),
      );
  await completer.future;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late MethodChannel channel;
  late MacOsOnDeviceSpeechAdapter adapter;
  late List<MethodCall> calls;

  setUp(() {
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    channel = const MethodChannel(PlayLocalSpeechLimits.methodChannelName);
    calls = <MethodCall>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          calls.add(call);
          switch (call.method) {
            case 'probe':
              return <String, Object?>{
                'supported': true,
                'localeId': 'pt-BR',
                'recognizerAvailable': true,
                'supportsOnDeviceRecognition': true,
                'speechAuth': 'authorized',
                'micAuth': 'authorized',
              };
            case 'start':
            case 'finish':
            case 'cancel':
            case 'dispose':
              return null;
            default:
              return null;
          }
        });
    adapter = MacOsOnDeviceSpeechAdapter(channel: channel);
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
    debugDefaultTargetPlatformOverride = null;
  });

  test('channel name is the single approved MethodChannel', () {
    expect(
      PlayLocalSpeechLimits.methodChannelName,
      'eventpro/play_local_speech',
    );
  });

  test('probe does not request permissions (no start)', () async {
    final result = await adapter.probe();
    expect(result.supportsOnDeviceRecognition, isTrue);
    expect(calls.single.method, 'probe');
  });

  test('start requires sessionId and maps platform failures', () async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          if (call.method == 'start') {
            throw PlatformException(
              code: 'permissionDenied',
              message: 'denied',
            );
          }
          return null;
        });
    await expectLater(
      adapter.start(sessionId: 's1'),
      throwsA(isA<PlayLocalSpeechPermissionDeniedException>()),
    );
  });

  test('engineFailed maps to typed exception', () async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          if (call.method == 'start') {
            throw PlatformException(code: 'engineFailed', message: 'engine');
          }
          return null;
        });
    await expectLater(
      adapter.start(sessionId: 's1'),
      throwsA(isA<PlayLocalSpeechEngineException>()),
    );
  });

  test('onEvent delivers typed events; duplicate terminal ignored', () async {
    final events = <PlayLocalSpeechEvent>[];
    final sub = adapter.events.listen(events.add);
    await adapter.start(sessionId: 's1');
    await _emitNativeEvent(sessionId: 's1', type: 'partial', text: 'ola');
    await _emitNativeEvent(
      sessionId: 's1',
      type: 'finalResult',
      text: 'ola mundo',
    );
    await _emitNativeEvent(sessionId: 's1', type: 'finalResult', text: 'stale');
    await Future<void>.delayed(Duration.zero);
    expect(events, hasLength(2));
    expect(events.first.type, PlayLocalSpeechEventType.partial);
    expect(events.last.type, PlayLocalSpeechEventType.finalResult);
    expect(events.last.text, 'ola mundo');
    await sub.cancel();
  });

  test('stale sessionId events are discarded', () async {
    final events = <PlayLocalSpeechEvent>[];
    final sub = adapter.events.listen(events.add);
    await adapter.start(sessionId: 'live');
    await _emitNativeEvent(
      sessionId: 'other',
      type: 'finalResult',
      text: 'nope',
    );
    await Future<void>.delayed(Duration.zero);
    expect(events, isEmpty);
    await sub.cancel();
  });

  test('finish and cancel invoke native methods with sessionId', () async {
    await adapter.start(sessionId: 'abc');
    calls.clear();
    await adapter.finish(sessionId: 'abc');
    expect(calls.single.method, 'finish');
    expect(calls.single.arguments, {'sessionId': 'abc'});

    await adapter.cancel(sessionId: 'abc');
    calls.clear();
    await adapter.start(sessionId: 'abc2');
    calls.clear();
    await adapter.cancel(sessionId: 'abc2');
    expect(calls.single.method, 'cancel');
  });

  test('concurrent start is busy', () async {
    await adapter.start(sessionId: 'a');
    await expectLater(
      adapter.start(sessionId: 'b'),
      throwsA(isA<PlayLocalSpeechBusyException>()),
    );
  });

  test('platformSupported reflects macOS only', () {
    expect(adapter.isPlatformSupported, isTrue);
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    final windowsAdapter = MacOsOnDeviceSpeechAdapter(channel: channel);
    expect(windowsAdapter.isPlatformSupported, isFalse);
  });
}
