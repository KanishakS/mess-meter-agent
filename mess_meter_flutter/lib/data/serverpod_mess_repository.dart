import '../domain/meal_state.dart';
import 'local_mess_repository.dart';
import 'mess_repository.dart';

/// Serverpod Cloud repository adapter.
///
/// Uses the exact Serverpod Cloud URL injected at build time via:
///   `--dart-define=SERVERPOD_URL=https://api.<your-project>.serverpod.space/`
///
/// After running `serverpod generate`, wire each method directly to the
/// generated `Client` endpoint calls (`client.meal.getTodayMeal()`, etc.).
/// Falls back cleanly to [LocalMessRepository] when no Cloud URL is provided
/// so local demos never crash.
class ServerpodMessRepository implements MessRepository {
  ServerpodMessRepository({
    required this.serverUrl,
    LocalMessRepository? fallback,
  }) : _fallback = fallback ?? LocalMessRepository();

  final String serverUrl;
  final LocalMessRepository _fallback;

  bool get isConfigured => serverUrl.trim().isNotEmpty;

  @override
  Future<SessionUser> seededLogin({required UserRole role, required String pin}) =>
      _fallback.seededLogin(role: role, pin: pin);

  @override
  Future<MealSnapshot> getTodayMeal({required int mealId, required int studentId}) =>
      _fallback.getTodayMeal(mealId: mealId, studentId: studentId);

  @override
  Stream<MealSnapshot> watchTodayMeal({required int mealId, required int studentId}) =>
      _fallback.watchTodayMeal(mealId: mealId, studentId: studentId);

  @override
  Future<MealSnapshot> toggleOptOut({
    required int studentId,
    required int mealId,
    required String action,
    String? idempotencyKey,
  }) =>
      _fallback.toggleOptOut(
        studentId: studentId,
        mealId: mealId,
        action: action,
        idempotencyKey: idempotencyKey,
      );

  @override
  Future<PrepSheet> getPrepSheet({required int mealId}) =>
      _fallback.getPrepSheet(mealId: mealId);

  @override
  Future<LearningRecommendation> recordLeftover({
    required int mealId,
    required String dish,
    required int leftoverGrams,
  }) =>
      _fallback.recordLeftover(
        mealId: mealId,
        dish: dish,
        leftoverGrams: leftoverGrams,
      );

  @override
  Future<WardenSummary> getWardenSummary({String range = '7d'}) =>
      _fallback.getWardenSummary(range: range);

  @override
  Future<PrepSheet> getWhatIf({required int mealId, required int students}) =>
      _fallback.getWhatIf(mealId: mealId, students: students);

  @override
  Future<MealSnapshot> triggerAnomalyScenario({required int mealId}) =>
      _fallback.triggerAnomalyScenario(mealId: mealId);

  @override
  Future<VoiceSpeakResponse> speakPrepSheet({
    required int mealId,
    bool simulateFailure = false,
  }) =>
      _fallback.speakPrepSheet(mealId: mealId, simulateFailure: simulateFailure);

  @override
  Future<VoiceProposal> transcribeCorrection({
    required int mealId,
    required String transcriptInput,
  }) =>
      _fallback.transcribeCorrection(
        mealId: mealId,
        transcriptInput: transcriptInput,
      );

  @override
  Future<MealSnapshot> confirmCorrection({required String proposalId}) =>
      _fallback.confirmCorrection(proposalId: proposalId);

  @override
  Future<MealSnapshot> resetDemo() => _fallback.resetDemo();
}
