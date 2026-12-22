/// Display-formatting helpers and shared demo constants.
///
/// NOTE: Flutter UI screens MUST NEVER compute authoritative expected counts,
/// opt-out totals, or cooked kg. All numbers come from the repository
/// (Serverpod domain service or matching LocalMessRepository contract).
class MessMath {
  const MessMath._();

  static const Map<String, int> demoExpected = <String, int>{
    'breakfast': 285,
    'lunch': 368,
    'snacks': 210,
    'dinner': 342,
  };

  static const Map<String, int> portionGrams = <String, int>{
    'rice': 124,
    'dal': 53,
    'veg': 73,
  };

  static const int chaiMlPerStudent = 150;
  static const int pakodeGramsPerStudent = 65;

  static int gramsFor(int students, int gramsPerStudent) =>
      (students < 0 ? 0 : students) * (gramsPerStudent < 0 ? 0 : gramsPerStudent);

  static String kgLabel(int grams) => (grams / 1000).toStringAsFixed(1);

  static String litresLabel(int ml) => (ml / 1000).toStringAsFixed(1);

  static String commaInt(int value) {
    final s = value.toString();
    final buf = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      final posFromEnd = s.length - i;
      buf.write(s[i]);
      if (posFromEnd > 1 && posFromEnd % 3 == 1) {
        buf.write(',');
      }
    }
    return buf.toString();
  }
}
