/// Deterministic portion policy for Mess-Meter Agent.
///
/// RULE: Only integer grams (and integer ml for chai) exist in domain and
/// persistence. Float kg values are NEVER stored; they are formatted only at
/// the presentation boundary via [kgLabel] / [litresLabel].
class PortionPolicy {
  const PortionPolicy({
    this.riceGramsPerStudent = 124,
    this.dalGramsPerStudent = 53,
    this.vegGramsPerStudent = 73,
    this.chaiMlPerStudent = 150,
    this.pakodeGramsPerStudent = 65,
    this.minRiceGramsPerStudent = 80,
    this.minDalGramsPerStudent = 40,
    this.minVegGramsPerStudent = 50,
    this.pakkaBufferStudents = 22,
    this.topUpMaxExtraStudents = 18,
    this.maxTopUpStudents = 450,
  });

  /// Default demo policy matching LightHouse Track 1 acceptance math.
  static const PortionPolicy demoDefaults = PortionPolicy();

  /// Base expected counts per meal type (DEMO DATA).
  static const Map<String, int> demoExpected = <String, int>{
    'breakfast': 285,
    'lunch': 368,
    'snacks': 210,
    'dinner': 342,
  };

  /// Standard portion grams (DEMO PORTIONS).
  static const Map<String, int> demoPortionGrams = <String, int>{
    'rice': 124,
    'dal': 53,
    'veg': 73,
  };

  /// 7-day average baseline opt-outs per meal type (DEMO DATA).
  static const Map<String, int> demoSevenDayBaselineOptOuts = <String, int>{
    'breakfast': 12,
    'lunch': 16,
    'snacks': 18,
    'dinner': 14,
  };

  /// Silent non-responder estimate per meal (DEMO LOGIC — never real attendance).
  static const Map<String, int> demoSilentNonResponderEstimate = <String, int>{
    'breakfast': 8,
    'lunch': 10,
    'snacks': 6,
    'dinner': 9,
  };

  final int riceGramsPerStudent;
  final int dalGramsPerStudent;
  final int vegGramsPerStudent;
  final int chaiMlPerStudent;
  final int pakodeGramsPerStudent;
  final int minRiceGramsPerStudent;
  final int minDalGramsPerStudent;
  final int minVegGramsPerStudent;

  /// Two-stage recommendation tuning (e.g. for 342 -> Pakka 320, Top-up 360).
  final int pakkaBufferStudents;
  final int topUpMaxExtraStudents;
  final int maxTopUpStudents;

  /// Exact integer gram multiplication.
  static int gramsFor(int students, int gramsPerStudent) {
    final safeStudents = students < 0 ? 0 : students;
    final safeGrams = gramsPerStudent < 0 ? 0 : gramsPerStudent;
    return safeStudents * safeGrams;
  }

  /// Display helper ONLY — never persist the output.
  static String kgLabel(int grams) => (grams / 1000).toStringAsFixed(1);

  /// Display helper for chai volume in litres — never persist the output.
  static String litresLabel(int ml) => (ml / 1000).toStringAsFixed(1);

  /// Combined per-student dinner/lunch gram weight (124 + 53 + 73 = 250 g).
  int get totalMainGramsPerStudent =>
      riceGramsPerStudent + dalGramsPerStudent + vegGramsPerStudent;

  /// Returns the two-stage cooking bounds without exceeding [maxTopUpStudents].
  TwoStageRecommendation twoStageFor(int effectiveExpected) {
    if (effectiveExpected <= 0) {
      return const TwoStageRecommendation(
        primaryExpected: 0,
        pakkaBatchStudents: 0,
        topUpBoundStudents: 0,
      );
    }
    final pakka = (effectiveExpected - pakkaBufferStudents).clamp(0, effectiveExpected);
    final rawTopUp = effectiveExpected + topUpMaxExtraStudents;
    final boundedTopUp = rawTopUp > maxTopUpStudents ? maxTopUpStudents : rawTopUp;
    return TwoStageRecommendation(
      primaryExpected: effectiveExpected,
      pakkaBatchStudents: pakka,
      topUpBoundStudents: boundedTopUp < effectiveExpected ? effectiveExpected : boundedTopUp,
    );
  }

  PortionPolicy copyWith({
    int? riceGramsPerStudent,
    int? dalGramsPerStudent,
    int? vegGramsPerStudent,
    int? chaiMlPerStudent,
    int? pakodeGramsPerStudent,
  }) {
    return PortionPolicy(
      riceGramsPerStudent: riceGramsPerStudent ?? this.riceGramsPerStudent,
      dalGramsPerStudent: dalGramsPerStudent ?? this.dalGramsPerStudent,
      vegGramsPerStudent: vegGramsPerStudent ?? this.vegGramsPerStudent,
      chaiMlPerStudent: chaiMlPerStudent ?? this.chaiMlPerStudent,
      pakodeGramsPerStudent: pakodeGramsPerStudent ?? this.pakodeGramsPerStudent,
      minRiceGramsPerStudent: minRiceGramsPerStudent,
      minDalGramsPerStudent: minDalGramsPerStudent,
      minVegGramsPerStudent: minVegGramsPerStudent,
      pakkaBufferStudents: pakkaBufferStudents,
      topUpMaxExtraStudents: topUpMaxExtraStudents,
      maxTopUpStudents: maxTopUpStudents,
    );
  }
}

class TwoStageRecommendation {
  const TwoStageRecommendation({
    required this.primaryExpected,
    required this.pakkaBatchStudents,
    required this.topUpBoundStudents,
  });

  final int primaryExpected;
  final int pakkaBatchStudents;
  final int topUpBoundStudents;
}
