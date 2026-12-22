import 'dart:io';

import 'package:mess_meter_server/src/backend/auth_crypto.dart';
import 'package:mess_meter_server/src/backend/http_api_server.dart';
import 'package:mess_meter_server/src/backend/persistent_db.dart';

/// Entry point for the standalone Mess-Meter Agent backend + Admin Dashboard.
///
/// Environment variables (all optional for local runs):
///   PORT=8080
///   HOST=0.0.0.0
///   DATA_FILE=data/mess_meter_store.json
///   SESSION_SECRET=<32+ char secret>
///   ADMIN_PIN=9999
///   GNANI_API_KEY=<server-only key, never logged>
///   DEMO_MODE=true
Future<void> main(List<String> args) async {
  final env = Platform.environment;
  final port = int.tryParse(env['PORT'] ?? '') ?? 8080;
  final host = env['HOST'] ?? '0.0.0.0';
  final dataFile = env['DATA_FILE'] ?? 'data/mess_meter_store.json';
  final sessionSecret = env['SESSION_SECRET'];
  final adminPin = env['ADMIN_PIN'] ?? '9999';
  final gnaniApiKey = env['GNANI_API_KEY'] ?? '';
  final demoMode = (env['DEMO_MODE'] ?? 'true').toLowerCase() != 'false';

  final db = PersistentMessDb(
    dataFilePath: dataFile,
    adminDefaultPin: adminPin,
    demoMode: demoMode,
  );
  await db.init();

  final auth = AuthCrypto(secret: sessionSecret);
  final adminHtml = _resolveFirstExisting(<String>[
    'web/admin.html',
    'mess_meter_server/web/admin.html',
  ]);
  final logoPath = _resolveFirstExisting(<String>[
    '../mess_meter_flutter/assets/icon/app_icon.png',
    'web/logo.png',
    'mess_meter_flutter/assets/icon/app_icon.png',
  ]);

  final api = MessHttpApiServer(
    db: db,
    auth: auth,
    gnaniApiKey: gnaniApiKey,
    adminHtmlPath: adminHtml,
    logoPath: logoPath,
  );

  final server = await api.start(host: host, port: port);
  stdout.writeln('Mess-Meter Backend listening on http://${server.address.host}:${server.port}');
  stdout.writeln('Admin Dashboard: http://127.0.0.1:${server.port}/admin');
  stdout.writeln('Health Check:    http://127.0.0.1:${server.port}/health');
  stdout.writeln('Data Store:      $dataFile');
  stdout.writeln('Gnani Voice:     ${gnaniApiKey.isNotEmpty ? "configured" : "fallback text mode"}');
  stdout.writeln('Demo Mode:       $demoMode');
}

String _resolveFirstExisting(List<String> candidates) {
  for (final path in candidates) {
    if (File(path).existsSync()) return path;
  }
  return candidates.first;
}
