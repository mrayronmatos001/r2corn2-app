import 'dart:async';

import '../../domain/models/crop_profile.dart';
import '../../utils/result.dart';
import '../services/greenhouse_service.dart';
import '../services/local_storage.dart';

/// Fonte única da verdade para os perfis de cultivo e para os limites
/// que estão valendo agora.
///
/// Regra do app: os perfis são só um ponto de partida. Ao tocar num perfil,
/// os limites dele são copiados para [current]; depois o usuário pode ajustar
/// cada limite sem alterar o perfil original.
class ProfileRepository {
  ProfileRepository({required GreenhouseService service, LocalStorage? storage})
      : _service = service,
        _storage = storage,
        _current = CropProfile.presets.first {
    // Perfis criados em outras vezes que o app foi aberto.
    for (final p in storage?.readProfiles() ?? const <CropProfile>[]) {
      final taken = CropProfile.presets.any((x) => x.name.toLowerCase() == p.name.toLowerCase());
      if (!taken) _custom.add(p);
    }
    _service.writeLimits(_current);
  }

  final GreenhouseService _service;
  final LocalStorage? _storage;
  final _changes = StreamController<void>.broadcast();

  final List<CropProfile> _custom = [];
  CropProfile _current;

  /// Perfis prontos + perfis criados pelo usuário.
  List<CropProfile> get profiles =>
      List.unmodifiable([...CropProfile.presets, ..._custom]);

  /// Limites em vigor (o perfil escolhido, com os ajustes do usuário).
  CropProfile get current => _current;

  /// Emite um aviso sempre que perfis ou limites mudam.
  Stream<void> get changes => _changes.stream;

  Result<void> selectProfile(String name) {
    final match = profiles.where((p) => p.name == name);
    if (match.isEmpty) return Failure(Exception('Perfil "$name" não existe.'));
    _setCurrent(match.first);
    return const Ok<void>(null);
  }

  /// Ajusta os limites em vigor, mantendo o nome do perfil.
  void updateLimits(CropProfile limits) => _setCurrent(limits);

  Result<void> createProfile(CropProfile profile) {
    final name = profile.name.trim();
    if (name.isEmpty) return Failure(Exception('Dê um nome ao perfil.'));
    final exists = profiles.any((p) => p.name.toLowerCase() == name.toLowerCase());
    if (exists) return Failure(Exception('Já existe um perfil chamado "$name".'));
    final created = profile.copyWith(name: name, isCustom: true);
    _custom.add(created);
    _storage?.saveProfiles(_custom);
    _setCurrent(created);
    return const Ok<void>(null);
  }

  Result<void> deleteProfile(String name) {
    final index = _custom.indexWhere((p) => p.name == name);
    if (index < 0) return Failure(Exception('Só perfis criados por você podem ser excluídos.'));
    _custom.removeAt(index);
    _storage?.saveProfiles(_custom);
    if (_current.name == name) {
      _current = CropProfile.presets.first;
      _service.writeLimits(_current);
    }
    _changes.add(null);
    return const Ok<void>(null);
  }

  void _setCurrent(CropProfile profile) {
    _current = profile;
    _service.writeLimits(profile);
    _changes.add(null);
  }

  void dispose() => _changes.close();
}
