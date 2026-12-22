import 'package:serverpod/serverpod.dart';
import '../domain/leftover_learning.dart';
import 'mess_store.dart';

/// Feature endpoint: kitchen prep sheet & deterministic leftover recording.
class KitchenEndpoint extends Endpoint {
  final AuthoritativeMessStore _store = AuthoritativeMessStore.instance;

  Future<PrepSheetDto> getPrepSheet(Session session, int mealId) async {
    return _store.getPrepSheet(mealId);
  }

  Future<LeftoverRecommendationResult> recordLeftover(
    Session session, {
    required int mealId,
    required String dish,
    required int leftoverGrams,
  }) async {
    return _store.recordLeftover(
      mealId: mealId,
      dish: dish,
      leftoverGrams: leftoverGrams,
    );
  }
}
