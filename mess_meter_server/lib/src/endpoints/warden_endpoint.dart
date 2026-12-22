import 'package:serverpod/serverpod.dart';
import '../seed/demo_seed.dart';
import 'mess_store.dart';

/// Feature endpoint: warden analytics, safety-hold alerts, and what-if prep.
class WardenEndpoint extends Endpoint {
  final AuthoritativeMessStore _store = AuthoritativeMessStore.instance;

  Future<Map<String, Object>> getSummary(
    Session session, {
    String range = '7d',
  }) async {
    final snapshot = _store.buildSnapshot();
    final rows = DemoSeed.sevenDaySummaryGrams(DateTime.now());
    final totalSavedGrams =
        rows.fold<int>(0, (sum, r) => sum + (r['savedGrams']! as int));
    final totalWastedGrams =
        rows.fold<int>(0, (sum, r) => sum + (r['wastedGrams']! as int));
    final totalLeftoverGrams =
        rows.fold<int>(0, (sum, r) => sum + (r['leftoverGrams']! as int));

    return <String, Object>{
      'range': range,
      'isDemo': true,
      'totalSavedGrams': totalSavedGrams,
      'totalWastedGrams': totalWastedGrams,
      'totalLeftoverGrams': totalLeftoverGrams,
      'sevenDayRows': rows,
      'alerts': snapshot.alerts,
      'leftoverHistory': _store.leftOverHistory,
      'predictedExpectedDemoLogic': snapshot.predictedExpectedDemoLogic,
    };
  }

  Future<PrepSheetDto> getWhatIf(
    Session session,
    int mealId,
    int students,
  ) async {
    return _store.computeWhatIf(mealId: mealId, students: students);
  }

  Future<MealSnapshotDto> triggerAnomalyDemo(Session session, int mealId) async {
    return _store.triggerAnomalyDemo(mealId: mealId);
  }
}
