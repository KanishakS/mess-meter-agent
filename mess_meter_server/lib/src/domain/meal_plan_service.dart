import 'anomaly_guard.dart';
import 'portion_policy.dart';

/// Pure deterministic meal-plan calculation engine shared by endpoints & tests.
///
/// Guarantees:
/// - All weights are integer grams (chai volume is integer ml).
/// - Client-supplied totals or grams are NEVER accepted.
/// - Anomaly spikes trigger safety hold and keep [previousSafePlan] intact.
/// - Silent non-responder prediction is explicitly separated and DEMO LOGIC.
class MealPlanService {
  const MealPlanService({
    this.policy = PortionPolicy.demoDefaults,
    this.anomalyGuard = const AnomalyGuard(),
  });

  final PortionPolicy policy;
  final AnomalyGuard anomalyGuard;

  ComputedMealPlan computePlan({
    required String mealType,
    required int baseExpected,
    required int activeOptOuts,
    required int baselineOptOuts,
    required int silentNonResponderEstimate,
    required int currentVersion,
    ComputedMealPlan? previousSafePlan,
    PortionPolicy? overridePolicy,
  }) {
    final activePolicy = overridePolicy ?? policy;
    final normalizedType = mealType.trim().toLowerCase();
    final safeBase = baseExpected < 0 ? 0 : baseExpected;
    final safeOptOuts = activeOptOuts < 0 ? 0 : activeOptOuts;
    final rawEffective = safeBase - safeOptOuts;
    final candidateExpected = rawEffective < 0 ? 0 : rawEffective;

    final anomaly = anomalyGuard.evaluate(
      baselineOptOuts: baselineOptOuts,
      observedOptOuts: safeOptOuts,
    );

    // Safety hold: do NOT auto-reduce kitchen quantities when spike > 15%.
    final effectiveExpected = (anomaly.shouldHoldPreviousPlan &&
            previousSafePlan != null &&
            candidateExpected < previousSafePlan.effectiveExpected)
        ? previousSafePlan.effectiveExpected
        : candidateExpected;

    final isSnacks = normalizedType == 'snacks';
    final riceGrams =
        isSnacks ? 0 : PortionPolicy.gramsFor(effectiveExpected, activePolicy.riceGramsPerStudent);
    final dalGrams =
        isSnacks ? 0 : PortionPolicy.gramsFor(effectiveExpected, activePolicy.dalGramsPerStudent);
    final vegGrams =
        isSnacks ? 0 : PortionPolicy.gramsFor(effectiveExpected, activePolicy.vegGramsPerStudent);
    final chaiMl =
        isSnacks ? PortionPolicy.gramsFor(effectiveExpected, activePolicy.chaiMlPerStudent) : 0;
    final pakodeGrams = isSnacks
        ? PortionPolicy.gramsFor(effectiveExpected, activePolicy.pakodeGramsPerStudent)
        : 0;

    final rawPredicted = effectiveExpected - silentNonResponderEstimate;
    final predictedExpected = rawPredicted < 0 ? 0 : rawPredicted;
    final twoStage = activePolicy.twoStageFor(effectiveExpected);

    return ComputedMealPlan(
      mealType: normalizedType,
      planVersion: currentVersion + 1,
      baseExpected: safeBase,
      effectiveExpected: effectiveExpected,
      candidateExpected: candidateExpected,
      activeOptOutCount: safeOptOuts,
      silentNonResponderEstimate: silentNonResponderEstimate,
      predictedExpected: predictedExpected,
      riceGrams: riceGrams,
      dalGrams: dalGrams,
      vegGrams: vegGrams,
      chaiMl: chaiMl,
      pakodeGrams: pakodeGrams,
      ricePerStudentGrams: activePolicy.riceGramsPerStudent,
      dalPerStudentGrams: activePolicy.dalGramsPerStudent,
      vegPerStudentGrams: activePolicy.vegGramsPerStudent,
      pakkaBatchStudents: twoStage.pakkaBatchStudents,
      topUpBoundStudents: twoStage.topUpBoundStudents,
      guardStatus: anomaly.guardStatus,
      guardMessage: anomaly.message,
      baselineOptOuts: baselineOptOuts,
      spikePercent: anomaly.spikePercent,
    );
  }

  /// Generates the deterministic Hindi TTS script spoken by "Sunao".
  /// Never delegates numbers to an LLM.
  String buildHindiPrepSentence(ComputedMealPlan plan) {
    final timeWord = switch (plan.mealType) {
      'breakfast' => 'subah',
      'lunch' => 'dopahar',
      'snacks' => 'shaam',
      _ => 'raat',
    };

    if (plan.mealType == 'snacks') {
      final chaiL = PortionPolicy.litresLabel(plan.chaiMl);
      final pakodeKg = PortionPolicy.kgLabel(plan.pakodeGrams);
      return 'Aaj $timeWord ${plan.effectiveExpected} students ke liye '
          '$chaiL litre chai aur $pakodeKg kilo pakode taiyaar karne hain.';
    }

    final riceKg = PortionPolicy.kgLabel(plan.riceGrams);
    final dalKg = PortionPolicy.kgLabel(plan.dalGrams);
    final vegKg = PortionPolicy.kgLabel(plan.vegGrams);
    return 'Aaj $timeWord ${plan.effectiveExpected} students ke liye '
        '$riceKg kilo chawal, $dalKg kilo dal aur $vegKg kilo sabzi taiyaar karni hai.';
  }

  /// Validates a what-if simulation without mutating stored state.
  ComputedMealPlan computeWhatIf({
    required String mealType,
    required int students,
    required int currentVersion,
    PortionPolicy? overridePolicy,
  }) {
    final safeStudents = students < 0 ? 0 : students;
    return computePlan(
      mealType: mealType,
      baseExpected: safeStudents,
      activeOptOuts: 0,
      baselineOptOuts: 0,
      silentNonResponderEstimate: 0,
      currentVersion: currentVersion,
      overridePolicy: overridePolicy,
    );
  }

  /// Constrained regex/keyword parser for server-side voice correction STT.
  /// Rejects unsupported sentences without crashing or inventing numbers.
  ParsedVoiceCorrection parseCorrectionTranscript(String rawTranscript) {
    final text = rawTranscript.trim().toLowerCase();
    if (text.isEmpty) {
      return const ParsedVoiceCorrection.unsupported(
        transcript: '',
        retryPrompt: 'No speech detected. Try saying "360 students honge" or "chawal 40 kilo".',
      );
    }

    // 1) Student count pattern: "360 students honge", "360 student", "360 log"
    final studentMatch =
        RegExp(r'\b(\d{2,4})\s*(?:students?|log|bacche|bachche|plates?)\b').firstMatch(text);
    if (studentMatch != null) {
      final value = int.tryParse(studentMatch.group(1)!);
      if (value != null && value >= 10 && value <= 2000) {
        return ParsedVoiceCorrection(
          transcript: rawTranscript.trim(),
          intent: 'student_count',
          targetDish: null,
          proposedValue: value,
          summary: '$value students',
          isSupported: true,
        );
      }
    }

    // 2) Dish correction pattern: "chawal 40 kilo", "dal 18 kilo", "sabzi 25 kg"
    final dishMatch = RegExp(
      r'\b(chawal|rice|dal|sabzi|veg)\s*(?:ko)?\s*(\d{1,3})\s*(?:kilo|kg)\b',
    ).firstMatch(text);
    if (dishMatch != null) {
      final rawDish = dishMatch.group(1)!;
      final kg = int.tryParse(dishMatch.group(2)!);
      if (kg != null && kg >= 1 && kg <= 500) {
        final normalizedDish = switch (rawDish) {
          'chawal' || 'rice' => 'rice',
          'dal' => 'dal',
          _ => 'veg',
        };
        return ParsedVoiceCorrection(
          transcript: rawTranscript.trim(),
          intent: 'dish_correction',
          targetDish: normalizedDish,
          proposedValue: kg * 1000, // strictly integer grams!
          summary: '$normalizedDish ${PortionPolicy.kgLabel(kg * 1000)} kg',
          isSupported: true,
        );
      }
    }

    return ParsedVoiceCorrection.unsupported(
      transcript: rawTranscript.trim(),
      retryPrompt:
          'Could not understand "$rawTranscript". Say "360 students honge" or "chawal 40 kilo".',
    );
  }
}

class ComputedMealPlan {
  const ComputedMealPlan({
    required this.mealType,
    required this.planVersion,
    required this.baseExpected,
    required this.effectiveExpected,
    required this.candidateExpected,
    required this.activeOptOutCount,
    required this.silentNonResponderEstimate,
    required this.predictedExpected,
    required this.riceGrams,
    required this.dalGrams,
    required this.vegGrams,
    required this.chaiMl,
    required this.pakodeGrams,
    required this.ricePerStudentGrams,
    required this.dalPerStudentGrams,
    required this.vegPerStudentGrams,
    required this.pakkaBatchStudents,
    required this.topUpBoundStudents,
    required this.guardStatus,
    required this.guardMessage,
    required this.baselineOptOuts,
    required this.spikePercent,
  });

  final String mealType;
  final int planVersion;
  final int baseExpected;
  final int effectiveExpected;
  final int candidateExpected;
  final int activeOptOutCount;
  final int silentNonResponderEstimate;
  final int predictedExpected;
  final int riceGrams;
  final int dalGrams;
  final int vegGrams;
  final int chaiMl;
  final int pakodeGrams;
  final int ricePerStudentGrams;
  final int dalPerStudentGrams;
  final int vegPerStudentGrams;
  final int pakkaBatchStudents;
  final int topUpBoundStudents;
  final String guardStatus;
  final String? guardMessage;
  final int baselineOptOuts;
  final int spikePercent;

  bool get isSafetyHold => guardStatus == AnomalyGuard.statusReviewRequired;
}

class ParsedVoiceCorrection {
  const ParsedVoiceCorrection({
    required this.transcript,
    required this.intent,
    required this.targetDish,
    required this.proposedValue,
    required this.summary,
    required this.isSupported,
    this.retryPrompt,
  });

  const ParsedVoiceCorrection.unsupported({
    required this.transcript,
    required this.retryPrompt,
  })  : intent = 'unsupported',
        targetDish = null,
        proposedValue = 0,
        summary = '',
        isSupported = false;

  final String transcript;
  final String intent;
  final String? targetDish;
  final int proposedValue;
  final String summary;
  final bool isSupported;
  final String? retryPrompt;
}
