// Gerado a partir do protótipo web (objeto INFO): textos das peças e fatos.
import 'part_models.dart';

const Map<String, String> partCategories = {'est': 'Estrutura', 'ele': 'Eletrônica', 'sen': 'Sensor', 'atu': 'Atuador'};

final Map<String, PartInfo> partInfos = {
  'caixote': PartInfo(
    id: 'caixote',
    category: 'est',
    name: 'Caixote externo e tampa',
    description: 'Caixa plástica transparente que forma o corpo da estufa. A tampa recebe a caixa do circuito e o cooler, e os fechos laterais seguram a tampa no lugar.',
    facts: (live) => [
      ('Material', 'Plástico transparente'),
      ('Em cima da tampa', 'Cooler (ponta esquerda) e caixa do circuito (ponta oposta)'),
      ('Por dentro da tampa', 'Sensor DHT22 e cooler'),
      ('Lateral direita', 'Porta, com o servo por fora'),
    ],
  ),
  'mesa': PartInfo(
    id: 'mesa',
    category: 'est',
    name: 'Mesa de PVC',
    description: 'Quatro pernas de tubo de PVC sustentam a tampa de um caixote interno, que serve de tampo. Em cima fica o caixote com terra; embaixo fica o reservatório de água.',
    facts: (live) => [
      ('Pernas', '4 tubos de PVC'),
      ('Tampo', 'Tampa do caixote interno'),
      ('Apoia', 'Caixote com terra'),
    ],
  ),
  'terra': PartInfo(
    id: 'terra',
    category: 'est',
    name: 'Caixote com terra',
    description: 'Caixote menor onde as plantas crescem. Fica sobre a mesa. A sonda de umidade está enterrada nele e um cano preto, mais alto, irriga a região quando a bomba liga.',
    facts: (live) => [
      ('Sonda', 'Sensor de umidade do solo'),
      ('Irrigação', 'Cano preto, alimentado pela minibomba'),
      ('Mudas', 'Ilustrativas neste modelo'),
      ('Drenagem', 'Furos no fundo e calços embaixo, para o excesso de água escorrer'),
    ],
  ),
  'caixa': PartInfo(
    id: 'caixa',
    category: 'ele',
    name: 'Caixa do circuito',
    description: 'Caixa plástica pequena sobre a tampa, com a própria tampinha articulada. Abriga toda a eletrônica da estufa. Toque na tampinha para abrir e fechar.',
    facts: (live) => [
      ('Posição', 'Em cima da tampa, na ponta oposta ao cooler'),
      ('Tampinha', live.lid ? 'Aberta' : 'Fechada'),
      ('Dentro', 'Arduino Mega WiFi, relé, LM2596, módulo do solo, protoboard e baterias'),
    ],
    actions: (live) => [('lid', live.lid ? 'Fechar tampinha' : 'Abrir tampinha')],
  ),
  'mcu': PartInfo(
    id: 'mcu',
    category: 'ele',
    name: 'Arduino Mega WiFi',
    description: 'Placa controladora do projeto. Lê os sensores e comanda o relé e o servo da porta. Combina um microcontrolador ATmega2560 com um módulo Wi-Fi ESP8266 na mesma placa.',
    facts: (live) => [
      ('Modelo', 'Arduino Mega WiFi'),
      ('Recebe', 'DHT22, sensor de solo e sensor de nível'),
      ('Comanda', 'Relé e servo da porta'),
      ('Conexão', 'Wi-Fi integrado'),
    ],
  ),
  'rele': PartInfo(
    id: 'rele',
    category: 'ele',
    name: 'Relé de 2 canais com optoacopladores',
    description: 'Liga e desliga cargas maiores, como a bomba e o cooler, a partir dos sinais da placa controladora. Os optoacopladores isolam o circuito de controle do circuito de potência.',
    facts: (live) => [
      ('Canais', '2'),
      ('Isolamento', 'Optoacopladores'),
      ('Uso de cada canal', 'A definir'),
    ],
  ),
  'lm2596': PartInfo(
    id: 'lm2596',
    category: 'ele',
    name: 'Regulador LM2596 (step down)',
    description: 'Módulo que reduz a tensão das baterias. A saída alimenta as linhas da mini protoboard.',
    facts: (live) => [
      ('Entrada', '2 baterias de lítio em série'),
      ('Saída', 'Linhas da mini protoboard'),
    ],
  ),
  'modsolo': PartInfo(
    id: 'modsolo',
    category: 'ele',
    name: 'Módulo do sensor de solo',
    description: 'Pequena placa que liga a sonda de umidade do solo à placa controladora.',
    facts: (live) => [
      ('Ligação da sonda', 'Lados 2 e 4 do módulo'),
      ('Sonda', 'No caixote com terra'),
    ],
  ),
  'protoboard': PartInfo(
    id: 'protoboard',
    category: 'ele',
    name: 'Mini protoboard',
    description: 'Distribui a alimentação do circuito em três linhas.',
    facts: (live) => [
      ('Linha 1', 'GND'),
      ('Linha 2', '5 V'),
      ('Linha 3', '7 V, saída do LM2596'),
    ],
  ),
  'baterias': PartInfo(
    id: 'baterias',
    category: 'ele',
    name: '2 baterias 18650 em série',
    description: 'Duas células de lítio de 3,7 V, cada uma em um suporte preto, ligadas em série.',
    facts: (live) => [
      ('Células', '2 × 18650, 3,7 V'),
      ('Ligação', 'Em série'),
      ('Tensão nominal', '7,4 V'),
    ],
  ),
  'dht22': PartInfo(
    id: 'dht22',
    category: 'sen',
    name: 'Sensor DHT22',
    description: 'Mede temperatura e umidade do ar. Fica preso por dentro da tampa, logo abaixo da caixa do circuito.',
    facts: (live) => [
      ('Mede', 'Temperatura e umidade do ar'),
      ('Faixa', '−40 a 80 °C · 0 a 100 %'),
      ('Leitura de exemplo', '28,4 °C · 71 % (simulada)'),
    ],
  ),
  'solo': PartInfo(
    id: 'solo',
    category: 'sen',
    name: 'Sensor de umidade do solo',
    description: 'Sonda enterrada na terra do caixote interno. Seu cabo vai até o módulo na caixa do circuito.',
    facts: (live) => [
      ('Posição', 'Dentro do caixote com terra'),
      ('Módulo', 'Lados 2 e 4'),
      ('Leitura de exemplo', '46 % (simulada)'),
    ],
  ),
  'nivel': PartInfo(
    id: 'nivel',
    category: 'sen',
    name: 'Sensor de nível de água',
    description: 'Fica no cantinho do fundo, ao lado da minibomba, e indica se há água no reservatório. Serve para evitar que a bomba funcione seca.',
    facts: (live) => [
      ('Posição', 'Canto do fundo, ao lado da bomba'),
      ('Leitura de exemplo', 'Nível OK (simulada)'),
    ],
  ),
  'bomba': PartInfo(
    id: 'bomba',
    category: 'atu',
    name: 'Minibomba 3 a 5 V',
    description: 'Fica no cantinho do fundo, do lado da caixa do circuito, 3 cm acima do piso, mergulhada na água. Quando liga, empurra a água por uma mangueira até o cano preto sobre o caixote com terra. Toque nela para simular.',
    facts: (live) => [
      ('Tensão', '3 a 5 V'),
      ('Altura', '3 cm acima do fundo'),
      ('Acionamento', 'Relé (canal a confirmar)'),
      ('Saída da água', 'Gotejo ou mangueira furada, nunca jato direto sobre a sonda'),
      ('Estado', live.pump ? 'Bombeando' : 'Parada'),
    ],
    actions: (live) => [('pump', live.pump ? 'Desligar bomba' : 'Ligar bomba')],
  ),
  'cano': PartInfo(
    id: 'cano',
    category: 'atu',
    name: 'Cano de irrigação',
    description: 'Cano preto grande que atravessa a estufa no alto, de uma lateral à outra, por cima do caixote com terra. Depois que a minibomba liga, a água sobe pela mangueira, entra por uma ponta e cai pelos furos, irrigando a região.',
    facts: (live) => [
      ('Posição', 'No alto, de lateral a lateral'),
      ('Recebe água de', 'Minibomba, pela mangueira'),
      ('Estado', live.pump ? 'Irrigando' : 'Seco'),
    ],
    actions: (live) => [('pump', live.pump ? 'Desligar bomba' : 'Ligar bomba')],
  ),
  'servo': PartInfo(
    id: 'servo',
    category: 'atu',
    name: 'Servo da porta',
    description: 'Micro servo azul que move a porta lateral. Fica do lado de fora, abaixo da porta, para não ser molhado pela umidade da estufa.',
    facts: (live) => [
      ('Tipo', 'Micro servo'),
      ('Posição', 'Parede externa, abaixo da porta'),
      ('Porta', live.door ? 'Aberta' : 'Fechada'),
    ],
    actions: (live) => [('door', live.door ? 'Fechar porta' : 'Abrir porta')],
  ),
  'cooler': PartInfo(
    id: 'cooler',
    category: 'atu',
    name: 'Cooler de ventilação',
    description: 'O ventilador fica embaixo da tampa, alinhado com a abertura circular da placa traseira, por onde o ar entra. A boca de saída aponta para a porta, na lateral oposta, então o ar atravessa a estufa e escapa por ela. A etiqueta diz R2-CORN2, unidade de suporte biológico, UFRN, mini estufa, unidade 001. Toque nele para ligar.',
    facts: (live) => [
      ('Entrada de ar', 'Abertura circular na placa traseira'),
      ('Boca de saída', 'Aponta para a porta'),
      ('Posição', 'Ponta esquerda da tampa, oposta à caixa do circuito'),
      ('Porta', 'Na lateral oposta ao cooler'),
      ('Estado', live.fan ? 'Girando (fluxo de ar visível)' : 'Parado'),
    ],
    actions: (live) => [('fan', live.fan ? 'Desligar cooler' : 'Ligar cooler')],
  ),
  'porta': PartInfo(
    id: 'porta',
    category: 'atu',
    name: 'Porta lateral',
    description: 'Placa metálica com dobradiças na borda inferior, movida por um servo. Dá acesso ao interior da estufa e fica na lateral oposta à saída de ar do cooler: aberta, o ar atravessa a estufa e sai por ela. Toque nela para abrir ou fechar.',
    facts: (live) => [
      ('Dobradiças', 'Borda inferior'),
      ('Acionamento', 'Micro servo'),
      ('Estado', (live.door ? 'Aberta' : 'Fechada') + ' (${live.angle.round()}°)'),
    ],
    actions: (live) => [('door', live.door ? 'Fechar porta' : 'Abrir porta')],
  ),
};
