import 'dart:convert';

import 'storage/storage_backend.dart';
import 'models.dart';

class LocalStorage {
  LocalStorage._(this._backend);

  static final LocalStorage instance = LocalStorage._(createStorageBackend());

  LocalStorage.withBackend(StorageBackend backend) : _backend = backend;

  final StorageBackend _backend;
  final Map<String, WorkInstance> _instances = {};
  final Map<String, Plan> _plans = {};
  final Map<String, String?> _settings = {};
  Future<void>? _loadFuture;
  Future<void> _writeQueue = Future<void>.value();

  Future<void> init() => _loadFuture ??= _load();

  Future<void> _load() async {
    final contents = await _backend.read();
    if (contents == null) return;

    final decoded = jsonDecode(contents);
    if (decoded is! Map<String, dynamic> ||
        decoded['version'] != 1 ||
        decoded['instances'] is! List ||
        decoded['plans'] is! List) {
      throw const FormatException('Unsupported local survey data format.');
    }

    for (final value in decoded['instances'] as List) {
      final instance =
          WorkInstance.fromJson(Map<String, dynamic>.from(value as Map));
      _instances[instance.id] = instance;
    }
    for (final value in decoded['plans'] as List) {
      final plan = Plan.fromDoc(Map<String, dynamic>.from(value as Map));
      _plans[plan.id] = plan;
    }
    if (decoded['settings'] is Map) {
      final settings = Map<String, dynamic>.from(decoded['settings'] as Map);
      for (final entry in settings.entries) {
        _settings[entry.key] = entry.value as String?;
      }
    }
  }

  Future<void> _save() {
    final contents = jsonEncode({
      'version': 1,
      'instances':
          _instances.values.map((instance) => instance.toJson()).toList(),
      'plans': _plans.values.map((plan) => plan.toDoc()).toList(),
      'settings': _settings,
    });
    final write = _writeQueue.then((_) => _backend.write(contents));
    _writeQueue = write;
    return write;
  }

  Future<List<WorkInstance>> listInstances() async {
    await init();
    final instances = _instances.values.toList()
      ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
    return instances;
  }

  Future<void> insertInstance(WorkInstance instance) async {
    await init();
    _instances[instance.id] = instance;
    await _save();
  }

  Future<void> deleteInstance(String id) async {
    await init();
    _instances.remove(id);
    _plans.removeWhere((_, plan) => plan.instanceId == id);
    await _save();
  }

  Future<List<Plan>> listPlans(String instanceId) async {
    await init();
    final plans = _plans.values
        .where((plan) => plan.instanceId == instanceId)
        .toList()
      ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return plans;
  }

  Future<Plan?> getPlan(String id) async {
    await init();
    return _plans[id];
  }

  Future<void> upsertPlan(Plan plan) async {
    await init();
    _plans[plan.id] = plan;
    await _save();
  }

  Future<void> purgePlan(String planId) async {
    await init();
    _plans.remove(planId);
    await _save();
  }

  Future<String?> getSetting(String key) async {
    await init();
    return _settings[key];
  }

  Future<void> setSetting(String key, String? value) async {
    await init();
    _settings[key] = value;
    await _save();
  }
}
