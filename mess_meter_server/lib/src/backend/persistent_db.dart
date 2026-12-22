import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../domain/anomaly_guard.dart';
import '../domain/leftover_learning.dart';
import '../domain/meal_plan_service.dart';
import '../domain/portion_policy.dart';
import '../seed/demo_seed.dart';
import 'auth_crypto.dart';

/// Durable JSON-backed authoritative store with atomic temp+rename writes.
/// Zero native DLL dependencies — works cleanly on Windows, macOS, Linux, and
/// Docker containers while preserving exact integer-gram domain invariants.
class PersistentMessDb {
  PersistentMessDb({
    required String dataFilePath,
    String? adminDefaultPin,
    this.demoMode = true,
  })  : _file = File(dataFilePath),
        _adminDefaultPin = (adminDefaultPin != null && adminDefaultPin.trim().isNotEmpty)
            ? adminDefaultPin.trim()
            : '9999';

  final File _file;
  final String _adminDefaultPin;
  final bool demoMode;

  final MealPlanService planService = const MealPlanService();
  final LeftoverLearning leftoverLearning = const LeftoverLearning();

  final StreamController<Map<String, Object?>> _eventController =
      StreamController<Map<String, Object?>>.broadcast();

  Stream<Map<String, Object?>> get events => _eventController.stream;

  late Map<String, dynamic> _data;
  Future<void> _writeChain = Future<void>.value();

  Future<void> init() async {
    if (await _file.exists()) {
      try {
        final raw = await _file.readAsString();
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic> && decoded.containsKey('users')) {
          _data = decoded;
          _ensureMealsForToday();
          await _persist();
          return;
        }
      } catch (_) {
        // Fall through to clean seed if file is corrupt/empty.
      }
    }
    _seedFresh(keepUsers: false);
    await _persist();
  }

  void _seedFresh({required bool keepUsers}) {
    final now = DateTime.now();
    final existingUsers = keepUsers
        ? List<Map<String, dynamic>>.from(
            (_data['users'] as List<dynamic>).map((e) => Map<String, dynamic>.from(e as Map)),
          )
        : <Map<String, dynamic>>[];

    final users = keepUsers ? existingUsers : _defaultUsers(now);
    final nextUserId = users.fold<int>(0, (m, u) => (u['id'] as int) > m ? u['id'] as int : m) + 1;

    _data = <String, dynamic>{
      'nextUserId': nextUserId,
      'nextAlertId': 1,
      'nextLeftoverId': 1,
      'nextActivityId': 1,
      'dateKey': DemoSeed.dateKeyFor(now),
      'portionPolicy': <String, int>{
        'riceGramsPerStudent': PortionPolicy.demoDefaults.riceGramsPerStudent,
        'dalGramsPerStudent': PortionPolicy.demoDefaults.dalGramsPerStudent,
        'vegGramsPerStudent': PortionPolicy.demoDefaults.vegGramsPerStudent,
        'chaiMlPerStudent': PortionPolicy.demoDefaults.chaiMlPerStudent,
        'pakodeGramsPerStudent': PortionPolicy.demoDefaults.pakodeGramsPerStudent,
      },
      'users': users,
      'meals': _buildDefaultMeals(now),
      'activeOptOuts': <Map<String, dynamic>>[],
      'idempotencyKeys': <String>[],
      'planVersions': <String, int>{'101': 1, '102': 1, '103': 1, '104': 1},
      'guardStates': <String, Map<String, dynamic>>{},
      'voiceProposals': <Map<String, dynamic>>[],
      'alerts': <Map<String, dynamic>>[],
      'leftovers': <Map<String, dynamic>>[],
      'activities': <Map<String, dynamic>>[],
    };

    _addActivity(
      mealId: 104,
      eventType: 'seed',
      actorRole: 'system',
      message: 'Dinner plan initialized at 342 students (DEMO DATA).',
      deltaCount: 0,
    );
  }

  List<Map<String, dynamic>> _defaultUsers(DateTime now) {
    final iso = now.toIso8601String();
    Map<String, dynamic> mk({
      required int id,
      required String name,
      required String rollNo,
      required String hostelBlock,
      required String role,
      required int mealCredits,
      required String course,
      required String batch,
      required String semester,
      required String pin,
    }) {
      final salt = AuthCrypto.generateSalt();
      return <String, dynamic>{
        'id': id,
        'name': name,
        'rollNo': rollNo,
        'hostelBlock': hostelBlock,
        'role': role,
        'mealCredits': mealCredits,
        'course': course,
        'batch': batch,
        'semester': semester,
        'isActive': true,
        'isDemo': true,
        'pinSalt': salt,
        'pinHash': AuthCrypto.hashPin(pin, salt),
        'createdAt': iso,
        'updatedAt': iso,
      };
    }

    return <Map<String, dynamic>>[
      mk(
        id: 1,
        name: 'Aakshi Gupta',
        rollNo: '26BCS1042',
        hostelBlock: 'Hostel Block B',
        role: 'student',
        mealCredits: 22,
        course: 'BE CSE (AI & ML)',
        batch: '2026 - 2030',
        semester: '1st Semester',
        pin: '1234',
      ),
      mk(
        id: 2,
        name: 'Ramesh Verma',
        rollNo: 'KITCHEN-01',
        hostelBlock: 'Central Mess Hall',
        role: 'kitchen',
        mealCredits: 0,
        course: 'Head Mess Supervisor',
        batch: 'Staff',
        semester: 'Active Shift',
        pin: '1234',
      ),
      mk(
        id: 3,
        name: 'Dr. Hritik Nair',
        rollNo: 'WARDEN-B',
        hostelBlock: 'Hostel Block B',
        role: 'warden',
        mealCredits: 0,
        course: 'Hostel Warden Office',
        batch: 'Faculty',
        semester: 'AY 2026-27',
        pin: '1234',
      ),
      mk(
        id: 4,
        name: 'Mess Admin',
        rollNo: 'ADMIN-01',
        hostelBlock: 'Admin Office',
        role: 'admin',
        mealCredits: 0,
        course: 'System Administrator',
        batch: 'Staff',
        semester: 'Full Access',
        pin: _adminDefaultPin,
      ),
    ];
  }

  List<Map<String, dynamic>> _buildDefaultMeals(DateTime now) {
    final today = DateTime(now.year, now.month, now.day);
    final dateKey = DemoSeed.dateKeyFor(today);
    return <Map<String, dynamic>>[
      <String, dynamic>{
        'id': 101,
        'dateKey': dateKey,
        'type': 'breakfast',
        'label': 'Breakfast',
        'cutoffLabel': '6:30 AM',
        'cutoffAt': today.add(const Duration(hours: 6, minutes: 30)).toIso8601String(),
        'menuName': 'Poha, Sprouts & Masala Chai',
        'items': <Map<String, String>>[
          <String, String>{'name': 'Indori Poha & Sev', 'category': 'Main'},
          <String, String>{'name': 'Moong Sprouts Bowl', 'category': 'Protein'},
          <String, String>{'name': 'Masala Chai & Milk', 'category': 'Drink'},
        ],
        'baseExpected': PortionPolicy.demoExpected['breakfast']!,
        'isDemo': true,
      },
      <String, dynamic>{
        'id': 102,
        'dateKey': dateKey,
        'type': 'lunch',
        'label': 'Lunch',
        'cutoffLabel': '10:30 AM',
        'cutoffAt': today.add(const Duration(hours: 10, minutes: 30)).toIso8601String(),
        'menuName': 'Dal Tadka, Jeera Rice & Aloo Gobhi',
        'items': <Map<String, String>>[
          <String, String>{'name': 'Yellow Dal Tadka', 'category': 'Dal'},
          <String, String>{'name': 'Aloo Gobhi Masala', 'category': 'Veg'},
          <String, String>{'name': 'Jeera Rice & Roti', 'category': 'Main'},
          <String, String>{'name': 'Mint Raita', 'category': 'Side'},
        ],
        'baseExpected': PortionPolicy.demoExpected['lunch']!,
        'isDemo': true,
      },
      <String, dynamic>{
        'id': 103,
        'dateKey': dateKey,
        'type': 'snacks',
        'label': 'Snacks',
        'cutoffLabel': '3:00 PM',
        'cutoffAt': today.add(const Duration(hours: 23, minutes: 15)).toIso8601String(),
        'menuName': 'Ginger Chai & Onion Pakode',
        'items': <Map<String, String>>[
          <String, String>{'name': 'Adrak Elaichi Chai', 'category': 'Drink'},
          <String, String>{'name': 'Crispy Onion Pakode', 'category': 'Snack'},
          <String, String>{'name': 'Mint-Coriander Chutney', 'category': 'Side'},
        ],
        'baseExpected': PortionPolicy.demoExpected['snacks']!,
        'isDemo': true,
      },
      <String, dynamic>{
        'id': 104,
        'dateKey': dateKey,
        'type': 'dinner',
        'label': 'Dinner',
        'cutoffLabel': '5:00 PM',
        'cutoffAt': today.add(const Duration(hours: 23, minutes: 45)).toIso8601String(),
        'menuName': 'Dal Mughlai, Kadhai Mushroom & Rice',
        'items': <Map<String, String>>[
          <String, String>{'name': 'Dal Mughlai', 'category': 'Dal'},
          <String, String>{'name': 'Kadhai Mushroom', 'category': 'Veg'},
          <String, String>{'name': 'Steamed Rice & Whole Wheat Roti', 'category': 'Main'},
          <String, String>{'name': 'Papad + Sooji Halwa', 'category': 'Side'},
        ],
        'baseExpected': PortionPolicy.demoExpected['dinner']!,
        'isDemo': true,
      },
    ];
  }

  void _ensureMealsForToday() {
    final todayKey = DemoSeed.dateKeyFor(DateTime.now());
    if (_data['dateKey'] != todayKey) {
      _data['dateKey'] = todayKey;
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final meals = (_data['meals'] as List<dynamic>).cast<Map<String, dynamic>>();
      for (final m in meals) {
        m['dateKey'] = todayKey;
        if (m['type'] == 'dinner') {
          m['cutoffAt'] = today.add(const Duration(hours: 23, minutes: 45)).toIso8601String();
        } else if (m['type'] == 'snacks') {
          m['cutoffAt'] = today.add(const Duration(hours: 23, minutes: 15)).toIso8601String();
        }
      }
    }
  }

  Future<void> _persist() {
    _writeChain = _writeChain.then((_) async {
      await _file.parent.create(recursive: true);
      final tmp = File('${_file.path}.tmp');
      final content = const JsonEncoder.withIndent('  ').convert(_data);
      await tmp.writeAsString(content, flush: true);
      await tmp.rename(_file.path);
    });
    return _writeChain;
  }

  PortionPolicy get policy {
    final p = _data['portionPolicy'] as Map<String, dynamic>;
    return PortionPolicy(
      riceGramsPerStudent: (p['riceGramsPerStudent'] as int?) ?? 124,
      dalGramsPerStudent: (p['dalGramsPerStudent'] as int?) ?? 53,
      vegGramsPerStudent: (p['vegGramsPerStudent'] as int?) ?? 73,
      chaiMlPerStudent: (p['chaiMlPerStudent'] as int?) ?? 150,
      pakodeGramsPerStudent: (p['pakodeGramsPerStudent'] as int?) ?? 65,
    );
  }

  Map<String, Object?> _sanitizeUser(Map<String, dynamic> u) {
    return <String, Object?>{
      'id': u['id'],
      'name': u['name'],
      'rollNo': u['rollNo'],
      'hostelBlock': u['hostelBlock'],
      'role': u['role'],
      'mealCredits': u['mealCredits'],
      'course': u['course'],
      'batch': u['batch'],
      'semester': u['semester'],
      'isActive': u['isActive'] ?? true,
      'isDemo': u['isDemo'] ?? false,
      'createdAt': u['createdAt'],
      'updatedAt': u['updatedAt'],
    };
  }

  List<Map<String, dynamic>> get _users =>
      (_data['users'] as List<dynamic>).cast<Map<String, dynamic>>();

  List<Map<String, dynamic>> get _meals =>
      (_data['meals'] as List<dynamic>).cast<Map<String, dynamic>>();

  List<Map<String, dynamic>> get _optOuts =>
      (_data['activeOptOuts'] as List<dynamic>).cast<Map<String, dynamic>>();

  List<Map<String, dynamic>> get _alerts =>
      (_data['alerts'] as List<dynamic>).cast<Map<String, dynamic>>();

  List<Map<String, dynamic>> get _leftovers =>
      (_data['leftovers'] as List<dynamic>).cast<Map<String, dynamic>>();

  List<Map<String, dynamic>> get _activities =>
      (_data['activities'] as List<dynamic>).cast<Map<String, dynamic>>();

  void _addActivity({
    required int mealId,
    required String eventType,
    required String actorRole,
    required String message,
    required int deltaCount,
  }) {
    final id = _data['nextActivityId'] as int;
    _data['nextActivityId'] = id + 1;
    _activities.insert(0, <String, dynamic>{
      'id': id,
      'mealId': mealId,
      'eventType': eventType,
      'actorRole': actorRole,
      'message': message,
      'deltaCount': deltaCount,
      'createdAt': DateTime.now().toIso8601String(),
    });
    if (_activities.length > 200) {
      _activities.removeRange(200, _activities.length);
    }
  }

  void _emit(String event, {int mealId = 104}) {
    _eventController.add(<String, Object?>{
      'event': event,
      'mealId': mealId,
      'at': DateTime.now().toIso8601String(),
    });
  }

  // ==================== AUTH & USERS ====================

  Map<String, Object?>? authenticateByRollNo({
    required String rollNo,
    required String pin,
  }) {
    final needle = rollNo.trim().toUpperCase();
    for (final u in _users) {
      if ((u['rollNo'] as String).toUpperCase() == needle) {
        if (u['isActive'] == false) {
          throw StateError('Account is disabled. Contact Mess Admin.');
        }
        if (AuthCrypto.verifyPin(pin, u['pinSalt'] as String, u['pinHash'] as String)) {
          return _sanitizeUser(u);
        }
        return null;
      }
    }
    return null;
  }

  Map<String, Object?>? authenticateDemoRole(String role, String pin) {
    final normalized = role.trim().toLowerCase();
    for (final u in _users) {
      if (u['role'] == normalized && u['isActive'] != false) {
        if (pin.isEmpty && demoMode && normalized != 'admin') {
          return _sanitizeUser(u);
        }
        if (AuthCrypto.verifyPin(pin, u['pinSalt'] as String, u['pinHash'] as String)) {
          return _sanitizeUser(u);
        }
      }
    }
    return null;
  }

  Map<String, Object?>? getUserById(int id) {
    for (final u in _users) {
      if (u['id'] == id) return _sanitizeUser(u);
    }
    return null;
  }

  List<Map<String, Object?>> listUsers({String? search, String? role}) {
    final q = (search ?? '').trim().toLowerCase();
    final r = (role ?? '').trim().toLowerCase();
    return _users.where((u) {
      if (r.isNotEmpty && r != 'all' && u['role'] != r) return false;
      if (q.isNotEmpty) {
        final blob = '${u['name']} ${u['rollNo']} ${u['hostelBlock']} ${u['course']}'.toLowerCase();
        if (!blob.contains(q)) return false;
      }
      return true;
    }).map(_sanitizeUser).toList(growable: false);
  }

  Future<Map<String, Object?>> registerUser({
    required String name,
    required String rollNo,
    required String hostelBlock,
    required String role,
    required String pin,
    int mealCredits = 30,
    String course = 'General',
    String batch = '2026 - 2030',
    String semester = '1st Semester',
    required String actorRole,
  }) async {
    final cleanName = name.trim();
    final cleanRoll = rollNo.trim().toUpperCase();
    final cleanRole = role.trim().toLowerCase();
    final cleanPin = pin.trim();

    if (cleanName.length < 2) {
      throw ArgumentError('Name must be at least 2 characters.');
    }
    if (cleanRoll.length < 3) {
      throw ArgumentError('Roll / Staff ID must be at least 3 characters.');
    }
    if (!<String>{'student', 'kitchen', 'warden', 'admin'}.contains(cleanRole)) {
      throw ArgumentError('Invalid role. Choose student, kitchen, warden, or admin.');
    }
    if (cleanPin.length < 4) {
      throw ArgumentError('PIN must be at least 4 digits/characters.');
    }
    for (final existing in _users) {
      if ((existing['rollNo'] as String).toUpperCase() == cleanRoll) {
        throw StateError('Roll / Staff ID "$cleanRoll" is already registered.');
      }
    }

    final id = _data['nextUserId'] as int;
    _data['nextUserId'] = id + 1;
    final salt = AuthCrypto.generateSalt();
    final nowIso = DateTime.now().toIso8601String();
    final user = <String, dynamic>{
      'id': id,
      'name': cleanName,
      'rollNo': cleanRoll,
      'hostelBlock': hostelBlock.trim().isEmpty ? 'Hostel Block B' : hostelBlock.trim(),
      'role': cleanRole,
      'mealCredits': mealCredits.clamp(0, 120),
      'course': course.trim().isEmpty ? 'B.Tech' : course.trim(),
      'batch': batch.trim().isEmpty ? '2026 - 2030' : batch.trim(),
      'semester': semester.trim().isEmpty ? '1st Semester' : semester.trim(),
      'isActive': true,
      'isDemo': false,
      'pinSalt': salt,
      'pinHash': AuthCrypto.hashPin(cleanPin, salt),
      'createdAt': nowIso,
      'updatedAt': nowIso,
    };

    _users.insert(0, user);
    _addActivity(
      mealId: 104,
      eventType: 'user_registered',
      actorRole: actorRole,
      message: 'Registered new $cleanRole: $cleanName ($cleanRoll).',
      deltaCount: 0,
    );
    await _persist();
    _emit('user_registered');
    return _sanitizeUser(user);
  }

  Future<Map<String, Object?>> updateUser({
    required int userId,
    String? name,
    String? hostelBlock,
    String? role,
    int? mealCredits,
    String? course,
    String? batch,
    String? semester,
    bool? isActive,
    String? newPin,
    required String actorRole,
  }) async {
    final idx = _users.indexWhere((u) => u['id'] == userId);
    if (idx == -1) throw ArgumentError('User not found.');
    final u = _users[idx];

    if (name != null && name.trim().length >= 2) u['name'] = name.trim();
    if (hostelBlock != null && hostelBlock.trim().isNotEmpty) {
      u['hostelBlock'] = hostelBlock.trim();
    }
    if (role != null && <String>{'student', 'kitchen', 'warden', 'admin'}.contains(role)) {
      u['role'] = role;
    }
    if (mealCredits != null) u['mealCredits'] = mealCredits.clamp(0, 120);
    if (course != null) u['course'] = course.trim();
    if (batch != null) u['batch'] = batch.trim();
    if (semester != null) u['semester'] = semester.trim();
    if (isActive != null) u['isActive'] = isActive;
    if (newPin != null && newPin.trim().length >= 4) {
      final salt = AuthCrypto.generateSalt();
      u['pinSalt'] = salt;
      u['pinHash'] = AuthCrypto.hashPin(newPin.trim(), salt);
    }
    u['updatedAt'] = DateTime.now().toIso8601String();

    _addActivity(
      mealId: 104,
      eventType: 'user_updated',
      actorRole: actorRole,
      message: 'Updated account ${u['name']} (${u['rollNo']}).',
      deltaCount: 0,
    );
    await _persist();
    _emit('user_updated');
    return _sanitizeUser(u);
  }

  Future<void> deleteUser({
    required int userId,
    required int requesterId,
    required String actorRole,
  }) async {
    if (userId == requesterId) {
      throw StateError('You cannot delete your own active admin account.');
    }
    final idx = _users.indexWhere((u) => u['id'] == userId);
    if (idx == -1) throw ArgumentError('User not found.');
    final removed = _users.removeAt(idx);
    _optOuts.removeWhere((o) => o['studentId'] == userId);
    _addActivity(
      mealId: 104,
      eventType: 'user_deleted',
      actorRole: actorRole,
      message: 'Removed user ${removed['name']} (${removed['rollNo']}).',
      deltaCount: 0,
    );
    await _persist();
    _emit('user_deleted');
  }

  // ==================== MEALS & AGENT ENGINE ====================

  Map<String, dynamic> _findMeal(int mealId) {
    return _meals.firstWhere(
      (m) => m['id'] == mealId,
      orElse: () => _meals.last,
    );
  }

  int _activeOptOutCountFor(int mealId) =>
      _optOuts.where((o) => o['mealId'] == mealId && o['undoneAt'] == null).length;

  ComputedMealPlan _computePlanForMeal(Map<String, dynamic> meal, {int? overrideStudents}) {
    final mealId = meal['id'] as int;
    final mealType = meal['type'] as String;
    final baseExpected = overrideStudents ?? (meal['baseExpected'] as int);
    final activeOptOuts = overrideStudents != null ? 0 : _activeOptOutCountFor(mealId);
    final versions = _data['planVersions'] as Map<String, dynamic>;
    final version = (versions['$mealId'] as int?) ?? 1;
    final guards = _data['guardStates'] as Map<String, dynamic>;
    final guard = guards['$mealId'] as Map<String, dynamic>?;

    final computed = planService.computePlan(
      mealType: mealType,
      baseExpected: baseExpected,
      activeOptOuts: activeOptOuts,
      baselineOptOuts: PortionPolicy.demoSevenDayBaselineOptOuts[mealType] ?? 14,
      silentNonResponderEstimate:
          PortionPolicy.demoSilentNonResponderEstimate[mealType] ?? 8,
      currentVersion: version - 1,
      overridePolicy: policy,
    );

    if (guard != null && guard['status'] == 'review_required') {
      return ComputedMealPlan(
        mealType: computed.mealType,
        planVersion: computed.planVersion,
        baseExpected: computed.baseExpected,
        effectiveExpected: computed.effectiveExpected,
        candidateExpected: computed.candidateExpected,
        activeOptOutCount: computed.activeOptOutCount,
        silentNonResponderEstimate: computed.silentNonResponderEstimate,
        predictedExpected: computed.predictedExpected,
        riceGrams: computed.riceGrams,
        dalGrams: computed.dalGrams,
        vegGrams: computed.vegGrams,
        chaiMl: computed.chaiMl,
        pakodeGrams: computed.pakodeGrams,
        ricePerStudentGrams: computed.ricePerStudentGrams,
        dalPerStudentGrams: computed.dalPerStudentGrams,
        vegPerStudentGrams: computed.vegPerStudentGrams,
        pakkaBatchStudents: computed.pakkaBatchStudents,
        topUpBoundStudents: computed.topUpBoundStudents,
        guardStatus: AnomalyGuard.statusReviewRequired,
        guardMessage: (guard['message'] as String?) ?? AnomalyGuard.safetyHoldMessage,
        baselineOptOuts: (guard['baselineOptOuts'] as int?) ?? computed.baselineOptOuts,
        spikePercent: (guard['spikePercent'] as int?) ?? 157,
      );
    }

    return computed;
  }

  Map<String, Object?> _prepSheetJson(Map<String, dynamic> meal, ComputedMealPlan plan) {
    final mealId = meal['id'] as int;
    return <String, Object?>{
      'mealId': mealId,
      'mealType': plan.mealType,
      'menuName': meal['menuName'],
      'planVersion': plan.planVersion,
      'effectiveExpected': plan.effectiveExpected,
      'activeOptOuts': plan.activeOptOutCount,
      'riceGrams': plan.riceGrams,
      'dalGrams': plan.dalGrams,
      'vegGrams': plan.vegGrams,
      'chaiMl': plan.chaiMl,
      'pakodeGrams': plan.pakodeGrams,
      'ricePerStudentGrams': plan.ricePerStudentGrams,
      'dalPerStudentGrams': plan.dalPerStudentGrams,
      'vegPerStudentGrams': plan.vegPerStudentGrams,
      'pakkaBatchStudents': plan.pakkaBatchStudents,
      'topUpBoundStudents': plan.topUpBoundStudents,
      'guardStatus': plan.guardStatus,
      'guardMessage': plan.guardMessage,
      'spokenHindiLine': planService.buildHindiPrepSentence(plan),
      'isSnacks': plan.mealType == 'snacks',
    };
  }

  Map<String, Object?> buildSnapshot({int mealId = 104, int studentId = 1}) {
    final meal = _findMeal(mealId);
    final resolvedId = meal['id'] as int;
    final plan = _computePlanForMeal(meal);
    final now = DateTime.now();

    final optedOut = _optOuts.any(
      (o) => o['studentId'] == studentId && o['mealId'] == resolvedId && o['undoneAt'] == null,
    );

    final slots = _meals.map((m) {
      final cutoff = DateTime.parse(m['cutoffAt'] as String);
      final isOpen = now.isBefore(cutoff);
      final minsLeft = cutoff.difference(now).inMinutes;
      final hoursLabel = !isOpen
          ? 'Closed'
          : (minsLeft >= 60 ? '${(minsLeft / 60).round()} hrs left' : '$minsLeft min left');
      return <String, Object?>{
        'mealId': m['id'],
        'type': m['type'],
        'label': m['label'],
        'cutoffLabel': m['cutoffLabel'],
        'cutoffAt': m['cutoffAt'],
        'menuName': m['menuName'],
        'items': m['items'],
        'baseExpected': m['baseExpected'],
        'isOpen': isOpen,
        'hoursRemainingLabel': hoursLabel,
      };
    }).toList(growable: false);

    return <String, Object?>{
      'dateKey': meal['dateKey'],
      'mealId': resolvedId,
      'mealType': meal['type'],
      'menuName': meal['menuName'],
      'cutoffAt': meal['cutoffAt'],
      'studentOptedOut': optedOut,
      'slots': slots,
      'prepSheet': _prepSheetJson(meal, plan),
      'predictedExpectedDemoLogic': plan.predictedExpected,
      'silentNonResponderEstimate': plan.silentNonResponderEstimate,
      'alerts': _alerts.take(20).toList(growable: false),
      'activityFeed': _activities.take(30).toList(growable: false),
      'isDemo': true,
      'syncedAt': now.toIso8601String(),
    };
  }

  Map<String, Object?> getPrepSheet(int mealId) {
    final meal = _findMeal(mealId);
    return _prepSheetJson(meal, _computePlanForMeal(meal));
  }

  Map<String, Object?> getWhatIf({required int mealId, required int students}) {
    final meal = _findMeal(mealId);
    return _prepSheetJson(meal, _computePlanForMeal(meal, overrideStudents: students.clamp(0, 2000)));
  }

  Future<Map<String, Object?>> toggleOptOut({
    required int studentId,
    required int mealId,
    required String action,
    String? idempotencyKey,
  }) async {
    final meal = _findMeal(mealId);
    final resolvedId = meal['id'] as int;
    final cutoff = DateTime.parse(meal['cutoffAt'] as String);
    if (DateTime.now().isAfter(cutoff)) {
      throw StateError('Cutoff passed. Opt-out and undo are locked for this meal.');
    }

    final keys = (_data['idempotencyKeys'] as List<dynamic>).cast<String>();
    if (idempotencyKey != null && keys.contains(idempotencyKey)) {
      return buildSnapshot(mealId: resolvedId, studentId: studentId);
    }

    final existingIdx = _optOuts.indexWhere(
      (o) => o['studentId'] == studentId && o['mealId'] == resolvedId && o['undoneAt'] == null,
    );
    final normalized = action.trim().toLowerCase();
    var delta = 0;

    if (normalized == 'opt_out' || normalized == 'skip') {
      if (existingIdx == -1) {
        _optOuts.add(<String, dynamic>{
          'studentId': studentId,
          'mealId': resolvedId,
          'createdAt': DateTime.now().toIso8601String(),
          'undoneAt': null,
          'idempotencyKey': idempotencyKey,
        });
        delta = -1;
      }
    } else if (normalized == 'undo' || normalized == 'eat') {
      if (existingIdx != -1) {
        _optOuts[existingIdx]['undoneAt'] = DateTime.now().toIso8601String();
        delta = 1;
      }
    } else {
      throw ArgumentError('Action must be opt_out or undo.');
    }

    if (idempotencyKey != null) {
      keys.add(idempotencyKey);
      if (keys.length > 500) keys.removeRange(0, keys.length - 500);
    }

    if (delta != 0) {
      final versions = _data['planVersions'] as Map<String, dynamic>;
      versions['$resolvedId'] = ((versions['$resolvedId'] as int?) ?? 1) + 1;
      final plan = _computePlanForMeal(meal);
      final user = getUserById(studentId);
      final who = user != null ? user['name'] : 'Student #$studentId';
      _addActivity(
        mealId: resolvedId,
        eventType: delta < 0 ? 'opt_out' : 'undo_opt_out',
        actorRole: 'student',
        message: delta < 0
            ? '$who skipped ${meal['label']}. Kitchen updated to ${plan.effectiveExpected}.'
            : '$who restored ${meal['label']}. Kitchen updated to ${plan.effectiveExpected}.',
        deltaCount: delta,
      );
      await _persist();
      _emit('opt_out_changed', mealId: resolvedId);
    }

    return buildSnapshot(mealId: resolvedId, studentId: studentId);
  }

  Future<Map<String, Object?>> recordLeftover({
    required int mealId,
    required String dish,
    required int leftoverGrams,
  }) async {
    final rec = leftoverLearning.evaluate(
      dish: dish,
      leftoverGrams: leftoverGrams,
      currentPolicy: policy,
    );
    final id = _data['nextLeftoverId'] as int;
    _data['nextLeftoverId'] = id + 1;
    final entry = <String, dynamic>{
      'id': id,
      'mealId': mealId,
      'dish': rec.dish,
      'displayDish': rec.displayDish,
      'leftoverGrams': rec.leftoverGrams,
      'previousPortionGrams': rec.previousPortionGrams,
      'suggestedPortionGrams': rec.suggestedPortionGrams,
      'changed': rec.changed,
      'reason': rec.reason,
      'createdAt': DateTime.now().toIso8601String(),
    };
    _leftovers.insert(0, entry);
    _addActivity(
      mealId: mealId,
      eventType: 'leftover_logged',
      actorRole: 'kitchen',
      message:
          '${rec.displayDish} leftover ${PortionPolicy.kgLabel(rec.leftoverGrams)} kg → next suggestion ${rec.suggestedPortionGrams} g/student.',
      deltaCount: 0,
    );
    await _persist();
    _emit('leftover_logged', mealId: mealId);
    return entry;
  }

  Future<Map<String, Object?>> triggerAnomalyDemo({required int mealId}) async {
    final meal = _findMeal(mealId);
    final resolvedId = meal['id'] as int;
    final baseline = PortionPolicy.demoSevenDayBaselineOptOuts[meal['type']] ?? 14;
    const spikePercent = 157;

    final guards = _data['guardStates'] as Map<String, dynamic>;
    guards['$resolvedId'] = <String, dynamic>{
      'status': AnomalyGuard.statusReviewRequired,
      'message': AnomalyGuard.safetyHoldMessage,
      'baselineOptOuts': baseline,
      'spikePercent': spikePercent,
    };

    final alertId = _data['nextAlertId'] as int;
    _data['nextAlertId'] = alertId + 1;
    _alerts.insert(0, <String, dynamic>{
      'id': 'alert-$alertId',
      'mealId': resolvedId,
      'type': 'opt_out_spike',
      'severity': 'warning',
      'message': AnomalyGuard.safetyHoldMessage,
      'status': 'review_required',
      'baselineOptOuts': baseline,
      'observedOptOuts': baseline + 22,
      'spikePercent': spikePercent,
      'createdAt': DateTime.now().toIso8601String(),
    });

    final versions = _data['planVersions'] as Map<String, dynamic>;
    versions['$resolvedId'] = ((versions['$resolvedId'] as int?) ?? 1) + 1;
    _addActivity(
      mealId: resolvedId,
      eventType: 'anomaly_hold',
      actorRole: 'agent',
      message: AnomalyGuard.safetyHoldMessage,
      deltaCount: 0,
    );
    await _persist();
    _emit('anomaly_hold', mealId: resolvedId);
    return buildSnapshot(mealId: resolvedId);
  }

  Future<Map<String, Object?>> clearAnomalyHold({required int mealId}) async {
    final guards = _data['guardStates'] as Map<String, dynamic>;
    guards.remove('$mealId');
    for (final a in _alerts) {
      if (a['mealId'] == mealId) a['status'] = 'reviewed';
    }
    _addActivity(
      mealId: mealId,
      eventType: 'anomaly_reviewed',
      actorRole: 'admin',
      message: 'Admin cleared safety hold for meal #$mealId.',
      deltaCount: 0,
    );
    await _persist();
    _emit('anomaly_reviewed', mealId: mealId);
    return buildSnapshot(mealId: mealId);
  }

  Future<Map<String, Object?>> createVoiceProposal({
    required int mealId,
    required String transcript,
  }) async {
    final parsed = planService.parseCorrectionTranscript(transcript);
    final proposalId = 'vp-${DateTime.now().microsecondsSinceEpoch}';
    final proposal = <String, dynamic>{
      'proposalId': proposalId,
      'mealId': mealId,
      'transcript': parsed.transcript,
      'parsedIntent': parsed.intent,
      'targetDish': parsed.targetDish,
      'proposedValue': parsed.proposedValue,
      'displaySummary': parsed.summary,
      'isSupported': parsed.isSupported,
      'status': parsed.isSupported ? 'pending' : 'rejected',
      'errorMessage': parsed.retryPrompt,
      'createdAt': DateTime.now().toIso8601String(),
    };
    if (parsed.isSupported) {
      final list = (_data['voiceProposals'] as List<dynamic>).cast<Map<String, dynamic>>();
      list.insert(0, proposal);
      await _persist();
    }
    return proposal;
  }

  Future<Map<String, Object?>> confirmVoiceProposal(String proposalId) async {
    final list = (_data['voiceProposals'] as List<dynamic>).cast<Map<String, dynamic>>();
    final idx = list.indexWhere((p) => p['proposalId'] == proposalId);
    if (idx == -1) throw ArgumentError('Voice proposal not found.');
    final proposal = list[idx];
    final mealId = proposal['mealId'] as int;

    if (proposal['status'] == 'confirmed') {
      return buildSnapshot(mealId: mealId);
    }

    final meal = _findMeal(mealId);
    final activeOptOuts = _activeOptOutCountFor(mealId);
    if (proposal['parsedIntent'] == 'student_count') {
      meal['baseExpected'] = (proposal['proposedValue'] as int) + activeOptOuts;
    } else if (proposal['parsedIntent'] == 'dish_correction') {
      final currentCount = ((meal['baseExpected'] as int) - activeOptOuts).clamp(1, 2000);
      final perStudent =
          ((proposal['proposedValue'] as int) / currentCount).round().clamp(40, 400);
      final p = _data['portionPolicy'] as Map<String, dynamic>;
      switch (proposal['targetDish']) {
        case 'rice':
          p['riceGramsPerStudent'] = perStudent;
        case 'dal':
          p['dalGramsPerStudent'] = perStudent;
        default:
          p['vegGramsPerStudent'] = perStudent;
      }
    }

    proposal['status'] = 'confirmed';
    proposal['confirmedAt'] = DateTime.now().toIso8601String();
    final versions = _data['planVersions'] as Map<String, dynamic>;
    versions['$mealId'] = ((versions['$mealId'] as int?) ?? 1) + 1;
    _addActivity(
      mealId: mealId,
      eventType: 'voice_confirm',
      actorRole: 'kitchen',
      message: 'Voice correction confirmed: ${proposal['displaySummary']}.',
      deltaCount: 0,
    );
    await _persist();
    _emit('voice_confirm', mealId: mealId);
    return buildSnapshot(mealId: mealId);
  }

  Map<String, Object?> getWardenSummary({String range = '7d'}) {
    final rows = DemoSeed.sevenDaySummaryGrams(DateTime.now());
    final totalFourMeals = _meals.fold<int>(
      0,
      (sum, m) => sum + _computePlanForMeal(m).effectiveExpected,
    );
    final dinnerPlan = _computePlanForMeal(_findMeal(104));

    return <String, Object?>{
      'range': range,
      'isDemo': true,
      'totalStudentsFourMeals': totalFourMeals,
      'foodSavedGrams': 18500,
      'foodWastedGrams': 6200,
      'foodLeftoverGrams': 12300,
      'foodPreparedGrams': 256800,
      'foodConsumedGrams': 238300,
      'predictionAccuracyPercent': 99,
      'predictedStudents': dinnerPlan.effectiveExpected,
      'actualStudentsDemo': 338,
      'trendPoints': rows,
      'recommendations': _leftovers.take(20).toList(growable: false),
      'alerts': _alerts.take(20).toList(growable: false),
    };
  }

  Future<Map<String, Object?>> updateMeal({
    required int mealId,
    int? baseExpected,
    String? menuName,
    String? cutoffLabel,
    String? cutoffAtIso,
  }) async {
    final meal = _findMeal(mealId);
    if (baseExpected != null) meal['baseExpected'] = baseExpected.clamp(0, 5000);
    if (menuName != null && menuName.trim().isNotEmpty) meal['menuName'] = menuName.trim();
    if (cutoffLabel != null && cutoffLabel.trim().isNotEmpty) {
      meal['cutoffLabel'] = cutoffLabel.trim();
    }
    if (cutoffAtIso != null && DateTime.tryParse(cutoffAtIso) != null) {
      meal['cutoffAt'] = cutoffAtIso;
    }
    final versions = _data['planVersions'] as Map<String, dynamic>;
    versions['$mealId'] = ((versions['$mealId'] as int?) ?? 1) + 1;
    _addActivity(
      mealId: mealId,
      eventType: 'meal_updated',
      actorRole: 'admin',
      message: 'Admin updated ${meal['label']} (base ${meal['baseExpected']}, cutoff ${meal['cutoffLabel']}).',
      deltaCount: 0,
    );
    await _persist();
    _emit('meal_updated', mealId: mealId);
    return buildSnapshot(mealId: mealId);
  }

  Future<Map<String, Object?>> updatePortions({
    int? riceGramsPerStudent,
    int? dalGramsPerStudent,
    int? vegGramsPerStudent,
    int? chaiMlPerStudent,
    int? pakodeGramsPerStudent,
  }) async {
    final p = _data['portionPolicy'] as Map<String, dynamic>;
    if (riceGramsPerStudent != null) p['riceGramsPerStudent'] = riceGramsPerStudent.clamp(60, 400);
    if (dalGramsPerStudent != null) p['dalGramsPerStudent'] = dalGramsPerStudent.clamp(20, 250);
    if (vegGramsPerStudent != null) p['vegGramsPerStudent'] = vegGramsPerStudent.clamp(30, 300);
    if (chaiMlPerStudent != null) p['chaiMlPerStudent'] = chaiMlPerStudent.clamp(50, 400);
    if (pakodeGramsPerStudent != null) {
      p['pakodeGramsPerStudent'] = pakodeGramsPerStudent.clamp(20, 200);
    }
    _addActivity(
      mealId: 104,
      eventType: 'policy_updated',
      actorRole: 'admin',
      message:
          'Admin updated portion policy (rice ${p['riceGramsPerStudent']}g, dal ${p['dalGramsPerStudent']}g, veg ${p['vegGramsPerStudent']}g).',
      deltaCount: 0,
    );
    await _persist();
    _emit('policy_updated');
    return Map<String, Object?>.from(p);
  }

  Map<String, Object?> getAdminOverview({required bool gnaniConfigured}) {
    final counts = <String, int>{'student': 0, 'kitchen': 0, 'warden': 0, 'admin': 0};
    var activeCount = 0;
    for (final u in _users) {
      final role = u['role'] as String;
      counts[role] = (counts[role] ?? 0) + 1;
      if (u['isActive'] != false) activeCount++;
    }
    final activeOptOutsTotal =
        _optOuts.where((o) => o['undoneAt'] == null).length;
    final dinnerPlan = _computePlanForMeal(_findMeal(104));

    return <String, Object?>{
      'totalUsers': _users.length,
      'activeUsers': activeCount,
      'byRole': counts,
      'dinnerExpected': dinnerPlan.effectiveExpected,
      'dinnerPlanVersion': dinnerPlan.planVersion,
      'dinnerGuardStatus': dinnerPlan.guardStatus,
      'activeOptOutsTotal': activeOptOutsTotal,
      'openAlertsCount': _alerts.where((a) => a['status'] == 'review_required').length,
      'leftoversCount': _leftovers.length,
      'portionPolicy': Map<String, Object?>.from(_data['portionPolicy'] as Map),
      'gnaniConfigured': gnaniConfigured,
      'demoMode': demoMode,
      'dateKey': _data['dateKey'],
      'meals': _meals.map((m) {
        final plan = _computePlanForMeal(m);
        return <String, Object?>{
          ...m,
          'effectiveExpected': plan.effectiveExpected,
          'activeOptOuts': plan.activeOptOutCount,
          'guardStatus': plan.guardStatus,
        };
      }).toList(growable: false),
      'alerts': _alerts.take(20).toList(growable: false),
      'leftovers': _leftovers.take(20).toList(growable: false),
      'activities': _activities.take(30).toList(growable: false),
    };
  }

  Future<void> resetDemo({bool keepCustomUsers = true}) async {
    _seedFresh(keepUsers: keepCustomUsers);
    await _persist();
    _emit('demo_reset');
  }
}
