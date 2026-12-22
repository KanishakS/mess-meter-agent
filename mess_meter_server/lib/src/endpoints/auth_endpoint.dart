import 'package:serverpod/serverpod.dart';
import '../seed/demo_seed.dart';
import 'mess_store.dart';

/// Feature endpoint: seeded demo authentication (production auth comes later).
class AuthEndpoint extends Endpoint {
  Future<SessionUserDto> seededLogin(
    Session session,
    String role,
    String pin,
  ) async {
    final normalized = role.trim().toLowerCase();
    final match = DemoSeed.seededUsers().firstWhere(
      (u) => u['role'] == normalized,
      orElse: () => throw ArgumentError('Unsupported role: $role'),
    );

    // Demo mode accepts seeded PIN '1234' or empty PIN for one-tap judging.
    if (pin.isNotEmpty && pin != '1234' && pin != '0000') {
      throw StateError('Invalid demo PIN. Use 1234 for hackathon preview.');
    }

    return SessionUserDto(
      id: match['id']! as int,
      name: match['name']! as String,
      rollNo: match['rollNo']! as String,
      hostelBlock: match['hostelBlock']! as String,
      role: match['role']! as String,
      mealCredits: match['mealCredits']! as int,
      isDemo: true,
    );
  }
}
