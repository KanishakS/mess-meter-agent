import '../domain/meal_state.dart';

/// Stores the last-known authoritative snapshot and queued safe local actions
/// for airplane / offline mode.
class OfflineCache {
  MealSnapshot? _lastSnapshot;
  final List<PendingOptOutAction> _pendingActions = <PendingOptOutAction>[];

  MealSnapshot? get lastSnapshot => _lastSnapshot;

  List<PendingOptOutAction> get pendingActions =>
      List<PendingOptOutAction>.unmodifiable(_pendingActions);

  void saveSnapshot(MealSnapshot snapshot) {
    _lastSnapshot = snapshot;
  }

  void enqueue(PendingOptOutAction action) {
    _pendingActions.add(action);
  }

  List<PendingOptOutAction> drainQueue() {
    final copy = List<PendingOptOutAction>.from(_pendingActions);
    _pendingActions.clear();
    return copy;
  }

  void clear() {
    _lastSnapshot = null;
    _pendingActions.clear();
  }
}

class PendingOptOutAction {
  const PendingOptOutAction({
    required this.studentId,
    required this.mealId,
    required this.action,
    required this.idempotencyKey,
    required this.queuedAt,
  });

  final int studentId;
  final int mealId;
  final String action;
  final String idempotencyKey;
  final DateTime queuedAt;
}
