/// App-wide state controller (ChangeNotifier, exposed via `provider`).
///
/// Owns: the list of work instances, the active instance, its plans, and the
/// create / save / delete / import / export operations.
library;

import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import 'cat_file.dart';
import 'geo/compute.dart';
import 'local_storage.dart';
import 'models.dart';

class AppController extends ChangeNotifier {
  AppController({LocalStorage? storage})
      : storage = storage ?? LocalStorage.instance;

  final LocalStorage storage;
  static const _uuid = Uuid();

  List<WorkInstance> instances = [];
  WorkInstance? currentInstance;
  List<Plan> plans = [];
  bool busy = false;
  bool get hasInstance => currentInstance != null;

  Future<void> init() async {
    await storage.init();
    instances = await storage.listInstances();
    if (instances.isEmpty) {
      final def = WorkInstance(
        id: _uuid.v4(),
        name: 'My Surveys',
        description: 'Default instance',
        createdAt: DateTime.now().toUtc(),
      );
      await storage.insertInstance(def);
      instances = await storage.listInstances();
    }
    currentInstance = instances.first;
    await _loadPlans();
  }

  Future<void> _loadPlans() async {
    plans = currentInstance == null
        ? []
        : await storage.listPlans(currentInstance!.id);
    notifyListeners();
  }

  // ---------- instances (a person can have different instances) ----------

  Future<WorkInstance> createInstance(String name, String description) async {
    busy = true;
    notifyListeners();
    final ins = WorkInstance(
      id: _uuid.v4(),
      name: name,
      description: description,
      createdAt: DateTime.now().toUtc(),
    );
    await storage.insertInstance(ins);
    instances = await storage.listInstances();
    busy = false;
    notifyListeners();
    return ins;
  }

  Future<void> switchInstance(String id) async {
    currentInstance = instances.firstWhere((i) => i.id == id);
    await _loadPlans();
  }

  Future<void> deleteInstance(String id) async {
    busy = true;
    notifyListeners();
    await storage.deleteInstance(id);
    if (currentInstance?.id == id) {
      instances = await storage.listInstances();
      currentInstance = instances.isEmpty ? null : instances.first;
    } else {
      instances = await storage.listInstances();
    }
    await _loadPlans();
    busy = false;
    notifyListeners();
  }

  // ---------- plans ----------

  Future<Plan> newPlan(String name) async {
    final plan = Plan(
      id: _uuid.v4(),
      instanceId: currentInstance!.id,
      name: name,
    );
    await storage.upsertPlan(plan);
    await _loadPlans();
    return plan;
  }

  /// Recomputes stats, stamps revision/updatedAt, and persists locally.
  Future<void> savePlan(Plan plan) async {
    final stats = computeStats(plan.points);
    plan.areaM2 = stats.areaM2;
    plan.perimeterM = stats.perimeterM;
    plan.closingError = stats.closingError;
    plan.revision += 1;
    plan.updatedAt = DateTime.now().toUtc();
    plan.instanceId = currentInstance?.id ?? plan.instanceId;
    await storage.upsertPlan(plan);
    await _loadPlans();
  }

  Future<void> deletePlan(Plan plan) async {
    await storage.purgePlan(plan.id);
    await _loadPlans();
  }

  Future<void> renamePlan(Plan plan, String name) async {
    plan.name = name;
    await savePlan(plan);
  }

  /// Upload / restore a .cat plan file into the current instance.
  Future<Plan> importCatFile(String content) async {
    final plan = CatFile.decode(content, instanceId: currentInstance!.id);
    plan.instanceId = currentInstance!.id;
    await savePlan(plan);
    return plan;
  }
}
