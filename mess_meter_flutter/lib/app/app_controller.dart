import 'dart:async';
import 'package:flutter/foundation.dart';
import '../data/mess_repository.dart';
import '../data/offline_cache.dart';
import '../data/voice_audio_player.dart';
import '../domain/meal_state.dart';

/// Shared application state controller — SINGLE source of truth across
/// Student, Kitchen, and Warden views. Individual screens NEVER hold separate
/// mutable copies of expected count or gram weights.
class AppController extends ChangeNotifier {
  AppController({
    required MessRepository repository,
    OfflineCache? cache,
    VoiceAudioPlayer? audioPlayer,
    Future<void> Function(String audioBase64)? onPlayAudioBase64,
  })  : _repository = repository,
        _cache = cache ?? OfflineCache(),
        _audioPlayer = audioPlayer,
        _onPlayAudioBase64 = onPlayAudioBase64;

  final MessRepository _repository;
  final OfflineCache _cache;
  VoiceAudioPlayer? _audioPlayer;
  final Future<void> Function(String audioBase64)? _onPlayAudioBase64;

  SessionUser? _currentUser;
  MealSnapshot? _snapshot;
  WardenSummary? _wardenSummary;
  PrepSheet? _whatIfSheet;
  int _whatIfStudents = 342;
  int _selectedMealId = 104; // Dinner default

  SyncMode _syncMode = SyncMode.liveStream;
  UiViewState _viewState = UiViewState.ready;
  String? _bannerNotice;
  VoiceSpeakResponse? _lastVoiceSpeak;
  VoiceProposal? _pendingProposal;
  LearningRecommendation? _lastLeftoverRec;
  String? _voiceError;
  bool _simulateVoiceFailure = false;
  bool _isBusy = false;

  StreamSubscription<MealSnapshot>? _streamSub;
  Timer? _pollingTimer;

  // Getters
  SessionUser? get currentUser => _currentUser;
  MealSnapshot? get snapshot => _snapshot;
  WardenSummary? get wardenSummary => _wardenSummary;
  PrepSheet? get whatIfSheet => _whatIfSheet;
  int get whatIfStudents => _whatIfStudents;
  int get selectedMealId => _selectedMealId;
  SyncMode get syncMode => _syncMode;
  UiViewState get viewState => _viewState;
  String? get bannerNotice => _bannerNotice;
  VoiceSpeakResponse? get lastVoiceSpeak => _lastVoiceSpeak;
  VoiceProposal? get pendingProposal => _pendingProposal;
  LearningRecommendation? get lastLeftoverRec => _lastLeftoverRec;
  String? get voiceError => _voiceError;
  bool get simulateVoiceFailure => _simulateVoiceFailure;
  bool get isBusy => _isBusy;
  int get queuedOfflineActions => _cache.pendingActions.length;

  Future<void> login(UserRole role, {String pin = ''}) async {
    _isBusy = true;
    _bannerNotice = null;
    notifyListeners();
    try {
      _currentUser = await _repository.seededLogin(role: role, pin: pin);
      await _loadInitialData();
      _startSync();
    } catch (e) {
      _bannerNotice = 'Sign-in failed. Using safe retry prompt.';
    } finally {
      _isBusy = false;
      notifyListeners();
    }
  }

  void switchRole(UserRole role) {
    login(role);
  }

  void logout() {
    _stopSync();
    _currentUser = null;
    _pendingProposal = null;
    _voiceError = null;
    notifyListeners();
  }

  Future<void> _loadInitialData() async {
    final studentId = _currentUser?.id ?? 1;
    final snap = await _repository.getTodayMeal(
      mealId: _selectedMealId,
      studentId: studentId,
    );
    _snapshot = snap;
    _cache.saveSnapshot(snap);
    _wardenSummary = await _repository.getWardenSummary();
    _whatIfSheet = await _repository.getWhatIf(
      mealId: _selectedMealId,
      students: _whatIfStudents,
    );
    _viewState = UiViewState.ready;
  }

  void _startSync() {
    _stopSync();
    if (_syncMode == SyncMode.offline) return;

    if (_syncMode == SyncMode.pollingFallback) {
      _startPolling();
      return;
    }

    // Separate error boundary for real-time stream.
    try {
      _streamSub = _repository
          .watchTodayMeal(
            mealId: _selectedMealId,
            studentId: _currentUser?.id ?? 1,
          )
          .listen(
        (snap) {
          _snapshot = snap;
          _cache.saveSnapshot(snap);
          notifyListeners();
        },
        onError: (_) {
          _syncMode = SyncMode.pollingFallback;
          _bannerNotice = 'Live stream interrupted — switched to 1.5s polling.';
          _startPolling();
          notifyListeners();
        },
      );
    } catch (_) {
      _syncMode = SyncMode.pollingFallback;
      _startPolling();
    }
  }

  void _startPolling() {
    _pollingTimer?.cancel();
    _pollingTimer = Timer.periodic(const Duration(milliseconds: 1500), (_) async {
      if (_syncMode == SyncMode.offline) return;
      try {
        final snap = await _repository.getTodayMeal(
          mealId: _selectedMealId,
          studentId: _currentUser?.id ?? 1,
        );
        _snapshot = snap;
        _cache.saveSnapshot(snap);
        notifyListeners();
      } catch (_) {
        _syncMode = SyncMode.stale;
        _bannerNotice = 'Showing last-known snapshot while reconnecting.';
        notifyListeners();
      }
    });
  }

  void _stopSync() {
    _streamSub?.cancel();
    _streamSub = null;
    _pollingTimer?.cancel();
    _pollingTimer = null;
  }

  Future<void> selectMeal(int mealId) async {
    _selectedMealId = mealId;
    _pendingProposal = null;
    _voiceError = null;
    _lastVoiceSpeak = null;
    if (_syncMode == SyncMode.offline) {
      notifyListeners();
      return;
    }
    await _loadInitialData();
    _startSync();
    notifyListeners();
  }

  Future<void> toggleStudentOptOut() async {
    final snap = _snapshot;
    if (snap == null) return;
    final action = snap.studentOptedOut ? 'undo' : 'opt_out';
    final key = 'opt-${_currentUser?.id ?? 1}-${snap.mealId}-$action-${DateTime.now().millisecondsSinceEpoch}';

    if (_syncMode == SyncMode.offline) {
      _cache.enqueue(
        PendingOptOutAction(
          studentId: _currentUser?.id ?? 1,
          mealId: snap.mealId,
          action: action,
          idempotencyKey: key,
          queuedAt: DateTime.now(),
        ),
      );
      _bannerNotice = 'Offline mode: action queued safely. Will sync when online.';
      notifyListeners();
      return;
    }

    try {
      final updated = await _repository.toggleOptOut(
        studentId: _currentUser?.id ?? 1,
        mealId: snap.mealId,
        action: action,
        idempotencyKey: key,
      );
      _snapshot = updated;
      _cache.saveSnapshot(updated);
      _wardenSummary = await _repository.getWardenSummary();
      _bannerNotice = action == 'opt_out'
          ? 'Opt-out saved. Kitchen count updated to ${updated.prepSheet.effectiveExpected}.'
          : 'Restored! Kitchen count updated to ${updated.prepSheet.effectiveExpected}.';
    } catch (e) {
      _bannerNotice = e.toString().replaceFirst('Bad state: ', '');
    }
    notifyListeners();
  }

  Future<void> triggerSunao() async {
    _voiceError = null;
    final mealId = _snapshot?.mealId ?? _selectedMealId;
    debugPrint(
      '[Sunao][Ctrl] triggerSunao mealId=$mealId '
      'repo=${_repository.runtimeType} syncMode=$_syncMode '
      'simulateVoiceFailure=$_simulateVoiceFailure',
    );
    try {
      final res = await _repository.speakPrepSheet(
        mealId: mealId,
        simulateFailure: _simulateVoiceFailure || _syncMode == SyncMode.offline,
      );
      _lastVoiceSpeak = res;
      if (res.isFallback) {
        _voiceError = res.notice;
      }
      debugPrint(
        '[Sunao][Ctrl] response source=${res.source} isFallback=${res.isFallback} '
        'audioBase64Len=${res.audioBase64?.length ?? 0} notice=${res.notice}',
      );
      notifyListeners();

      final audioBase64 = res.audioBase64?.trim();
      if (!res.isFallback && audioBase64 != null && audioBase64.isNotEmpty) {
        try {
          if (_onPlayAudioBase64 != null) {
            await _onPlayAudioBase64(audioBase64);
          } else {
            final player = _audioPlayer ??= VoiceAudioPlayer();
            await player.playBase64(
              audioBase64,
              onPlaybackError: (err) {
                debugPrint('[Sunao][Ctrl] async playback error=$err');
                _voiceError =
                    'Audio playback unavailable. Read the Hindi line below.';
                notifyListeners();
              },
            );
          }
        } catch (e, st) {
          debugPrint('[Sunao][Ctrl] playback error=$e\n$st');
          _voiceError =
              'Audio playback unavailable. Read the Hindi line below.';
          notifyListeners();
        }
      } else {
        debugPrint('[Sunao][Ctrl] skipping playback (isFallback=${res.isFallback}, hasAudio=${audioBase64 != null && audioBase64.isNotEmpty})');
      }
    } catch (e, st) {
      debugPrint('[Sunao][Ctrl] speakPrepSheet error=$e\n$st');
      final fallbackPrep = _snapshot?.prepSheet;
      if (fallbackPrep != null) {
        _lastVoiceSpeak = VoiceSpeakResponse(
          text: fallbackPrep.spokenHindiLine,
          source: 'text_fallback',
          isFallback: true,
          notice: 'Voice synthesis unavailable. Read the Hindi line below.',
        );
      }
      _voiceError = 'Voice synthesis unavailable. Read the Hindi line below.';
      notifyListeners();
    }
  }

  Future<void> submitVoiceCorrection(String transcript) async {
    _voiceError = null;
    _pendingProposal = null;
    try {
      final proposal = await _repository.transcribeCorrection(
        mealId: _snapshot?.mealId ?? _selectedMealId,
        transcriptInput: transcript,
      );
      if (!proposal.isSupported) {
        _voiceError = proposal.errorMessage;
      } else {
        _pendingProposal = proposal;
      }
    } catch (_) {
      _voiceError = 'Voice service failed safely. Kitchen plan unchanged.';
    }
    notifyListeners();
  }

  Future<void> confirmVoiceProposal() async {
    final proposal = _pendingProposal;
    if (proposal == null) return;
    try {
      final updated = await _repository.confirmCorrection(
        proposalId: proposal.proposalId,
      );
      _snapshot = updated;
      _cache.saveSnapshot(updated);
      _wardenSummary = await _repository.getWardenSummary();
      _pendingProposal = null;
      _bannerNotice = 'Correction confirmed: ${proposal.displaySummary}.';
    } catch (_) {
      _voiceError = 'Could not apply correction. Plan unchanged.';
    }
    notifyListeners();
  }

  void cancelVoiceProposal() {
    _pendingProposal = null;
    _bannerNotice = 'Voice proposal cancelled. Plan unchanged.';
    notifyListeners();
  }

  Future<void> logLeftover({
    required String dish,
    required int leftoverGrams,
  }) async {
    final rec = await _repository.recordLeftover(
      mealId: _snapshot?.mealId ?? _selectedMealId,
      dish: dish,
      leftoverGrams: leftoverGrams,
    );
    _lastLeftoverRec = rec;
    _snapshot = await _repository.getTodayMeal(
      mealId: _selectedMealId,
      studentId: _currentUser?.id ?? 1,
    );
    _wardenSummary = await _repository.getWardenSummary();
    _bannerNotice =
        '${rec.displayDish} leftover logged → next suggestion ${rec.suggestedPortionGrams} g/student.';
    notifyListeners();
  }

  Future<void> updateWhatIf(int students) async {
    _whatIfStudents = students.clamp(0, 600);
    _whatIfSheet = await _repository.getWhatIf(
      mealId: _selectedMealId,
      students: _whatIfStudents,
    );
    notifyListeners();
  }

  Future<void> triggerAnomalyHold() async {
    final updated = await _repository.triggerAnomalyScenario(
      mealId: _snapshot?.mealId ?? _selectedMealId,
    );
    _snapshot = updated;
    _cache.saveSnapshot(updated);
    _wardenSummary = await _repository.getWardenSummary();
    _bannerNotice = updated.prepSheet.guardMessage;
    notifyListeners();
  }

  Future<void> setSyncMode(SyncMode mode) async {
    _syncMode = mode;
    if (mode == SyncMode.offline) {
      _stopSync();
      _bannerNotice = 'Airplane / offline mode: showing last-known snapshot.';
    } else {
      final pending = _cache.drainQueue();
      for (final action in pending) {
        await _repository.toggleOptOut(
          studentId: action.studentId,
          mealId: action.mealId,
          action: action.action,
          idempotencyKey: action.idempotencyKey,
        );
      }
      _bannerNotice = pending.isEmpty
          ? (mode == SyncMode.pollingFallback
              ? 'Switched to 1.5s polling fallback.'
              : 'Live stream connected.')
          : 'Reconnected and synced ${pending.length} queued action(s).';
      await _loadInitialData();
      _startSync();
    }
    notifyListeners();
  }

  void setViewState(UiViewState state) {
    _viewState = state;
    notifyListeners();
  }

  void toggleSimulateVoiceFailure(bool value) {
    _simulateVoiceFailure = value;
    notifyListeners();
  }

  Future<void> resetDemo() async {
    _pendingProposal = null;
    _lastVoiceSpeak = null;
    _lastLeftoverRec = null;
    _voiceError = null;
    _bannerNotice = 'Demo state reset to 342 students (DEMO DATA).';
    _selectedMealId = 104;
    _whatIfStudents = 342;
    final snap = await _repository.resetDemo();
    _snapshot = snap;
    _cache.saveSnapshot(snap);
    _wardenSummary = await _repository.getWardenSummary();
    _whatIfSheet = await _repository.getWhatIf(mealId: 104, students: 342);
    _viewState = UiViewState.ready;
    _syncMode = SyncMode.liveStream;
    _startSync();
    notifyListeners();
  }

  @override
  void dispose() {
    _stopSync();
    unawaited(_audioPlayer?.dispose() ?? Future<void>.value());
    super.dispose();
  }
}
