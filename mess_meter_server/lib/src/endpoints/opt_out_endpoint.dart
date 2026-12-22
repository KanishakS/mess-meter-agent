import 'package:serverpod/serverpod.dart';
import 'mess_store.dart';

/// Feature endpoint: transactional opt-out / undo.
///
/// SECURITY RULE: NEVER accept client-provided `totalExpected`, `optOutCount`,
/// or gram totals. Server recomputes every value authoritatively.
class OptOutEndpoint extends Endpoint {
  final AuthoritativeMessStore _store = AuthoritativeMessStore.instance;

  Future<MealSnapshotDto> toggle(
    Session session,
    int studentId,
    int mealId,
    String action, {
    String? idempotencyKey,
  }) async {
    return _store.toggleOptOut(
      studentId: studentId,
      mealId: mealId,
      action: action,
      idempotencyKey: idempotencyKey,
    );
  }
}
