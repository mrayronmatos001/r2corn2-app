/// Estado "ao vivo" que alguns textos das peças precisam (porta aberta, bomba ligada...).
class PartLive {
  const PartLive({this.door = false, this.lid = false, this.fan = false, this.pump = false, this.angle = 0});
  final bool door;
  final bool lid;
  final bool fan;
  final bool pump;
  final double angle;
}

/// Uma peça do modelo: nome, texto, fatos (rótulo, valor) e ações (chave, rótulo do botão).
class PartInfo {
  const PartInfo({
    required this.id,
    required this.category,
    required this.name,
    required this.description,
    required this.facts,
    this.actions,
  });

  final String id;
  final String category;
  final String name;
  final String description;
  final List<(String, String)> Function(PartLive live) facts;
  final List<(String, String)> Function(PartLive live)? actions;

  /// Nome curto usado no chip da lista (tira o que vem entre parênteses).
  String get chipName => name.replaceAll(RegExp(r' \(.*\)'), '').replaceAll(' com optoacopladores', '');
}

const Map<String, int> categoryColors = {'est': 0xFF9A9AA2, 'ele': 0xFFFFFFFF, 'sen': 0xFF8DB6FF, 'atu': 0xFF3D7BF0};

const Map<String, String> partIcons = {
  'caixote': 'crate', 'mesa': 'table', 'terra': 'soil', 'caixa': 'cbox', 'mcu': 'cpu', 'rele': 'relay',
  'lm2596': 'stepdown', 'modsolo': 'module', 'protoboard': 'grid', 'baterias': 'battery', 'dht22': 'temp',
  'solo': 'probe', 'nivel': 'waves', 'porta': 'door', 'servo': 'servo', 'cooler': 'fan', 'bomba': 'pump', 'cano': 'pipe',
};

const List<(String, List<String>)> partGroups = [
  ('Estrutura', ['caixote', 'mesa', 'terra']),
  ('Eletrônica', ['caixa', 'mcu', 'rele', 'lm2596', 'modsolo', 'protoboard', 'baterias']),
  ('Sensores', ['dht22', 'solo', 'nivel']),
  ('Atuadores', ['porta', 'servo', 'cooler', 'bomba', 'cano']),
];
