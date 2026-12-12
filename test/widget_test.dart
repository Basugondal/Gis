import 'package:cadastral_plot/core/controller.dart';
import 'package:cadastral_plot/core/local_storage.dart';
import 'package:cadastral_plot/core/storage/storage_backend.dart';
import 'package:cadastral_plot/ui/home_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

class _MemoryStorage implements StorageBackend {
  String? contents;

  @override
  Future<String?> read() async => contents;

  @override
  Future<void> write(String value) async {
    contents = value;
  }
}

void main() {
  testWidgets('landing dashboard introduces the map survey workflow',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = AppController(
      storage: LocalStorage.withBackend(_MemoryStorage()),
    );
    await controller.init();

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: controller,
        child: const MaterialApp(home: HomeScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('TERRAPLOT'), findsOneWidget);
    expect(find.text('Start a map survey'), findsOneWidget);
    expect(find.text('Recent surveys'), findsOneWidget);
    expect(find.text('A fresh plot starts with one tap'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
