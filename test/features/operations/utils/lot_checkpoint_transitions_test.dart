import 'package:eventpro/features/operations/models/lot_checkpoint_type.dart';
import 'package:eventpro/features/operations/utils/lot_checkpoint_transitions.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('LotCheckpointTransitions — ciclo logístico (FASE 3F)', () {
    test('ciclo ordenado tem 9 etapas e começa em separation', () {
      expect(LotCheckpointTransitions.cycle, hasLength(9));
      expect(LotCheckpointTransitions.cycle, const [
        LotCheckpointType.separation,
        LotCheckpointType.conference,
        LotCheckpointType.loading,
        LotCheckpointType.inTransit,
        LotCheckpointType.delivery,
        LotCheckpointType.checkpoint,
        LotCheckpointType.returning,
        LotCheckpointType.devolution,
        LotCheckpointType.finalization,
      ]);
    });

    test('canRegister — primeira etapa é permitida com ciclo vazio', () {
      expect(
        LotCheckpointTransitions.canRegister(LotCheckpointType.separation),
        isTrue,
      );
    });

    test('canRegister — fluxo linear completo é permitido', () {
      expect(
        LotCheckpointTransitions.canRegister(
          LotCheckpointType.conference,
          lastCompletedType: LotCheckpointType.separation,
        ),
        isTrue,
      );
      expect(
        LotCheckpointTransitions.canRegister(
          LotCheckpointType.loading,
          lastCompletedType: LotCheckpointType.conference,
        ),
        isTrue,
      );
      expect(
        LotCheckpointTransitions.canRegister(
          LotCheckpointType.inTransit,
          lastCompletedType: LotCheckpointType.loading,
        ),
        isTrue,
      );
      expect(
        LotCheckpointTransitions.canRegister(
          LotCheckpointType.delivery,
          lastCompletedType: LotCheckpointType.inTransit,
        ),
        isTrue,
      );
      expect(
        LotCheckpointTransitions.canRegister(
          LotCheckpointType.checkpoint,
          lastCompletedType: LotCheckpointType.delivery,
        ),
        isTrue,
      );
      expect(
        LotCheckpointTransitions.canRegister(
          LotCheckpointType.returning,
          lastCompletedType: LotCheckpointType.checkpoint,
        ),
        isTrue,
      );
      expect(
        LotCheckpointTransitions.canRegister(
          LotCheckpointType.devolution,
          lastCompletedType: LotCheckpointType.returning,
        ),
        isTrue,
      );
      expect(
        LotCheckpointTransitions.canRegister(
          LotCheckpointType.finalization,
          lastCompletedType: LotCheckpointType.devolution,
        ),
        isTrue,
      );
    });

    test('canRegister — pulo de etapa é rejeitado', () {
      expect(
        LotCheckpointTransitions.canRegister(
          LotCheckpointType.conference,
          lastCompletedType: null,
        ),
        isFalse,
      );
      expect(
        LotCheckpointTransitions.canRegister(
          LotCheckpointType.loading,
          lastCompletedType: LotCheckpointType.separation,
        ),
        isFalse,
      );
      expect(
        LotCheckpointTransitions.canRegister(
          LotCheckpointType.finalization,
          lastCompletedType: LotCheckpointType.separation,
        ),
        isFalse,
      );
    });

    test('canRegister — regressão é rejeitada', () {
      expect(
        LotCheckpointTransitions.canRegister(
          LotCheckpointType.separation,
          lastCompletedType: LotCheckpointType.conference,
        ),
        isFalse,
      );
      expect(
        LotCheckpointTransitions.canRegister(
          LotCheckpointType.inTransit,
          lastCompletedType: LotCheckpointType.delivery,
        ),
        isFalse,
      );
    });

    test(
      'canRegister — repetição indevida é rejeitada (exceto checkpoint)',
      () {
        expect(
          LotCheckpointTransitions.canRegister(
            LotCheckpointType.separation,
            lastCompletedType: LotCheckpointType.separation,
          ),
          isFalse,
        );
        expect(
          LotCheckpointTransitions.canRegister(
            LotCheckpointType.returning,
            lastCompletedType: LotCheckpointType.returning,
          ),
          isFalse,
        );
      },
    );

    test('canRegister — checkpoint pode repetir no evento', () {
      expect(
        LotCheckpointTransitions.canRegister(
          LotCheckpointType.checkpoint,
          lastCompletedType: LotCheckpointType.checkpoint,
        ),
        isTrue,
      );
      // Duas repetições seguidas também são permitidas.
      expect(
        LotCheckpointTransitions.canRegister(
          LotCheckpointType.checkpoint,
          lastCompletedType: LotCheckpointType.checkpoint,
        ),
        isTrue,
      );
    });

    test('canRegister — finalization após checkpoint é permitido', () {
      expect(
        LotCheckpointTransitions.canRegister(
          LotCheckpointType.finalization,
          lastCompletedType: LotCheckpointType.checkpoint,
        ),
        isTrue,
      );
    });

    test('canRegister — finalization é terminal', () {
      expect(
        LotCheckpointTransitions.canRegister(
          LotCheckpointType.returning,
          lastCompletedType: LotCheckpointType.finalization,
        ),
        isFalse,
      );
    });

    test('next — primeira etapa quando o ciclo não começou', () {
      expect(LotCheckpointTransitions.next(null), LotCheckpointType.separation);
    });

    test('next — próxima etapa do ciclo', () {
      expect(
        LotCheckpointTransitions.next(LotCheckpointType.conference),
        LotCheckpointType.loading,
      );
      expect(
        LotCheckpointTransitions.next(LotCheckpointType.delivery),
        LotCheckpointType.checkpoint,
      );
      expect(
        LotCheckpointTransitions.next(LotCheckpointType.devolution),
        LotCheckpointType.finalization,
      );
    });

    test('next — null quando o ciclo está completo', () {
      expect(
        LotCheckpointTransitions.next(LotCheckpointType.finalization),
        isNull,
      );
    });

    test('isComplete — somente após finalization', () {
      expect(LotCheckpointTransitions.isComplete(null), isFalse);
      expect(
        LotCheckpointTransitions.isComplete(LotCheckpointType.devolution),
        isFalse,
      );
      expect(
        LotCheckpointTransitions.isComplete(LotCheckpointType.finalization),
        isTrue,
      );
    });
  });
}
