import 'dart:async';
import '../domain/anomaly_guard.dart';
import '../domain/leftover_learning.dart';
import '../domain/meal_plan_service.dart';
import '../domain/portion_policy.dart';
import '../seed/demo_seed.dart';

/// Shared DTO types returned by Serverpod endpoints.
/// After running `serverpod generate`, replace with generated protocol classes
/// if you migrate these payloads into `.spy.yaml` files.
class SessionUserDto {
  const SessionUserDto({
    required this.id,
    required this.name,
    required this.rollNo,
    required this.hostelBlock,
    required this.role,
    required this.mealCredits,
    required this.isDemo,
  });

  final int id;
  final String name;
  final String rollNo;
  final String hostelBlock;
  final String role;
  final int mealCredits;
  final bool isDemo;
}

class PrepSheetDto {
  const PrepSheetDto({
    required this.mealId,
    required this.mealType,
    required this.menuName,
    required this.planVersion,
    required this.effectiveExpected,
    required this.activeOptOuts,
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
    required this.spokenHindiLine,
    required this.isSnacks,
  });

  final int mealId;
  final String mealType;
  final String menuName;
  final int planVersion;
  final int effectiveExpected;
  final int activeOptOuts;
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
  final String spokenHindiLine;
  final bool isSnacks;
}

class MealSnapshotDto {
  const MealSnapshotDto({
    required this.dateKey,
    required this.mealId,
    required this.mealType,
    required this.menuName,
    required this.cutoffAtIso,
    required this.studentOptedOut,
    required this.prepSheet,
    required this.predictedExpectedDemoLogic,
    required this.silentNonResponderEstimate,
    required this.alerts,
    required this.activityFeed,
    required this.isDemo,
    required this.syncedAtIso,
  });

  final String dateKey;
  final int mealId;
  final String mealType;
  final String menuName;
  final String cutoffAtIso;
  final bool studentOptedOut;
  final PrepSheetDto prepSheet;
  final int predictedExpectedDemoLogic;
  final int silentNonResponderEstimate;
  final List<Map<String, Object>> alerts;
  final List<Map<String, Object>> activityFeed;
  final bool isDemo;
  final String syncedAtIso;
}

class VoiceProposalDto {
  const VoiceProposalDto({
    required this.proposalId,
    required this.mealId,
    required this.transcript,
    required this.parsedIntent,
    required this.targetDish,
    required this.proposedValue,
    required this.displaySummary,
    required this.status,
    required this.errorMessage,
  });

  final String proposalId;
  final int mealId;
  final String transcript;
  final String parsedIntent;
  final String? targetDish;
  final int proposedValue;
  final String displaySummary;
  final String status;
  final String? errorMessage;
}

/// Authoritative in-process coordinator mirroring the PostgreSQL transaction
/// rules defined in the architecture specification.
///
/// NOTE: On Serverpod Cloud with PostgreSQL running, swap the backing maps with
/// `session.db.transaction(...)` queries using the generated `.spy.yaml` tables
/// and partial unique index `WHERE "undoneAt" IS NULL`.
class AuthoritativeMessStore {
  AuthoritativeMessStore._() {
    resetToDemo(DateTime.now());
  }

  static final AuthoritativeMessStore instance = AuthoritativeMessStore._();

  final MealPlanService planService = const MealPlanService();
  final LeftoverLearning leftoverLearning = const LeftoverLearning();

  final StreamController<MealSnapshotDto> _snapshotController =
      StreamController<MealSnapshotDto>.broadcast();

  Stream<MealSnapshotDto> get snapshotStream => _snapshotController.stream;

  late Map<int, Map<String, Object>> _meals;
  late Map<int, ComputedMealPlan> _plans;
  late Map<int, PortionPolicy> _policies;
  late Set<String> _activeOptOuts; // "<studentId>:<mealId>"
  late Set<String> _processedIdempotencyKeys;
  late Map<String, VoiceProposalDto> _proposals;
  late Set<String> _confirmedProposalIds;
  late List<Map<String, Object>> _alerts;
  late List<Map<String, Object>> _activities;
  late List<Map<String, Object>> _leftovers;

  void resetToDemo(DateTime now) {
    _meals = <int, Map<String, Object>>{};
    _plans = <int, ComputedMealPlan>{};
    _policies = <int, PortionPolicy>{};
    _activeOptOuts = <String>{};
    _processedIdempotencyKeys = <String>{};
    _proposals = <String, VoiceProposalDto>{};
    _confirmedProposalIds = <String>{};
    _alerts = <Map<String, Object>>[];
    _activities = <Map<String, Object>>[];
    _leftovers = <Map<String, Object>>[];

    for (final meal in DemoSeed.mealsForDate(now)) {
      final mealId = meal['id']! as int;
      final mealType = meal['type']! as String;
      final baseExpected = meal['baseExpected']! as int;
      _meals[mealId] = Map<String, Object>.from(meal);
      _policies[mealId] = PortionPolicy.demoDefaults;
      _plans[mealId] = planService.computePlan(
        mealType: mealType,
        baseExpected: baseExpected,
        activeOptOuts: 0,
        baselineOptOuts: PortionPolicy.demoSevenDayBaselineOptOuts[mealType] ?? 14,
        silentNonResponderEstimate:
            PortionPolicy.demoSilentNonResponderEstimate[mealType] ?? 8,
        currentVersion: 0,
      );
    }

    _activities.add(<String, Object>{
      'mealId': 104,
      'eventType': 'seed',
      'actorRole': 'system',
      'message': 'Demo dinner plan initialized for 342 students (DEMO DATA).',
      'deltaCount': 0,
      'createdAt': now.toIso8601String(),
    });
  }

  MealSnapshotDto buildSnapshot({
    int mealId = 104,
    int studentId = 1,
  }) {
    final meal = _meals[mealId] ?? _meals[104]!;
    final resolvedId = meal['id']! as int;
    final plan = _plans[resolvedId]!;
    final prepSheet = _toPrepSheet(resolvedId, meal, plan);

    return MealSnapshotDto(
      dateKey: meal['dateKey']! as String,
      mealId: resolvedId,
      mealType: meal['type']! as String,
      menuName: meal['menuName']! as String,
      cutoffAtIso: meal['cutoffAt']! as String,
      studentOptedOut: _activeOptOuts.contains('$studentId:$resolvedId'),
      prepSheet: prepSheet,
      predictedExpectedDemoLogic: plan.predictedExpected,
      silentNonResponderEstimate: plan.silentNonResponderEstimate,
      alerts: List<Map<String, Object>>.unmodifiable(_alerts),
      activityFeed: List<Map<String, Object>>.unmodifiable(_activities),
      isDemo: true,
      syncedAtIso: DateTime.now().toIso8601String(),
    );
  }

  PrepSheetDto getPrepSheet(int mealId) {
    final meal = _meals[mealId] ?? _meals[104]!;
    final resolvedId = meal['id']! as int;
    final plan = _plans[resolvedId]!;
    return _toPrepSheet(resolvedId, meal, plan);
  }

  MealSnapshotDto toggleOptOut({
    required int studentId,
    required int mealId,
    required String action,
    String? idempotencyKey,
    DateTime? nowOverride,
  }) {
    final meal = _meals[mealId];
    if (meal == null) {
      throw ArgumentError('Unknown mealId: $mealId');
    }

    final now = nowOverride ?? DateTime.now();
    final cutoff = DateTime.parse(meal['cutoffAt']! as String);
    if (now.isAfter(cutoff)) {
      throw StateError('Cutoff passed. Opt-out and undo are locked for this meal.');
    }

    if (idempotencyKey != null && _processedIdempotencyKeys.contains(idempotencyKey)) {
      return buildSnapshot(mealId: mealId, studentId: studentId);
    }

    final rowKey = '$studentId:$mealId';
    final mealType = meal['type']! as String;
    final baseExpected = meal['baseExpected']! as int;
    final currentPlan = _plans[mealId]!;
    final normalizedAction = action.trim().toLowerCase();

    var changed = false;
    var delta = 0;
    if (normalizedAction == 'opt_out' || normalizedAction == 'skip') {
      if (_activeOptOuts.add(rowKey)) {
        changed = true;
        delta = -1;
      }
    } else if (normalizedAction == 'undo' || normalizedAction == 'eat') {
      if (_activeOptOuts.remove(rowKey)) {
        changed = true;
        delta = 1;
      }
    } else {
      throw ArgumentError('Unsupported opt-out action: $action');
    }

    if (idempotencyKey != null) {
      _processedIdempotencyKeys.add(idempotencyKey);
    }

    if (changed) {
      final activeCount = _activeOptOuts.where((k) => k.endsWith(':$mealId')).length;
      final updated = planService.computePlan(
        mealType: mealType,
        baseExpected: baseExpected,
        activeOptOuts: activeCount,
        baselineOptOuts: PortionPolicy.demoSevenDayBaselineOptOuts[mealType] ?? 14,
        silentNonResponderEstimate:
            PortionPolicy.demoSilentNonResponderEstimate[mealType] ?? 8,
        currentVersion: currentPlan.planVersion,
        previousSafePlan: currentPlan,
        overridePolicy: _policies[mealId],
      );
      _plans[mealId] = updated;

      if (updated.isSafetyHold) {
        _alerts.insert(0, <String, Object>{
          'mealId': mealId,
          'type': 'opt_out_spike',
          'severity': 'warning',
          'message': AnomalyGuard.safetyHoldMessage,
          'status': 'review_required',
          'baselineOptOuts': updated.baselineOptOuts,
          'observedOptOuts': updated.activeOptOutCount,
          'spikePercent': updated.spikePercent,
          'createdAt': now.toIso8601String(),
        });
      }

      _activities.insert(0, <String, Object>{
        'mealId': mealId,
        'eventType': delta < 0 ? 'opt_out' : 'undo_opt_out',
        'actorRole': 'student',
        'message': delta < 0
            ? 'Student opted out of $mealType. Kitchen plan updated to ${updated.effectiveExpected}.'
            : 'Student undid $mealType opt-out. Kitchen plan updated to ${updated.effectiveExpected}.',
        'deltaCount': delta,
        'createdAt': now.toIso8601String(),
      });
    }

    final snapshot = buildSnapshot(mealId: mealId, studentId: studentId);
    _snapshotController.add(snapshot);
    return snapshot;
  }

  MealSnapshotDto triggerAnomalyDemo({required int mealId}) {
    final meal = _meals[mealId] ?? _meals[104]!;
    final resolvedId = meal['id']! as int;
    final mealType = meal['type']! as String;
    final currentPlan = _plans[resolvedId]!;
    final baseline = PortionPolicy.demoSevenDayBaselineOptOuts[mealType] ?? 14;
    final spikeCount = baseline + 22; // Well over 15% threshold

    final heldPlan = planService.computePlan(
      mealType: mealType,
      baseExpected: meal['baseExpected']! as int,
      activeOptOuts: spikeCount,
      baselineOptOuts: baseline,
      silentNonResponderEstimate:
          PortionPolicy.demoSilentNonResponderEstimate[mealType] ?? 8,
      currentVersion: currentPlan.planVersion,
      previousSafePlan: currentPlan,
      overridePolicy: _policies[resolvedId],
    );
    _plans[resolvedId] = heldPlan;

    _alerts.insert(0, <String, Object>{
      'mealId': resolvedId,
      'type': 'opt_out_spike',
      'severity': 'warning',
      'message': AnomalyGuard.safetyHoldMessage,
      'status': 'review_required',
      'baselineOptOuts': baseline,
      'observedOptOuts': spikeCount,
      'spikePercent': heldPlan.spikePercent,
      'createdAt': DateTime.now().toIso8601String(),
    });

    _activities.insert(0, <String, Object>{
      'mealId': resolvedId,
      'eventType': 'anomaly_hold',
      'actorRole': 'agent',
      'message': AnomalyGuard.safetyHoldMessage,
      'deltaCount': 0,
      'createdAt': DateTime.now().toIso8601String(),
    });

    final snapshot = buildSnapshot(mealId: resolvedId);
    _snapshotController.add(snapshot);
    return snapshot;
  }

  VoiceProposalDto createVoiceProposal({
    required int mealId,
    required String transcript,
  }) {
    final parsed = planService.parseCorrectionTranscript(transcript);
    final proposalId = 'vp-${DateTime.now().microsecondsSinceEpoch}';
    if (!parsed.isSupported) {
      return VoiceProposalDto(
        proposalId: proposalId,
        mealId: mealId,
        transcript: parsed.transcript,
        parsedIntent: 'unsupported',
        targetDish: null,
        proposedValue: 0,
        displaySummary: '',
        status: 'rejected',
        errorMessage: parsed.retryPrompt,
      );
    }

    final proposal = VoiceProposalDto(
      proposalId: proposalId,
      mealId: mealId,
      transcript: parsed.transcript,
      parsedIntent: parsed.intent,
      targetDish: parsed.targetDish,
      proposedValue: parsed.proposedValue,
      displaySummary: parsed.summary,
      status: 'pending',
      errorMessage: null,
    );
    _proposals[proposalId] = proposal;
    return proposal;
  }

  MealSnapshotDto confirmVoiceProposal(String proposalId) {
    final proposal = _proposals[proposalId];
    if (proposal == null) {
      throw ArgumentError('Proposal not found: $proposalId');
    }
    if (_confirmedProposalIds.contains(proposalId)) {
      // Idempotent confirmation: plan version increments exactly once.
      return buildSnapshot(mealId: proposal.mealId);
    }

    final meal = _meals[proposal.mealId]!;
    final mealType = meal['type']! as String;
    final currentPlan = _plans[proposal.mealId]!;
    final currentPolicy = _policies[proposal.mealId]!;

    ComputedMealPlan updated;
    if (proposal.parsedIntent == 'student_count') {
      final activeCount =
          _activeOptOuts.where((k) => k.endsWith(':${proposal.mealId}')).length;
      meal['baseExpected'] = proposal.proposedValue + activeCount;
      updated = planService.computePlan(
        mealType: mealType,
        baseExpected: meal['baseExpected']! as int,
        activeOptOuts: activeCount,
        baselineOptOuts: PortionPolicy.demoSevenDayBaselineOptOuts[mealType] ?? 14,
        silentNonResponderEstimate:
            PortionPolicy.demoSilentNonResponderEstimate[mealType] ?? 8,
        currentVersion: currentPlan.planVersion,
        overridePolicy: currentPolicy,
      );
    } else if (proposal.parsedIntent == 'dish_correction' && proposal.targetDish != null) {
      final safeCount = currentPlan.effectiveExpected <= 0 ? 1 : currentPlan.effectiveExpected;
      final newPerStudent = (proposal.proposedValue / safeCount).round().clamp(40, 400);
      final updatedPolicy = switch (proposal.targetDish) {
        'rice' => currentPolicy.copyWith(riceGramsPerStudent: newPerStudent),
        'dal' => currentPolicy.copyWith(dalGramsPerStudent: newPerStudent),
        _ => currentPolicy.copyWith(vegGramsPerStudent: newPerStudent),
      };
      _policies[proposal.mealId] = updatedPolicy;
      updated = planService.computePlan(
        mealType: mealType,
        baseExpected: meal['baseExpected']! as int,
        activeOptOuts: currentPlan.activeOptOutCount,
        baselineOptOuts: currentPlan.baselineOptOuts,
        silentNonResponderEstimate: currentPlan.silentNonResponderEstimate,
        currentVersion: currentPlan.planVersion,
        overridePolicy: updatedPolicy,
      );
    } else {
      updated = currentPlan;
    }

    _confirmedProposalIds.add(proposalId);
    _plans[proposal.mealId] = updated;
    _activities.insert(0, <String, Object>{
      'mealId': proposal.mealId,
      'eventType': 'voice_confirm',
      'actorRole': 'kitchen',
      'message': 'Voice correction confirmed: ${proposal.displaySummary}. Plan v${updated.planVersion}.',
      'deltaCount': updated.effectiveExpected - currentPlan.effectiveExpected,
      'createdAt': DateTime.now().toIso8601String(),
    });

    final snapshot = buildSnapshot(mealId: proposal.mealId);
    _snapshotController.add(snapshot);
    return snapshot;
  }

  LeftoverRecommendationResult recordLeftover({
    required int mealId,
    required String dish,
    required int leftoverGrams,
  }) {
    final policy = _policies[mealId] ?? PortionPolicy.demoDefaults;
    final rec = leftoverLearning.evaluate(
      dish: dish,
      leftoverGrams: leftoverGrams,
      currentPolicy: policy,
    );

    _leftovers.insert(0, <String, Object>{
      'mealId': mealId,
      'dish': rec.dish,
      'leftoverGrams': rec.leftoverGrams,
      'previousPortionGrams': rec.previousPortionGrams,
      'suggestedPortionGrams': rec.suggestedPortionGrams,
      'reason': rec.reason,
      'createdAt': DateTime.now().toIso8601String(),
    });

    _activities.insert(0, <String, Object>{
      'mealId': mealId,
      'eventType': 'leftover_logged',
      'actorRole': 'kitchen',
      'message':
          '${rec.displayDish} leftover ${PortionPolicy.kgLabel(rec.leftoverGrams)} kg logged → next suggestion ${rec.suggestedPortionGrams} g/student.',
      'deltaCount': 0,
      'createdAt': DateTime.now().toIso8601String(),
    });

    return rec;
  }

  PrepSheetDto computeWhatIf({
    required int mealId,
    required int students,
  }) {
    final meal = _meals[mealId] ?? _meals[104]!;
    final resolvedId = meal['id']! as int;
    final mealType = meal['type']! as String;
    final current = _plans[resolvedId]!;
    final simulated = planService.computeWhatIf(
      mealType: mealType,
      students: students,
      currentVersion: current.planVersion,
      overridePolicy: _policies[resolvedId],
    );
    return _toPrepSheet(resolvedId, meal, simulated);
  }

  List<Map<String, Object>> get leftOverHistory =>
      List<Map<String, Object>>.unmodifiable(_leftovers);

  PrepSheetDto _toPrepSheet(
    int mealId,
    Map<String, Object> meal,
    ComputedMealPlan plan,
  ) {
    return PrepSheetDto(
      mealId: mealId,
      mealType: plan.mealType,
      menuName: meal['menuName']! as String,
      planVersion: plan.planVersion,
      effectiveExpected: plan.effectiveExpected,
      activeOptOuts: plan.activeOptOutCount,
      riceGrams: plan.riceGrams,
      dalGrams: plan.dalGrams,
      vegGrams: plan.vegGrams,
      chaiMl: plan.chaiMl,
      pakodeGrams: plan.pakodeGrams,
      ricePerStudentGrams: plan.ricePerStudentGrams,
      dalPerStudentGrams: plan.dalPerStudentGrams,
      vegPerStudentGrams: plan.vegPerStudentGrams,
      pakkaBatchStudents: plan.pakkaBatchStudents,
      topUpBoundStudents: plan.topUpBoundStudents,
      guardStatus: plan.guardStatus,
      guardMessage: plan.guardMessage,
      spokenHindiLine: planService.buildHindiPrepSentence(plan),
      isSnacks: plan.mealType == 'snacks',
    );
  }
}
