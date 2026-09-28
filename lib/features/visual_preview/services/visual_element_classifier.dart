import '../models/visual_scene_element.dart';

/// Classifica itens reais de produção em categorias visuais determinísticas.
///
/// Analogia com `LocalAssistantIntentClassifier`: nenhuma lista rígida de
/// termos fixos; a classificação cruza o nome do item, o nome do equipamento e
/// o nome da categoria do equipamento com termos semânticos amplos, em
/// minúsculas e sem acento.
class VisualElementClassifier {
  const VisualElementClassifier();

  /// Classifica um item pelo seu nome comercial (item de orçamento).
  VisualElementKind classifyByText(String? text) => _match(text);

  /// Classifica um item cruzando nome do item e categoria do equipamento.
  VisualElementKind classifyByCategory(String? text) => _match(text);

  VisualElementKind _match(String? raw) {
    final text = _normalize(raw);
    if (text.isEmpty) {
      return VisualElementKind.other;
    }
    if (_containsAny(text, stageTerms)) return VisualElementKind.stage;
    if (_containsAny(text, ledTerms)) return VisualElementKind.ledPanel;
    if (_containsAny(text, soundTerms)) return VisualElementKind.sound;
    if (_containsAny(text, lightingTerms)) return VisualElementKind.lighting;
    if (_containsAny(text, decorationTerms))
      return VisualElementKind.decoration;
    if (_containsAny(text, furnitureTerms)) return VisualElementKind.furniture;
    if (_containsAny(text, djTerms)) return VisualElementKind.dj;
    if (_containsAny(text, structureTerms)) return VisualElementKind.structure;
    if (_containsAny(text, transportTerms)) return VisualElementKind.transport;
    return VisualElementKind.other;
  }

  String _normalize(String? raw) {
    if (raw == null) return '';
    final lower = raw.toLowerCase();
    final withOutAccents = lower
        .replaceAll('á', 'a')
        .replaceAll('à', 'a')
        .replaceAll('ã', 'a')
        .replaceAll('â', 'a')
        .replaceAll('é', 'e')
        .replaceAll('ê', 'e')
        .replaceAll('í', 'i')
        .replaceAll('ó', 'o')
        .replaceAll('ô', 'o')
        .replaceAll('õ', 'o')
        .replaceAll('ú', 'u')
        .replaceAll('ü', 'u')
        .replaceAll('ç', 'c');
    return withOutAccents.trim();
  }

  bool _containsAny(String text, List<String> terms) {
    for (final term in terms) {
      if (RegExp('\\b${RegExp.escape(term)}\\b').hasMatch(text)) return true;
    }
    return false;
  }

  static const stageTerms = [
    'palco',
    'stage',
    'tablado',
    'passarela',
    'trio eletrico',
    'bateria',
    'perna de pau',
  ];

  static const ledTerms = [
    'painel de led',
    'paineis de led',
    'tela de led',
    'video wall',
    'telao',
    'projetor',
    'lcd',
  ];

  static const soundTerms = [
    'som',
    'caixa de som',
    'caixa acustica',
    'caixa amplificada',
    'microfone',
    'microfones',
    'amplificador',
    'amplificadores',
    'consola',
    'mesa de som',
    'subwoofer',
    'retorno',
    'palco monitor',
    'monitor de palco',
    'headset',
    'violao',
    'piano',
    'dj set',
    'mixer',
  ];

  static const lightingTerms = [
    'iluminacao',
    'luz',
    'luzes',
    'light',
    'lighting',
    'par',
    'moving head',
    'led par',
    'balizador',
    'spota',
    'spot',
    'strobe',
    'canhao',
    'laser',
    'maquina de fumaca',
    'vara de luz',
    'tela de fundo',
  ];

  static const furnitureTerms = [
    'mesa',
    'cadeira',
    'sofa',
    'sofas',
    'balcao',
    'buffet',
    'lounger',
    'poltrona',
    'diva',
    'mobilia',
    'mobiliario',
  ];

  static const decorationTerms = [
    'decoracao',
    'decor',
    'flor',
    'flores',
    'florais',
    'arranjo',
    'arranjos',
    'balao',
    'baloes',
    'painel de fundo',
    'letreiro',
    'cortina',
    'tenda',
    'carpete',
    'tapete',
    'centro de mesa',
  ];

  static const djTerms = ['dj', 'disc jockey', 'dee jay'];

  static const structureTerms = [
    'estrutura',
    'piso',
    'pista de danca',
    'pista',
    'gerador',
    'geradores',
    'tripe',
    'torre',
    'gradil',
    'arquibancada',
    'cobertura',
    'palco principal',
    'backline',
  ];

  static const transportTerms = [
    'transporte',
    'van',
    'onibus',
    'bus',
    'carro',
    'veiculo',
    'moto',
  ];
}
