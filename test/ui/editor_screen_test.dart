import 'package:cadastral_plot/core/models.dart';
import 'package:cadastral_plot/ui/editor_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('editor action bar fits without a vertical overflow',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: EditorScreen(
          plan: Plan(id: 'plan', instanceId: 'instance', name: 'Test'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Add'), findsOneWidget);
    expect(find.text('Export'), findsOneWidget);
  });
}
