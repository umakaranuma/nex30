import 'package:hive_ce_flutter/hive_flutter.dart';

/// Offline-first key/value storage. Every check-in is written here first so the
/// UI never waits on the network.
abstract class LocalStore {
  Map<String, dynamic>? read(String key);
  Future<void> write(String key, Map<String, dynamic> value);
  Future<void> clear();
}

class HiveStore implements LocalStore {
  HiveStore._(this._box);
  final Box<dynamic> _box;

  static Future<HiveStore> open() async {
    await Hive.initFlutter();
    return HiveStore._(await Hive.openBox<dynamic>('nex30'));
  }

  @override
  Map<String, dynamic>? read(String key) {
    final v = _box.get(key);
    return v == null ? null : _deep(v as Map) as Map<String, dynamic>;
  }

  /// Hive returns `Map<dynamic, dynamic>`; convert back to JSON-shaped maps.
  static Object? _deep(Object? v) {
    if (v is Map) {
      return <String, dynamic>{
        for (final e in v.entries) '${e.key}': _deep(e.value),
      };
    }
    if (v is List) return [for (final e in v) _deep(e)];
    return v;
  }

  @override
  Future<void> write(String key, Map<String, dynamic> value) =>
      _box.put(key, value);

  @override
  Future<void> clear() => _box.clear();
}

class MemoryStore implements LocalStore {
  final _data = <String, Map<String, dynamic>>{};

  @override
  Map<String, dynamic>? read(String key) => _data[key];

  @override
  Future<void> write(String key, Map<String, dynamic> value) async =>
      _data[key] = value;

  @override
  Future<void> clear() async => _data.clear();
}
