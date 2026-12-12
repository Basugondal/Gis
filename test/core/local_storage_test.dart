import 'package:cadastral_plot/core/local_storage.dart';
import 'package:cadastral_plot/core/models.dart';
import 'package:cadastral_plot/core/storage/storage_backend.dart';
import 'package:flutter_test/flutter_test.dart';

class _MemoryBackend implements StorageBackend {
  String? contents;

  @override
  Future<String?> read() async => contents;

  @override
  Future<void> write(String value) async {
    contents = value;
  }
}

void main() {
  test('persists instances and plans across storage reloads', () async {
    final backend = _MemoryBackend();
    final storage = LocalStorage.withBackend(backend);
    final instance = WorkInstance(
      id: 'instance-1',
      name: 'Field work',
      createdAt: DateTime.utc(2026, 12, 9),
    );

    await storage.insertInstance(instance);
    await storage.upsertPlan(
      Plan(
        id: 'plan-1',
        instanceId: instance.id,
        name: 'North parcel',
        points: [
          SurveyPoint(id: 'point-1', name: 'A', e: 100, n: 200),
        ],
      ),
    );

    final reloaded = LocalStorage.withBackend(backend);
    final instances = await reloaded.listInstances();
    final plans = await reloaded.listPlans(instance.id);

    expect(instances.single.name, 'Field work');
    expect(plans.single.name, 'North parcel');
    expect(plans.single.points.single.e, 100);
  });

  test('deleting a plan removes it from local storage', () async {
    final storage = LocalStorage.withBackend(_MemoryBackend());
    await storage.upsertPlan(
      Plan(id: 'plan-1', instanceId: 'instance-1', name: 'North parcel'),
    );

    await storage.purgePlan('plan-1');

    expect(await storage.getPlan('plan-1'), isNull);
  });

  test('reads old data without settings and persists local settings', () async {
    final backend = _MemoryBackend()
      ..contents = '{"version":1,"instances":[],"plans":[]}';
    final storage = LocalStorage.withBackend(backend);

    expect(await storage.getSetting('location_consent'), isNull);

    await storage.setSetting('location_consent', 'granted-v1');

    final reloaded = LocalStorage.withBackend(backend);
    expect(await reloaded.getSetting('location_consent'), 'granted-v1');
  });
}
