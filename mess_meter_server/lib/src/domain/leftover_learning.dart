import 'portion_policy.dart';

/// Deterministic leftover-learning rule engine (NO LLM numbers).
///
/// Initial rule:
///   if rice leftover > 3,000 g:
///     next suggested rice portion = max(current portion - 5 g, 80 g)
///     reason = "Rice leftover exceeded 3 kg yesterday."
///   if dish leftover <= 3,000 g:
///     keep portion unchanged
class LeftoverLearning {
  const LeftoverLearning({
    this.leftoverThresholdGrams = 3000,
    this.reductionStepGrams = 5,
  });

  final int leftoverThresholdGrams;
  final int reductionStepGrams;

  LeftoverRecommendationResult evaluate({
    required String dish,
    required int leftoverGrams,
    required PortionPolicy currentPolicy,
  }) {
    final normalizedDish = dish.trim().toLowerCase();
    final safeLeftover = leftoverGrams < 0 ? 0 : leftoverGrams;

    final int currentPortion;
    final int minPortion;
    final String displayDish;
    switch (normalizedDish) {
      case 'rice':
      case 'chawal':
        currentPortion = currentPolicy.riceGramsPerStudent;
        minPortion = currentPolicy.minRiceGramsPerStudent;
        displayDish = 'Rice';
      case 'dal':
        currentPortion = currentPolicy.dalGramsPerStudent;
        minPortion = currentPolicy.minDalGramsPerStudent;
        displayDish = 'Dal';
      case 'veg':
      case 'sabzi':
        currentPortion = currentPolicy.vegGramsPerStudent;
        minPortion = currentPolicy.minVegGramsPerStudent;
        displayDish = 'Veg';
      default:
        currentPortion = currentPolicy.pakodeGramsPerStudent;
        minPortion = 40;
        displayDish = dish.trim().isEmpty ? 'Dish' : dish.trim();
    }

    if (safeLeftover > leftoverThresholdGrams) {
      final reduced = currentPortion - reductionStepGrams;
      final nextPortion = reduced < minPortion ? minPortion : reduced;
      return LeftoverRecommendationResult(
        dish: normalizedDish == 'chawal' ? 'rice' : normalizedDish,
        displayDish: displayDish,
        leftoverGrams: safeLeftover,
        previousPortionGrams: currentPortion,
        suggestedPortionGrams: nextPortion,
        changed: nextPortion != currentPortion,
        reason: '$displayDish leftover exceeded 3 kg yesterday.',
      );
    }

    return LeftoverRecommendationResult(
      dish: normalizedDish == 'chawal' ? 'rice' : normalizedDish,
      displayDish: displayDish,
      leftoverGrams: safeLeftover,
      previousPortionGrams: currentPortion,
      suggestedPortionGrams: currentPortion,
      changed: false,
      reason: '$displayDish leftover stayed within the 3 kg threshold. Keeping portion unchanged.',
    );
  }
}

class LeftoverRecommendationResult {
  const LeftoverRecommendationResult({
    required this.dish,
    required this.displayDish,
    required this.leftoverGrams,
    required this.previousPortionGrams,
    required this.suggestedPortionGrams,
    required this.changed,
    required this.reason,
  });

  final String dish;
  final String displayDish;
  final int leftoverGrams;
  final int previousPortionGrams;
  final int suggestedPortionGrams;
  final bool changed;
  final String reason;
}
