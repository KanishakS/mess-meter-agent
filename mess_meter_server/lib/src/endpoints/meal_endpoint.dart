import 'package:serverpod/serverpod.dart';
import 'mess_store.dart';

/// Feature endpoint: authoritative meal snapshot & real-time stream.
class MealEndpoint extends Endpoint {
  final AuthoritativeMessStore _store = AuthoritativeMessStore.instance;

  Future<MealSnapshotDto> getTodayMeal(
    Session session, {
    int mealId = 104,
    int studentId = 1,
  }) async {
    return _store.buildSnapshot(mealId: mealId, studentId: studentId);
  }

  /// Preferred real-time sync channel. Client falls back to 1.5s polling if
  /// this stream disconnects.
  Stream<MealSnapshotDto> watchTodayMeal(
    Session session, {
    int mealId = 104,
    int studentId = 1,
  }) async* {
    yield _store.buildSnapshot(mealId: mealId, studentId: studentId);
    yield* _store.snapshotStream.where((s) => s.mealId == mealId);
  }
}
