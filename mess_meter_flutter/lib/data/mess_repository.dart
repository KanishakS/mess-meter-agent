import '../domain/meal_state.dart';

/// Unified repository contract so offline demo mode and Serverpod Cloud sync
/// share identical Flutter screens with zero widget changes.
abstract interface class MessRepository {
  Future<SessionUser> seededLogin({
    required UserRole role,
    required String pin,
  });

  Future<MealSnapshot> getTodayMeal({required int mealId, required int studentId});

  Stream<MealSnapshot> watchTodayMeal({required int mealId, required int studentId});

  Future<MealSnapshot> toggleOptOut({
    required int studentId,
    required int mealId,
    required String action,
    String? idempotencyKey,
  });

  Future<PrepSheet> getPrepSheet({required int mealId});

  Future<LearningRecommendation> recordLeftover({
    required int mealId,
    required String dish,
    required int leftoverGrams,
  });

  Future<WardenSummary> getWardenSummary({String range = '7d'});

  Future<PrepSheet> getWhatIf({required int mealId, required int students});

  Future<MealSnapshot> triggerAnomalyScenario({required int mealId});

  Future<VoiceSpeakResponse> speakPrepSheet({
    required int mealId,
    bool simulateFailure = false,
  });

  Future<VoiceProposal> transcribeCorrection({
    required int mealId,
    required String transcriptInput,
  });

  Future<MealSnapshot> confirmCorrection({required String proposalId});

  Future<MealSnapshot> resetDemo();
}
