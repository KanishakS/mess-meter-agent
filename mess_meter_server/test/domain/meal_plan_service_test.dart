import 'package:mess_meter_server/src/domain/anomaly_guard.dart';
import 'package:mess_meter_server/src/domain/leftover_learning.dart';
import 'package:mess_meter_server/src/domain/meal_plan_service.dart';
import 'package:mess_meter_server/src/domain/portion_policy.dart';
import 'package:test/test.dart';

void main() {
  const service = MealPlanService();
  const learning = LeftoverLearning();

  group('P0 deterministic integer-gram math', () {
    test('342 students produce exact integer grams and one-decimal kg labels', () {
      final plan = service.computePlan(
        mealType: 'dinner',
        baseExpected: 342,
        activeOptOuts: 0,
        baselineOptOuts: 14,
        silentNonResponderEstimate: 9,
        currentVersion: 0,
      );

      expect(plan.riceGrams, 42408);
      expect(plan.dalGrams, 18126);
      expect(plan.vegGrams, 24966);
      expect(PortionPolicy.kgLabel(plan.riceGrams), '42.4');
      expect(PortionPolicy.kgLabel(plan.dalGrams), '18.1');
      expect(PortionPolicy.kgLabel(plan.vegGrams), '25.0');
    });

    test('341 students produce 42,284 g = 42.3 kg rice', () {
      final plan = service.computePlan(
        mealType: 'dinner',
        baseExpected: 342,
        activeOptOuts: 1,
        baselineOptOuts: 14,
        silentNonResponderEstimate: 9,
        currentVersion: 1,
      );

      expect(plan.effectiveExpected, 341);
      expect(plan.riceGrams, 42284);
      expect(PortionPolicy.kgLabel(plan.riceGrams), '42.3');
    });

    test('zero students display 0.0 kg', () {
      final plan = service.computeWhatIf(
        mealType: 'dinner',
        students: 0,
        currentVersion: 0,
      );
      expect(plan.riceGrams, 0);
      expect(PortionPolicy.kgLabel(plan.riceGrams), '0.0');
    });

    test('what-if 200 and 450 students return 24.8 kg and 55.8 kg rice', () {
      final p200 = service.computeWhatIf(mealType: 'dinner', students: 200, currentVersion: 0);
      final p450 = service.computeWhatIf(mealType: 'dinner', students: 450, currentVersion: 0);
      expect(PortionPolicy.kgLabel(p200.riceGrams), '24.8');
      expect(PortionPolicy.kgLabel(p450.riceGrams), '55.8');
    });

    test('snacks computes chai ml and pakode g, never rice/dal/veg', () {
      final snacks = service.computeWhatIf(mealType: 'snacks', students: 210, currentVersion: 0);
      expect(snacks.riceGrams, 0);
      expect(snacks.dalGrams, 0);
      expect(snacks.vegGrams, 0);
      expect(snacks.chaiMl, 31500);
      expect(snacks.pakodeGrams, 13650);
    });
  });

  group('P2 agent core rules', () {
    test('15%+ opt-out spike triggers safety hold without reducing plan', () {
      final prevSafe = service.computePlan(
        mealType: 'dinner',
        baseExpected: 342,
        activeOptOuts: 1,
        baselineOptOuts: 14,
        silentNonResponderEstimate: 9,
        currentVersion: 1,
      );

      final spike = service.computePlan(
        mealType: 'dinner',
        baseExpected: 342,
        activeOptOuts: 36,
        baselineOptOuts: 14,
        silentNonResponderEstimate: 9,
        currentVersion: 1,
        previousSafePlan: prevSafe,
      );

      expect(spike.guardStatus, AnomalyGuard.statusReviewRequired);
      expect(spike.guardMessage, AnomalyGuard.safetyHoldMessage);
      expect(spike.effectiveExpected, prevSafe.effectiveExpected);
    });

    test('5 kg rice leftover suggests 119 g/student next day', () {
      final rec = learning.evaluate(
        dish: 'rice',
        leftoverGrams: 5000,
        currentPolicy: PortionPolicy.demoDefaults,
      );
      expect(rec.suggestedPortionGrams, 119);
      expect(rec.reason, 'Rice leftover exceeded 3 kg yesterday.');
    });

    test('3 kg or less leftover keeps portion unchanged', () {
      final rec = learning.evaluate(
        dish: 'rice',
        leftoverGrams: 3000,
        currentPolicy: PortionPolicy.demoDefaults,
      );
      expect(rec.suggestedPortionGrams, 124);
      expect(rec.changed, isFalse);
    });

    test('two-stage recommendation matches Pakka 320 / Top-up 360 and stays bounded', () {
      final plan = service.computeWhatIf(mealType: 'dinner', students: 342, currentVersion: 0);
      expect(plan.pakkaBatchStudents, 320);
      expect(plan.topUpBoundStudents, 360);

      final maxPlan = service.computeWhatIf(mealType: 'dinner', students: 450, currentVersion: 0);
      expect(maxPlan.topUpBoundStudents, lessThanOrEqualTo(450));
    });
  });

  group('P4 constrained voice intent parser', () {
    test('parses student count correction', () {
      final parsed = service.parseCorrectionTranscript('360 students honge');
      expect(parsed.isSupported, isTrue);
      expect(parsed.intent, 'student_count');
      expect(parsed.proposedValue, 360);
    });

    test('parses dish correction in integer grams', () {
      final parsed = service.parseCorrectionTranscript('chawal 40 kilo');
      expect(parsed.isSupported, isTrue);
      expect(parsed.intent, 'dish_correction');
      expect(parsed.targetDish, 'rice');
      expect(parsed.proposedValue, 40000);
    });

    test('rejects unsupported speech safely', () {
      final parsed = service.parseCorrectionTranscript('aaj mausam accha hai');
      expect(parsed.isSupported, isFalse);
      expect(parsed.intent, 'unsupported');
    });
  });
}
