import 'package:flutter/foundation.dart';

enum UserRole { student, kitchen, warden }

enum SyncMode { liveStream, pollingFallback, offline, stale }

enum UiViewState { ready, loading, empty, serverError }

@immutable
class SessionUser {
  const SessionUser({
    required this.id,
    required this.name,
    required this.rollNo,
    required this.hostelBlock,
    required this.role,
    required this.mealCredits,
    required this.course,
    required this.batch,
    required this.semester,
    this.isDemo = true,
  });

  final int id;
  final String name;
  final String rollNo;
  final String hostelBlock;
  final UserRole role;
  final int mealCredits;
  final String course;
  final String batch;
  final String semester;
  final bool isDemo;
}

@immutable
class MenuItemRow {
  const MenuItemRow({required this.name, required this.category});

  final String name;
  final String category;
}

@immutable
class MealSlotInfo {
  const MealSlotInfo({
    required this.mealId,
    required this.type,
    required this.label,
    required this.cutoffLabel,
    required this.cutoffAt,
    required this.menuName,
    required this.items,
    required this.isOpen,
    required this.hoursRemainingLabel,
  });

  final int mealId;
  final String type;
  final String label;
  final String cutoffLabel;
  final DateTime cutoffAt;
  final String menuName;
  final List<MenuItemRow> items;
  final bool isOpen;
  final String hoursRemainingLabel;

  bool get isSnacks => type == 'snacks';
}

@immutable
class PrepSheet {
  const PrepSheet({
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

  bool get isSafetyHold => guardStatus == 'review_required';
}

@immutable
class AgentAlertItem {
  const AgentAlertItem({
    required this.id,
    required this.type,
    required this.message,
    required this.status,
    required this.baselineOptOuts,
    required this.observedOptOuts,
    required this.spikePercent,
    required this.createdAt,
  });

  final String id;
  final String type;
  final String message;
  final String status;
  final int baselineOptOuts;
  final int observedOptOuts;
  final int spikePercent;
  final DateTime createdAt;
}

@immutable
class ActivityItem {
  const ActivityItem({
    required this.eventType,
    required this.actorRole,
    required this.message,
    required this.deltaCount,
    required this.createdAt,
  });

  final String eventType;
  final String actorRole;
  final String message;
  final int deltaCount;
  final DateTime createdAt;
}

@immutable
class LearningRecommendation {
  const LearningRecommendation({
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

@immutable
class VoiceProposal {
  const VoiceProposal({
    required this.proposalId,
    required this.mealId,
    required this.transcript,
    required this.parsedIntent,
    required this.targetDish,
    required this.proposedValue,
    required this.displaySummary,
    required this.isSupported,
    this.errorMessage,
  });

  final String proposalId;
  final int mealId;
  final String transcript;
  final String parsedIntent;
  final String? targetDish;
  final int proposedValue;
  final String displaySummary;
  final bool isSupported;
  final String? errorMessage;
}

@immutable
class VoiceSpeakResponse {
  const VoiceSpeakResponse({
    required this.text,
    required this.source,
    required this.isFallback,
    this.audioBase64,
    this.notice,
  });

  final String text;
  final String source; // 'gnani_tts' | 'cache' | 'text_fallback'
  final bool isFallback;
  final String? audioBase64;
  final String? notice;
}

@immutable
class DailyTrendPoint {
  const DailyTrendPoint({
    required this.label,
    required this.dateKey,
    required this.isToday,
    required this.preparedGrams,
    required this.consumedGrams,
    required this.leftoverGrams,
    required this.wastedGrams,
    required this.savedGrams,
    required this.accuracyPercent,
  });

  final String label;
  final String dateKey;
  final bool isToday;
  final int preparedGrams;
  final int consumedGrams;
  final int leftoverGrams;
  final int wastedGrams;
  final int savedGrams;
  final int accuracyPercent;
}

@immutable
class WardenSummary {
  const WardenSummary({
    required this.range,
    required this.totalStudentsFourMeals,
    required this.foodSavedGrams,
    required this.foodWastedGrams,
    required this.foodLeftoverGrams,
    required this.foodPreparedGrams,
    required this.foodConsumedGrams,
    required this.predictionAccuracyPercent,
    required this.predictedStudents,
    required this.actualStudentsDemo,
    required this.trendPoints,
    required this.recommendations,
    required this.alerts,
  });

  final String range;
  final int totalStudentsFourMeals;
  final int foodSavedGrams;
  final int foodWastedGrams;
  final int foodLeftoverGrams;
  final int foodPreparedGrams;
  final int foodConsumedGrams;
  final int predictionAccuracyPercent;
  final int predictedStudents;
  final int actualStudentsDemo;
  final List<DailyTrendPoint> trendPoints;
  final List<LearningRecommendation> recommendations;
  final List<AgentAlertItem> alerts;
}

@immutable
class MealSnapshot {
  const MealSnapshot({
    required this.dateKey,
    required this.mealId,
    required this.mealType,
    required this.menuName,
    required this.cutoffAt,
    required this.studentOptedOut,
    required this.slots,
    required this.prepSheet,
    required this.predictedExpectedDemoLogic,
    required this.silentNonResponderEstimate,
    required this.alerts,
    required this.activityFeed,
    required this.isDemo,
    required this.syncedAt,
  });

  final String dateKey;
  final int mealId;
  final String mealType;
  final String menuName;
  final DateTime cutoffAt;
  final bool studentOptedOut;
  final List<MealSlotInfo> slots;
  final PrepSheet prepSheet;
  final int predictedExpectedDemoLogic;
  final int silentNonResponderEstimate;
  final List<AgentAlertItem> alerts;
  final List<ActivityItem> activityFeed;
  final bool isDemo;
  final DateTime syncedAt;
}
