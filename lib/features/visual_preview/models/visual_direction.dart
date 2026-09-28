import 'visual_style.dart';

/// Ambiente físico do evento: interno ou externo.
enum VisualEnvironment {
  indoor,
  outdoor;

  String get label => switch (this) {
    VisualEnvironment.indoor => 'Interno',
    VisualEnvironment.outdoor => 'Externo',
  };
}

/// Período do dia em que a cena é ambientada.
enum VisualMoment {
  day,
  dusk,
  night;

  String get label => switch (this) {
    VisualMoment.day => 'Diurno',
    VisualMoment.dusk => 'Entardecer',
    VisualMoment.night => 'Noturno',
  };
}

/// Atmosfera emocional desejada para a apresentação.
enum VisualAtmosphere {
  premium,
  corporate,
  party,
  elegant,
  modern,
  sophisticated;

  String get label => switch (this) {
    VisualAtmosphere.premium => 'Premium',
    VisualAtmosphere.corporate => 'Corporativo',
    VisualAtmosphere.party => 'Festa',
    VisualAtmosphere.elegant => 'Elegante',
    VisualAtmosphere.modern => 'Moderno',
    VisualAtmosphere.sophisticated => 'Sofisticado',
  };
}

/// Direção artística completa escolhida pelo usuário para o render.
///
/// Imutável; mudanças são feitas via [copyWith] pelo notifier da UI.
class VisualDirection {
  const VisualDirection({
    this.style = VisualStyle.defaultStyle,
    this.environment = VisualEnvironment.outdoor,
    this.moment = VisualMoment.night,
    this.atmosphere = VisualAtmosphere.premium,
  });

  final VisualStyle style;
  final VisualEnvironment environment;
  final VisualMoment moment;
  final VisualAtmosphere atmosphere;

  VisualDirection copyWith({
    VisualStyle? style,
    VisualEnvironment? environment,
    VisualMoment? moment,
    VisualAtmosphere? atmosphere,
  }) {
    return VisualDirection(
      style: style ?? this.style,
      environment: environment ?? this.environment,
      moment: moment ?? this.moment,
      atmosphere: atmosphere ?? this.atmosphere,
    );
  }

  static const VisualDirection defaults = VisualDirection();
}
