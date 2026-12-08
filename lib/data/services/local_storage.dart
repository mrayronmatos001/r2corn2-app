import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/models/crop_profile.dart';

/// Guarda no aparelho o que não pode se perder quando o app fecha.
///
/// É o equivalente ao `localStorage` do protótipo web, com as mesmas chaves:
///  * `r2c-perfis`         perfis de cultivo criados pelo usuário;
///  * `r2dev`              modo desenvolvedor ligado ou desligado;
///  * `r2c-missoes-v2`     missões do primeiro acesso já concluídas.
///
/// Um *Service* só embrulha a fonte de dados; quem decide o que guardar e
/// quando são os repositórios e os ViewModels.
class LocalStorage {
  LocalStorage(this._prefs);
  final SharedPreferences _prefs;

  /// Abre o armazenamento (assíncrono: o Android lê o arquivo do disco).
  static Future<LocalStorage> open() async => LocalStorage(await SharedPreferences.getInstance());

  static const _profilesKey = 'r2c-perfis';
  static const _devKey = 'r2dev';
  static const _missionsKey = 'r2c-missoes-v2';
  static const _soilFaultKey = 'r2c-falha-solo';
  static const _tempFaultKey = 'r2c-falha-temp';

  // ----- perfis de cultivo -----
  List<CropProfile> readProfiles() {
    final raw = _prefs.getString(_profilesKey);
    if (raw == null) return const [];
    try {
      final list = jsonDecode(raw);
      if (list is! List) return const [];
      return list.map(CropProfile.fromJson).whereType<CropProfile>().toList();
    } catch (_) {
      return const []; // arquivo corrompido: começa sem perfis
    }
  }

  Future<void> saveProfiles(List<CropProfile> custom) =>
      _prefs.setString(_profilesKey, jsonEncode([for (final p in custom) p.toJson()]));

  // ----- modo desenvolvedor -----
  bool get devMode => _prefs.getBool(_devKey) ?? false;
  Future<void> setDevMode(bool value) => _prefs.setBool(_devKey, value);

  // ----- falha do sensor de solo -----
  /// A falha fica salva: ela só some quando a pessoa confirma que verificou ou
  /// trocou o sensor (botão "Sensor verificado"), mesmo se o app for fechado.
  bool get soilFault => _prefs.getBool(_soilFaultKey) ?? false;
  Future<void> setSoilFault(bool value) => _prefs.setBool(_soilFaultKey, value);

  bool get tempFault => _prefs.getBool(_tempFaultKey) ?? false;
  Future<void> setTempFault(bool value) => _prefs.setBool(_tempFaultKey, value);

  // ----- missões -----
  Map<String, bool> readMissions() {
    final raw = _prefs.getString(_missionsKey);
    if (raw == null) return {};
    try {
      final map = jsonDecode(raw);
      if (map is! Map) return {};
      return {
        for (final e in map.entries)
          if (e.key is String && e.value == true) e.key as String: true,
      };
    } catch (_) {
      return {};
    }
  }

  Future<void> saveMissions(Map<String, bool> missions) =>
      _prefs.setString(_missionsKey, jsonEncode(missions));
}
