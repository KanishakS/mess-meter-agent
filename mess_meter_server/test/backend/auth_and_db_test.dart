import 'dart:io';

import 'package:mess_meter_server/src/backend/auth_crypto.dart';
import 'package:mess_meter_server/src/backend/persistent_db.dart';
import 'package:test/test.dart';

void main() {
  late Directory tempDir;
  late PersistentMessDb db;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('mm_backend_test_');
    db = PersistentMessDb(
      dataFilePath: '${tempDir.path}/store.json',
      adminDefaultPin: '9999',
    );
    await db.init();
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('salted PIN hashing and HMAC bearer tokens verify accurately', () {
    final salt = AuthCrypto.generateSalt();
    final hash = AuthCrypto.hashPin('4821', salt);
    expect(AuthCrypto.verifyPin('4821', salt, hash), isTrue);
    expect(AuthCrypto.verifyPin('0000', salt, hash), isFalse);

    final auth = AuthCrypto(secret: 'super-secret-test-key-32-chars!!');
    final token = auth.signToken(userId: 4, role: 'admin', rollNo: 'ADMIN-01');
    final claims = auth.verifyToken(token);
    expect(claims, isNotNull);
    expect(claims!.role, 'admin');
    expect(auth.verifyToken('${token}x'), isNull);
  });

  test('admin registers new student and student persists & authenticates across reload', () async {
    final created = await db.registerUser(
      name: 'Rohan Sharma',
      rollNo: '26BCS1099',
      hostelBlock: 'Hostel Block C',
      role: 'student',
      pin: '4821',
      mealCredits: 28,
      actorRole: 'admin',
    );
    expect(created['rollNo'], '26BCS1099');
    expect(created.containsKey('pinHash'), isFalse);

    // Reload from disk to prove true persistence
    final reloaded = PersistentMessDb(dataFilePath: '${tempDir.path}/store.json');
    await reloaded.init();
    final authed = reloaded.authenticateByRollNo(rollNo: '26bcs1099', pin: '4821');
    expect(authed, isNotNull);
    expect(authed!['name'], 'Rohan Sharma');
    expect(reloaded.authenticateByRollNo(rollNo: '26BCS1099', pin: '1111'), isNull);
  });

  test('new student opt-out changes dinner 342 -> 341 & rice 42.4 -> 42.3 kg', () async {
    final created = await db.registerUser(
      name: 'Priya Mehta',
      rollNo: '26BCS1101',
      hostelBlock: 'Hostel Block A',
      role: 'student',
      pin: '5566',
      actorRole: 'admin',
    );
    final studentId = created['id']! as int;
    final snap = await db.toggleOptOut(
      studentId: studentId,
      mealId: 104,
      action: 'opt_out',
      idempotencyKey: 'k1',
    );
    final prep = snap['prepSheet']! as Map<String, Object?>;
    expect(prep['effectiveExpected'], 341);
    expect(prep['riceGrams'], 42284);
  });
}
