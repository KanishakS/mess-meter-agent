import 'mess_math.dart';

/// Constrained regex/keyword voice correction parser.
/// Never delegates numeric parsing to an LLM.
class VoiceIntentParser {
  const VoiceIntentParser._();

  static ParsedIntent parse(String rawTranscript) {
    final text = rawTranscript.trim().toLowerCase();
    if (text.isEmpty) {
      return const ParsedIntent.unsupported(
        transcript: '',
        retryPrompt: 'No speech detected. Try "360 students honge" or "chawal 40 kilo".',
      );
    }

    final studentMatch =
        RegExp(r'\b(\d{2,4})\s*(?:students?|log|bacche|bachche|plates?)\b').firstMatch(text);
    if (studentMatch != null) {
      final count = int.tryParse(studentMatch.group(1)!);
      if (count != null && count >= 10 && count <= 2000) {
        return ParsedIntent(
          transcript: rawTranscript.trim(),
          intent: 'student_count',
          targetDish: null,
          proposedValue: count,
          displaySummary: '$count students',
          isSupported: true,
        );
      }
    }

    final dishMatch = RegExp(
      r'\b(chawal|rice|dal|sabzi|veg)\s*(?:ko)?\s*(\d{1,3})\s*(?:kilo|kg)\b',
    ).firstMatch(text);
    if (dishMatch != null) {
      final rawDish = dishMatch.group(1)!;
      final kg = int.tryParse(dishMatch.group(2)!);
      if (kg != null && kg >= 1 && kg <= 500) {
        final dish = switch (rawDish) {
          'chawal' || 'rice' => 'rice',
          'dal' => 'dal',
          _ => 'veg',
        };
        final grams = kg * 1000;
        return ParsedIntent(
          transcript: rawTranscript.trim(),
          intent: 'dish_correction',
          targetDish: dish,
          proposedValue: grams,
          displaySummary: '$dish ${MessMath.kgLabel(grams)} kg',
          isSupported: true,
        );
      }
    }

    return ParsedIntent.unsupported(
      transcript: rawTranscript.trim(),
      retryPrompt:
          'Unsupported phrase. Try saying "360 students honge" or "chawal 40 kilo".',
    );
  }
}

class ParsedIntent {
  const ParsedIntent({
    required this.transcript,
    required this.intent,
    required this.targetDish,
    required this.proposedValue,
    required this.displaySummary,
    required this.isSupported,
    this.retryPrompt,
  });

  const ParsedIntent.unsupported({
    required this.transcript,
    required this.retryPrompt,
  })  : intent = 'unsupported',
        targetDish = null,
        proposedValue = 0,
        displaySummary = '',
        isSupported = false;

  final String transcript;
  final String intent;
  final String? targetDish;
  final int proposedValue;
  final String displaySummary;
  final bool isSupported;
  final String? retryPrompt;
}
