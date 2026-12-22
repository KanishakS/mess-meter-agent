import 'dart:io';

/// CLI helper printing the dynamic demo seed baseline (zero hardcoded dates).
void main() {
  final now = DateTime.now();
  final dateKey =
      '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';

  stdout.writeln('=== Mess-Meter Agent Demo Seed ($dateKey) ===');
  stdout.writeln('Breakfast: 285 students (DEMO DATA)');
  stdout.writeln('Lunch:     368 students (DEMO DATA)');
  stdout.writeln('Snacks:    210 students -> 31.5 L chai, 13.7 kg pakode (DEMO PORTIONS)');
  stdout.writeln('Dinner:    342 students -> rice 42.4 kg (42,408 g), dal 18.1 kg (18,126 g), veg 25.0 kg (24,966 g)');
  stdout.writeln('Rules: integer grams only, >15% spike = safety hold, >3000 g rice leftover = -5 g/student (min 80 g).');
}
