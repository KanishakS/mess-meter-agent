import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mess_meter_flutter/app/app_controller.dart';
import 'package:mess_meter_flutter/data/local_mess_repository.dart';
import 'package:mess_meter_flutter/domain/meal_state.dart';
import 'package:mess_meter_flutter/domain/mess_math.dart';
import 'package:mess_meter_flutter/main.dart';

void main() {
  group('P0 math & labels', () {
    test('exact acceptance grams & one-decimal kg formatting', () {
      expect(MessMath.gramsFor(342, 124), 42408);
      expect(MessMath.gramsFor(342, 53), 18126);
      expect(MessMath.gramsFor(342, 73), 24966);
      expect(MessMath.kgLabel(42408), '42.4');
      expect(MessMath.kgLabel(42284), '42.3');
      expect(MessMath.kgLabel(0), '0.0');
    });
  });

  group('P1/P5 responsive & end-to-end flow at 360x640 textScale 1.3', () {
    testWidgets('Student opt-out updates Kitchen 342 -> 341 without overflow',
        (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final controller = AppController(repository: LocalMessRepository());
      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(1.3)),
          child: MessMeterApp(controller: controller),
        ),
      );
      await tester.pumpAndSettle();

      final openBtn = find.text('Open Workspace');
      await tester.ensureVisible(openBtn);
      await tester.pumpAndSettle();
      await tester.tap(openBtn);
      await tester.pumpAndSettle();

      final skipBtn = find.text("I Won't Eat Dinner");
      expect(skipBtn, findsOneWidget);
      await tester.ensureVisible(skipBtn);
      await tester.pumpAndSettle();
      await tester.tap(skipBtn);
      await tester.pumpAndSettle();

      // Switch to Kitchen and verify authoritative 341 & 42.3 kg
      controller.switchRole(UserRole.kitchen);
      await tester.pumpAndSettle();

      expect(find.text('341'), findsOneWidget);
      expect(find.text('42.3 kg'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
