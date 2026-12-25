import 'dart:async';
import 'package:flutter/foundation.dart';
import '../domain/meal_state.dart';
import '../domain/mess_math.dart';
import '../domain/voice_intent_parser.dart';
import 'mess_repository.dart';

/// Offline-first repository implementing identical deterministic contracts as
/// Serverpod endpoints so prototype & cloud builds share every screen.
class LocalMessRepository implements MessRepository {
  LocalMessRepository() {
    _seed(DateTime.now());
  }

  final StreamController<MealSnapshot> _stream =
      StreamController<MealSnapshot>.broadcast();

  static const String safetyHoldMessage =
      'Unusual spike — keeping the previous prep plan until reviewed.';

  late Map<int, MealSlotInfo> _slots;
  late Map<int, int> _baseExpected;
  late Map<int, int> _planVersion;
  late Map<int, int> _ricePerStudent;
  late Map<int, int> _dalPerStudent;
  late Map<int, int> _vegPerStudent;
  late Map<int, int> _effectiveCount;
  late Map<int, String> _guardStatus;
  late Map<int, String?> _guardMessage;
  late Set<String> _activeOptOuts;
  late Set<String> _idempotencyKeys;
  late Map<String, VoiceProposal> _proposals;
  late Set<String> _confirmedProposals;
  late List<AgentAlertItem> _alerts;
  late List<ActivityItem> _activities;
  late List<LearningRecommendation> _recommendations;

  String _dateKeyFor(DateTime dt) {
    final y = dt.year.toString().padLeft(4, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  void _seed(DateTime now) {
    final today = DateTime(now.year, now.month, now.day);
    _slots = <int, MealSlotInfo>{
      101: MealSlotInfo(
        mealId: 101,
        type: 'breakfast',
        label: 'Breakfast',
        cutoffLabel: '6:30 AM',
        cutoffAt: today.add(const Duration(hours: 6, minutes: 30)),
        menuName: 'Poha, Sprouts & Masala Chai',
        items: const <MenuItemRow>[
          MenuItemRow(name: 'Indori Poha & Sev', category: 'Main'),
          MenuItemRow(name: 'Moong Sprouts Bowl', category: 'Protein'),
          MenuItemRow(name: 'Masala Chai & Milk', category: 'Drink'),
        ],
        isOpen: false,
        hoursRemainingLabel: 'Closed',
      ),
      102: MealSlotInfo(
        mealId: 102,
        type: 'lunch',
        label: 'Lunch',
        cutoffLabel: '10:30 AM',
        cutoffAt: today.add(const Duration(hours: 10, minutes: 30)),
        menuName: 'Dal Tadka, Jeera Rice & Aloo Gobhi',
        items: const <MenuItemRow>[
          MenuItemRow(name: 'Yellow Dal Tadka', category: 'Dal'),
          MenuItemRow(name: 'Aloo Gobhi Masala', category: 'Veg'),
          MenuItemRow(name: 'Jeera Rice & Roti', category: 'Main'),
          MenuItemRow(name: 'Mint Raita', category: 'Side'),
        ],
        isOpen: false,
        hoursRemainingLabel: 'Closed',
      ),
      103: MealSlotInfo(
        mealId: 103,
        type: 'snacks',
        label: 'Snacks',
        cutoffLabel: '3:00 PM',
        cutoffAt: today.add(const Duration(hours: 18)),
        menuName: 'Ginger Chai & Onion Pakode',
        items: const <MenuItemRow>[
          MenuItemRow(name: 'Adrak Elaichi Chai', category: 'Drink'),
          MenuItemRow(name: 'Crispy Onion Pakode', category: 'Snack'),
          MenuItemRow(name: 'Mint-Coriander Chutney', category: 'Side'),
        ],
        isOpen: true,
        hoursRemainingLabel: 'Open now',
      ),
      104: MealSlotInfo(
        mealId: 104,
        type: 'dinner',
        label: 'Dinner',
        cutoffLabel: '5:00 PM',
        cutoffAt: today.add(const Duration(hours: 23, minutes: 30)),
        menuName: 'Dal Mughlai, Kadhai Mushroom & Rice',
        items: const <MenuItemRow>[
          MenuItemRow(name: 'Dal Mughlai', category: 'Dal'),
          MenuItemRow(name: 'Kadhai Mushroom', category: 'Veg'),
          MenuItemRow(name: 'Steamed Rice & Whole Wheat Roti', category: 'Main'),
          MenuItemRow(name: 'Papad + Sooji Halwa', category: 'Side'),
        ],
        isOpen: true,
        hoursRemainingLabel: '2 hrs left',
      ),
    };

    _baseExpected = <int, int>{
      101: MessMath.demoExpected['breakfast']!,
      102: MessMath.demoExpected['lunch']!,
      103: MessMath.demoExpected['snacks']!,
      104: MessMath.demoExpected['dinner']!,
    };
    _effectiveCount = Map<int, int>.from(_baseExpected);
    _planVersion = <int, int>{101: 1, 102: 1, 103: 1, 104: 1};
    _ricePerStudent = <int, int>{101: 124, 102: 124, 103: 0, 104: 124};
    _dalPerStudent = <int, int>{101: 53, 102: 53, 103: 0, 104: 53};
    _vegPerStudent = <int, int>{101: 73, 102: 73, 103: 0, 104: 73};
    _guardStatus = <int, String>{101: 'normal', 102: 'normal', 103: 'normal', 104: 'normal'};
    _guardMessage = <int, String?>{101: null, 102: null, 103: null, 104: null};
    _activeOptOuts = <String>{};
    _idempotencyKeys = <String>{};
    _proposals = <String, VoiceProposal>{};
    _confirmedProposals = <String>{};
    _alerts = <AgentAlertItem>[];
    _recommendations = <LearningRecommendation>[];
    _activities = <ActivityItem>[
      ActivityItem(
        eventType: 'seed',
        actorRole: 'system',
        message: 'Dinner plan initialized at 342 students (DEMO DATA).',
        deltaCount: 0,
        createdAt: now,
      ),
    ];
  }

  PrepSheet _buildPrepSheet(int mealId, {int? overrideStudents}) {
    final slot = _slots[mealId] ?? _slots[104]!;
    final count = overrideStudents ?? _effectiveCount[slot.mealId]!;
    final safeCount = count < 0 ? 0 : count;
    final riceG = _ricePerStudent[slot.mealId]!;
    final dalG = _dalPerStudent[slot.mealId]!;
    final vegG = _vegPerStudent[slot.mealId]!;

    final isSnacks = slot.isSnacks;
    final riceTotal = isSnacks ? 0 : MessMath.gramsFor(safeCount, riceG);
    final dalTotal = isSnacks ? 0 : MessMath.gramsFor(safeCount, dalG);
    final vegTotal = isSnacks ? 0 : MessMath.gramsFor(safeCount, vegG);
    final chaiMl = isSnacks ? MessMath.gramsFor(safeCount, MessMath.chaiMlPerStudent) : 0;
    final pakodeG = isSnacks ? MessMath.gramsFor(safeCount, MessMath.pakodeGramsPerStudent) : 0;

    final pakka = safeCount <= 0 ? 0 : (safeCount - 22).clamp(0, safeCount);
    final topUp = safeCount <= 0 ? 0 : (safeCount + 18).clamp(safeCount, 450);

    final timeWord = switch (slot.type) {
      'breakfast' => 'subah',
      'lunch' => 'dopahar',
      'snacks' => 'shaam',
      _ => 'raat',
    };
    final hindiLine = isSnacks
        ? 'Aaj $timeWord $safeCount students ke liye '
            '${MessMath.litresLabel(chaiMl)} litre chai aur '
            '${MessMath.kgLabel(pakodeG)} kilo pakode taiyaar karne hain.'
        : 'Aaj $timeWord $safeCount students ke liye '
            '${MessMath.kgLabel(riceTotal)} kilo chawal, '
            '${MessMath.kgLabel(dalTotal)} kilo dal aur '
            '${MessMath.kgLabel(vegTotal)} kilo sabzi taiyaar karni hai.';

    final activeOptOuts = _activeOptOuts.where((k) => k.endsWith(':${slot.mealId}')).length;

    return PrepSheet(
      mealId: slot.mealId,
      mealType: slot.type,
      menuName: slot.menuName,
      planVersion: _planVersion[slot.mealId]!,
      effectiveExpected: safeCount,
      activeOptOuts: activeOptOuts,
      riceGrams: riceTotal,
      dalGrams: dalTotal,
      vegGrams: vegTotal,
      chaiMl: chaiMl,
      pakodeGrams: pakodeG,
      ricePerStudentGrams: riceG,
      dalPerStudentGrams: dalG,
      vegPerStudentGrams: vegG,
      pakkaBatchStudents: pakka,
      topUpBoundStudents: topUp,
      guardStatus: _guardStatus[slot.mealId]!,
      guardMessage: _guardMessage[slot.mealId],
      spokenHindiLine: hindiLine,
      isSnacks: isSnacks,
    );
  }

  MealSnapshot _buildSnapshot({required int mealId, required int studentId}) {
    final slot = _slots[mealId] ?? _slots[104]!;
    final prep = _buildPrepSheet(slot.mealId);
    final silentEst = slot.isSnacks ? 6 : 9;
    final predicted = (prep.effectiveExpected - silentEst).clamp(0, prep.effectiveExpected);

    return MealSnapshot(
      dateKey: _dateKeyFor(DateTime.now()),
      mealId: slot.mealId,
      mealType: slot.type,
      menuName: slot.menuName,
      cutoffAt: slot.cutoffAt,
      studentOptedOut: _activeOptOuts.contains('$studentId:${slot.mealId}'),
      slots: _slots.values.toList(growable: false),
      prepSheet: prep,
      predictedExpectedDemoLogic: predicted,
      silentNonResponderEstimate: silentEst,
      alerts: List<AgentAlertItem>.unmodifiable(_alerts),
      activityFeed: List<ActivityItem>.unmodifiable(_activities),
      isDemo: true,
      syncedAt: DateTime.now(),
    );
  }

  @override
  Future<SessionUser> seededLogin({required UserRole role, required String pin}) async {
    await Future<void>.delayed(const Duration(milliseconds: 180));
    return switch (role) {
      UserRole.student => const SessionUser(
          id: 1,
          name: 'Kanishak',
          rollNo: '26BCS1042',
          hostelBlock: 'Hostel Block B',
          role: UserRole.student,
          mealCredits: 22,
          course: 'BE CSE (AI & ML)',
          batch: '2026 - 2030',
          semester: '1st Semester',
        ),
      UserRole.kitchen => const SessionUser(
          id: 2,
          name: 'Ramesh Verma',
          rollNo: 'KITCHEN-01',
          hostelBlock: 'Central Mess Hall',
          role: UserRole.kitchen,
          mealCredits: 0,
          course: 'Head Mess Supervisor',
          batch: 'Staff',
          semester: 'Active Shift',
        ),
      UserRole.warden => const SessionUser(
          id: 3,
          name: 'Dr. Hritik Nair',
          rollNo: 'WARDEN-B',
          hostelBlock: 'Hostel Block B',
          role: UserRole.warden,
          mealCredits: 0,
          course: 'Hostel Warden Office',
          batch: 'Faculty',
          semester: 'AY 2026-27',
        ),
    };
  }

  @override
  Future<MealSnapshot> getTodayMeal({required int mealId, required int studentId}) async {
    return _buildSnapshot(mealId: mealId, studentId: studentId);
  }

  @override
  Stream<MealSnapshot> watchTodayMeal({required int mealId, required int studentId}) async* {
    yield _buildSnapshot(mealId: mealId, studentId: studentId);
    yield* _stream.stream.where((s) => s.mealId == mealId);
  }

  @override
  Future<MealSnapshot> toggleOptOut({
    required int studentId,
    required int mealId,
    required String action,
    String? idempotencyKey,
  }) async {
    final slot = _slots[mealId] ?? _slots[104]!;
    if (!slot.isOpen) {
      throw StateError('Cutoff passed for ${slot.label}.');
    }
    if (idempotencyKey != null && _idempotencyKeys.contains(idempotencyKey)) {
      return _buildSnapshot(mealId: slot.mealId, studentId: studentId);
    }

    final rowKey = '$studentId:${slot.mealId}';
    var delta = 0;
    if (action == 'opt_out' && _activeOptOuts.add(rowKey)) {
      delta = -1;
    } else if (action == 'undo' && _activeOptOuts.remove(rowKey)) {
      delta = 1;
    }
    if (idempotencyKey != null) {
      _idempotencyKeys.add(idempotencyKey);
    }

    if (delta != 0) {
      final activeCount = _activeOptOuts.where((k) => k.endsWith(':${slot.mealId}')).length;
      final newCount = (_baseExpected[slot.mealId]! - activeCount).clamp(0, 2000);
      _effectiveCount[slot.mealId] = newCount;
      _planVersion[slot.mealId] = _planVersion[slot.mealId]! + 1;
      _activities.insert(
        0,
        ActivityItem(
          eventType: delta < 0 ? 'opt_out' : 'undo_opt_out',
          actorRole: 'student',
          message: delta < 0
              ? 'Student skipped ${slot.label}. Kitchen updated to $newCount.'
              : 'Student restored ${slot.label}. Kitchen updated to $newCount.',
          deltaCount: delta,
          createdAt: DateTime.now(),
        ),
      );
    }

    final snap = _buildSnapshot(mealId: slot.mealId, studentId: studentId);
    _stream.add(snap);
    return snap;
  }

  @override
  Future<PrepSheet> getPrepSheet({required int mealId}) async {
    return _buildPrepSheet(mealId);
  }

  @override
  Future<LearningRecommendation> recordLeftover({
    required int mealId,
    required String dish,
    required int leftoverGrams,
  }) async {
    final normalized = dish.trim().toLowerCase();
    final safeGrams = leftoverGrams < 0 ? 0 : leftoverGrams;
    final currentPortion = switch (normalized) {
      'rice' || 'chawal' => _ricePerStudent[mealId] == 0 ? 124 : _ricePerStudent[mealId]!,
      'dal' => _dalPerStudent[mealId] == 0 ? 53 : _dalPerStudent[mealId]!,
      _ => _vegPerStudent[mealId] == 0 ? 73 : _vegPerStudent[mealId]!,
    };
    final minPortion = switch (normalized) {
      'rice' || 'chawal' => 80,
      'dal' => 40,
      _ => 50,
    };
    final displayDish = switch (normalized) {
      'rice' || 'chawal' => 'Rice',
      'dal' => 'Dal',
      _ => 'Veg',
    };

    final exceeded = safeGrams > 3000;
    final suggested = exceeded ? (currentPortion - 5).clamp(minPortion, 400) : currentPortion;
    final rec = LearningRecommendation(
      dish: normalized == 'chawal' ? 'rice' : normalized,
      displayDish: displayDish,
      leftoverGrams: safeGrams,
      previousPortionGrams: currentPortion,
      suggestedPortionGrams: suggested,
      changed: suggested != currentPortion,
      reason: exceeded
          ? '$displayDish leftover exceeded 3 kg yesterday.'
          : '$displayDish leftover within 3 kg threshold. Portion unchanged.',
    );

    _recommendations.insert(0, rec);
    _activities.insert(
      0,
      ActivityItem(
        eventType: 'leftover_logged',
        actorRole: 'kitchen',
        message:
            '${rec.displayDish} leftover ${MessMath.kgLabel(safeGrams)} kg → next suggestion $suggested g/student.',
        deltaCount: 0,
        createdAt: DateTime.now(),
      ),
    );
    _stream.add(_buildSnapshot(mealId: mealId, studentId: 1));
    return rec;
  }

  @override
  Future<WardenSummary> getWardenSummary({String range = '7d'}) async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    const data = <List<int>>[
      [248000, 226000, 15900, 6100, 11700, 97],
      [237000, 211900, 17800, 7300, 12900, 95],
      [224000, 192800, 21400, 9800, 18200, 94],
      [253000, 233300, 14500, 5200, 15600, 98],
      [249000, 221900, 19000, 8100, 12400, 96],
      [251000, 228400, 16200, 6400, 13800, 97],
      [256800, 238300, 12300, 6200, 18500, 99],
    ];
    const weekdays = <String>['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    final points = List<DailyTrendPoint>.generate(data.length, (i) {
      final dt = today.subtract(Duration(days: data.length - 1 - i));
      final row = data[i];
      return DailyTrendPoint(
        label: i == data.length - 1 ? 'Today' : weekdays[dt.weekday - 1],
        dateKey: _dateKeyFor(dt),
        isToday: i == data.length - 1,
        preparedGrams: row[0],
        consumedGrams: row[1],
        leftoverGrams: row[2],
        wastedGrams: row[3],
        savedGrams: row[4],
        accuracyPercent: row[5],
      );
    });

    final totalFourMeals = _effectiveCount.values.fold<int>(0, (s, v) => s + v);
    return WardenSummary(
      range: range,
      totalStudentsFourMeals: totalFourMeals,
      foodSavedGrams: 18500,
      foodWastedGrams: 6200,
      foodLeftoverGrams: 12300,
      foodPreparedGrams: 256800,
      foodConsumedGrams: 238300,
      predictionAccuracyPercent: 99,
      predictedStudents: _effectiveCount[104]!,
      actualStudentsDemo: 338,
      trendPoints: points,
      recommendations: List<LearningRecommendation>.unmodifiable(_recommendations),
      alerts: List<AgentAlertItem>.unmodifiable(_alerts),
    );
  }

  @override
  Future<PrepSheet> getWhatIf({required int mealId, required int students}) async {
    return _buildPrepSheet(mealId, overrideStudents: students);
  }

  @override
  Future<MealSnapshot> triggerAnomalyScenario({required int mealId}) async {
    _guardStatus[mealId] = 'review_required';
    _guardMessage[mealId] = safetyHoldMessage;
    _planVersion[mealId] = _planVersion[mealId]! + 1;

    _alerts.insert(
      0,
      AgentAlertItem(
        id: 'alert-${DateTime.now().microsecondsSinceEpoch}',
        type: 'opt_out_spike',
        message: safetyHoldMessage,
        status: 'review_required',
        baselineOptOuts: 14,
        observedOptOuts: 36,
        spikePercent: 157,
        createdAt: DateTime.now(),
      ),
    );
    _activities.insert(
      0,
      ActivityItem(
        eventType: 'anomaly_hold',
        actorRole: 'agent',
        message: safetyHoldMessage,
        deltaCount: 0,
        createdAt: DateTime.now(),
      ),
    );

    final snap = _buildSnapshot(mealId: mealId, studentId: 1);
    _stream.add(snap);
    return snap;
  }

  @override
  Future<VoiceSpeakResponse> speakPrepSheet({
    required int mealId,
    bool simulateFailure = false,
  }) async {
    debugPrint(
      '[Sunao][Local] speakPrepSheet mealId=$mealId simulateFailure=$simulateFailure '
      '(offline demo repo — no audioBytes)',
    );
    final prep = _buildPrepSheet(mealId);
    if (simulateFailure) {
      await Future<void>.delayed(const Duration(milliseconds: 220));
      return VoiceSpeakResponse(
        text: prep.spokenHindiLine,
        source: 'text_fallback',
        isFallback: true,
        notice: 'Gnani voice timed out (2.5s limit). Showing deterministic Hindi script.',
      );
    }
    return VoiceSpeakResponse(
      text: prep.spokenHindiLine,
      source: 'cache',
      isFallback: false,
      notice: 'Ready via Hindi TTS proxy fallback (demo offline mode).',
    );
  }

  @override
  Future<VoiceProposal> transcribeCorrection({
    required int mealId,
    required String transcriptInput,
  }) async {
    final parsed = VoiceIntentParser.parse(transcriptInput);
    final id = 'vp-${DateTime.now().microsecondsSinceEpoch}';
    final proposal = VoiceProposal(
      proposalId: id,
      mealId: mealId,
      transcript: parsed.transcript,
      parsedIntent: parsed.intent,
      targetDish: parsed.targetDish,
      proposedValue: parsed.proposedValue,
      displaySummary: parsed.displaySummary,
      isSupported: parsed.isSupported,
      errorMessage: parsed.retryPrompt,
    );
    if (proposal.isSupported) {
      _proposals[id] = proposal;
    }
    return proposal;
  }

  @override
  Future<MealSnapshot> confirmCorrection({required String proposalId}) async {
    final proposal = _proposals[proposalId];
    if (proposal == null) {
      throw ArgumentError('Proposal not found: $proposalId');
    }
    if (_confirmedProposals.contains(proposalId)) {
      return _buildSnapshot(mealId: proposal.mealId, studentId: 1);
    }

    if (proposal.parsedIntent == 'student_count') {
      final activeCount =
          _activeOptOuts.where((k) => k.endsWith(':${proposal.mealId}')).length;
      _baseExpected[proposal.mealId] = proposal.proposedValue + activeCount;
      _effectiveCount[proposal.mealId] = proposal.proposedValue;
    } else if (proposal.parsedIntent == 'dish_correction' && proposal.targetDish != null) {
      final count = _effectiveCount[proposal.mealId]!;
      final safeCount = count <= 0 ? 1 : count;
      final newPerStudent = (proposal.proposedValue / safeCount).round().clamp(40, 400);
      if (proposal.targetDish == 'rice') {
        _ricePerStudent[proposal.mealId] = newPerStudent;
      } else if (proposal.targetDish == 'dal') {
        _dalPerStudent[proposal.mealId] = newPerStudent;
      } else {
        _vegPerStudent[proposal.mealId] = newPerStudent;
      }
    }

    _confirmedProposals.add(proposalId);
    _planVersion[proposal.mealId] = _planVersion[proposal.mealId]! + 1;
    _activities.insert(
      0,
      ActivityItem(
        eventType: 'voice_confirm',
        actorRole: 'kitchen',
        message:
            'Voice correction applied: ${proposal.displaySummary} (Plan v${_planVersion[proposal.mealId]}).',
        deltaCount: 0,
        createdAt: DateTime.now(),
      ),
    );

    final snap = _buildSnapshot(mealId: proposal.mealId, studentId: 1);
    _stream.add(snap);
    return snap;
  }

  @override
  Future<MealSnapshot> resetDemo() async {
    _seed(DateTime.now());
    final snap = _buildSnapshot(mealId: 104, studentId: 1);
    _stream.add(snap);
    return snap;
  }
}
