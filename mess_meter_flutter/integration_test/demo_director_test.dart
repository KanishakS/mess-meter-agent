import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:mess_meter_flutter/app/app_controller.dart';
import 'package:mess_meter_flutter/data/local_mess_repository.dart';
import 'package:mess_meter_flutter/demo/demo_director.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Full P5 Demo Director sequence passes cleanly', (tester) async {
    final controller = AppController(repository: LocalMessRepository());
    final director = DemoDirector(controller);

    await director.runStep(1);
    expect(controller.snapshot?.prepSheet.effectiveExpected, 342);

    await director.runStep(2);
    expect(controller.snapshot?.prepSheet.effectiveExpected, 341);
    expect(controller.snapshot?.prepSheet.riceGrams, 42284);

    await director.runStep(3);
    expect(controller.lastVoiceSpeak?.text, isNotEmpty);

    await director.runStep(4);
    expect(controller.pendingProposal?.proposedValue, 360);

    await director.runStep(5);
    expect(controller.snapshot?.prepSheet.effectiveExpected, 360);

    await director.runStep(6);
    expect(controller.snapshot?.prepSheet.isSafetyHold, isTrue);

    await director.runStep(7);
    expect(controller.lastLeftoverRec?.suggestedPortionGrams, 119);

    await director.runStep(8);
    expect(controller.wardenSummary, isNotNull);
  });
}
