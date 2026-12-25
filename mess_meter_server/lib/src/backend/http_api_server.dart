import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:shelf/shelf.dart';
import 'package:shelf/shelf_io.dart' as shelf_io;

import '../integrations/gnani_client.dart';
import '../integrations/voice_cache.dart';
import 'auth_crypto.dart';
import 'persistent_db.dart';

/// Production-ready HTTP REST + SSE + Admin Dashboard server built on `shelf`.
/// Reuses the exact deterministic integer-gram domain engine and Gnani proxy.
class MessHttpApiServer {
  MessHttpApiServer({
    required this.db,
    required this.auth,
    required String gnaniApiKey,
    required this.adminHtmlPath,
    this.logoPath,
  })  : _gnaniApiKey = gnaniApiKey.trim(),
        _voiceCache = VoiceCache(),
        _startedAt = DateTime.now();

  final PersistentMessDb db;
  final AuthCrypto auth;
  final String _gnaniApiKey;
  final String adminHtmlPath;
  final String? logoPath;
  final VoiceCache _voiceCache;
  final DateTime _startedAt;

  HttpServer? _server;

  bool get gnaniConfigured => _gnaniApiKey.isNotEmpty;

  Future<HttpServer> start({
    String host = '0.0.0.0',
    int port = 8080,
  }) async {
    final handler = const Pipeline()
        .addMiddleware(_corsMiddleware())
        .addMiddleware(_safeErrorMiddleware())
        .addHandler(_route);
    _server = await shelf_io.serve(handler, host, port);
    _server!.autoCompress = true;
    return _server!;
  }

  Future<void> stop() async {
    await _server?.close(force: true);
    _server = null;
  }

  Middleware _corsMiddleware() {
    const corsHeaders = <String, String>{
      'Access-Control-Allow-Origin': '*',
      'Access-Control-Allow-Methods': 'GET, POST, PUT, PATCH, DELETE, OPTIONS',
      'Access-Control-Allow-Headers': 'Origin, Content-Type, Authorization, X-Requested-With',
      'Access-Control-Max-Age': '86400',
    };
    return (Handler inner) {
      return (Request req) async {
        if (req.method == 'OPTIONS') {
          return Response.ok('', headers: corsHeaders);
        }
        final res = await inner(req);
        return res.change(headers: corsHeaders);
      };
    };
  }

  Middleware _safeErrorMiddleware() {
    return (Handler inner) {
      return (Request req) async {
        try {
          return await inner(req);
        } on ArgumentError catch (e) {
          return _json(400, <String, Object?>{'error': e.message.toString()});
        } on StateError catch (e) {
          return _json(409, <String, Object?>{'error': e.message});
        } on FormatException catch (e) {
          return _json(400, <String, Object?>{'error': 'Invalid JSON: ${e.message}'});
        } catch (e) {
          // Never leak stack traces, headers, or API keys.
          return _json(500, <String, Object?>{'error': 'Internal server error.'});
        }
      };
    };
  }

  Future<Response> _route(Request req) async {
    final path = '/${req.url.path}';
    final method = req.method.toUpperCase();

    // Admin Dashboard & static assets
    if (method == 'GET' && (path == '/' || path == '/admin' || path == '/admin/')) {
      final f = File(adminHtmlPath);
      if (!await f.exists()) {
        return Response.notFound('Admin dashboard file missing.');
      }
      return Response.ok(
        await f.readAsString(),
        headers: <String, String>{'Content-Type': 'text/html; charset=utf-8'},
      );
    }

    if (method == 'GET' && path == '/assets/logo.png' && logoPath != null) {
      final f = File(logoPath!);
      if (await f.exists()) {
        return Response.ok(
          await f.readAsBytes(),
          headers: <String, String>{
            'Content-Type': 'image/png',
            'Cache-Control': 'public, max-age=3600',
          },
        );
      }
    }

    // Health check (public)
    if (method == 'GET' && path == '/health') {
      final uptimeSec = DateTime.now().difference(_startedAt).inSeconds;
      final overview = db.getAdminOverview(gnaniConfigured: gnaniConfigured);
      return _json(200, <String, Object?>{
        'status': 'ok',
        'service': 'mess-meter-backend',
        'uptimeSeconds': uptimeSec,
        'demoMode': db.demoMode,
        'gnaniConfigured': gnaniConfigured,
        'totalUsers': overview['totalUsers'],
        'dinnerExpected': overview['dinnerExpected'],
        'time': DateTime.now().toIso8601String(),
      });
    }

    // Public Auth login
    if (method == 'POST' && path == '/api/v1/auth/login') {
      final body = await _readJson(req);
      final rollNo = (body['rollNo'] ?? '').toString().trim();
      final role = (body['role'] ?? '').toString().trim();
      final pin = (body['pin'] ?? '').toString().trim();

      Map<String, Object?>? user;
      if (rollNo.isNotEmpty) {
        user = db.authenticateByRollNo(rollNo: rollNo, pin: pin);
      } else if (role.isNotEmpty) {
        user = db.authenticateDemoRole(role, pin);
      }

      if (user == null) {
        return _json(401, <String, Object?>{'error': 'Invalid ID or PIN.'});
      }

      final token = auth.signToken(
        userId: user['id'] as int,
        role: user['role'] as String,
        rollNo: user['rollNo'] as String,
      );
      return _json(200, <String, Object?>{
        'token': token,
        'user': user,
      });
    }

    // Server-Sent Events live stream (accepts token via header or `?token=`)
    if (method == 'GET' && path == '/api/v1/stream/meals') {
      return _sseStream(req);
    }

    // Public read of current meal snapshot allowed ONLY in demoMode for judges;
    // otherwise require valid bearer token.
    final claims = _extractClaims(req);
    if (path == '/api/v1/meals/today' && method == 'GET') {
      if (claims == null && !db.demoMode) {
        return _json(401, <String, Object?>{'error': 'Unauthorized'});
      }
      final mealId = int.tryParse(req.url.queryParameters['mealId'] ?? '') ?? 104;
      final studentId = claims?.userId ??
          int.tryParse(req.url.queryParameters['studentId'] ?? '') ??
          1;
      return _json(200, db.buildSnapshot(mealId: mealId, studentId: studentId));
    }

    // Protected routes require valid session token
    if (claims == null) {
      if (path == '/api/v1/voice/speak') {
        stdout.writeln('[API /api/v1/voice/speak] status=401 reason=missing_or_invalid_token');
      }
      return _json(401, <String, Object?>{'error': 'Missing or expired token.'});
    }

    if (method == 'GET' && path == '/api/v1/auth/me') {
      final user = db.getUserById(claims.userId);
      if (user == null) {
        return _json(404, <String, Object?>{'error': 'User not found.'});
      }
      return _json(200, <String, Object?>{'user': user});
    }

    // Opt-out toggle (NEVER trusts client-supplied counts or grams!)
    if (method == 'POST' && path == '/api/v1/opt-outs/toggle') {
      final body = await _readJson(req);
      final mealId = _asInt(body['mealId'], fallback: 104);
      final action = (body['action'] ?? '').toString();
      final key = body['idempotencyKey']?.toString();
      final studentId = claims.role == 'student'
          ? claims.userId
          : _asInt(body['studentId'], fallback: claims.userId);
      final snap = await db.toggleOptOut(
        studentId: studentId,
        mealId: mealId,
        action: action,
        idempotencyKey: key,
      );
      return _json(200, snap);
    }

    // Kitchen endpoints
    if (method == 'GET' && path == '/api/v1/kitchen/prep') {
      final mealId = int.tryParse(req.url.queryParameters['mealId'] ?? '') ?? 104;
      return _json(200, db.getPrepSheet(mealId));
    }

    if (method == 'POST' && path == '/api/v1/kitchen/leftovers') {
      final body = await _readJson(req);
      final rec = await db.recordLeftover(
        mealId: _asInt(body['mealId'], fallback: 104),
        dish: (body['dish'] ?? 'rice').toString(),
        leftoverGrams: _asInt(body['leftoverGrams'], fallback: 0),
      );
      return _json(200, rec);
    }

    // Warden endpoints
    if (method == 'GET' && path == '/api/v1/warden/summary') {
      final range = req.url.queryParameters['range'] ?? '7d';
      return _json(200, db.getWardenSummary(range: range));
    }

    if (method == 'GET' && path == '/api/v1/warden/what-if') {
      final mealId = int.tryParse(req.url.queryParameters['mealId'] ?? '') ?? 104;
      final students = int.tryParse(req.url.queryParameters['students'] ?? '') ?? 342;
      return _json(200, db.getWhatIf(mealId: mealId, students: students));
    }

    if (method == 'POST' && path == '/api/v1/warden/anomaly-demo') {
      final body = await _readJson(req);
      final mealId = _asInt(body['mealId'], fallback: 104);
      return _json(200, await db.triggerAnomalyDemo(mealId: mealId));
    }

    // Gnani Hindi Voice Proxy endpoints (server-side key only!)
    if (method == 'POST' && path == '/api/v1/voice/speak') {
      final body = await _readJson(req);
      final mealId = _asInt(body['mealId'], fallback: 104);
      final prep = db.getPrepSheet(mealId);
      final text = prep['spokenHindiLine'] as String;
      final cacheKey = VoiceCache.buildKey(
        mealId: mealId,
        planVersion: prep['planVersion'] as int,
      );
      final cached = _voiceCache.get(cacheKey);
      if (cached != null) {
        final b64 = base64Encode(cached);
        stdout.writeln(
          '[API /api/v1/voice/speak] mealId=$mealId status=200 source=cache '
          'audioBytes=${cached.length} base64Len=${b64.length} demoMode=${db.demoMode}',
        );
        return _json(200, <String, Object?>{
          'text': text,
          'audioBase64': b64,
          'source': 'cache',
          'isFallback': false,
        });
      }
      final client = GnaniClient(apiKey: _gnaniApiKey);
      final res = await client.synthesizeHindi(text: text);
      if (!res.isFallback && res.audioBytes != null) {
        _voiceCache.put(cacheKey, res.audioBytes!);
        final b64 = base64Encode(res.audioBytes!);
        stdout.writeln(
          '[API /api/v1/voice/speak] mealId=$mealId status=200 source=gnani_tts '
          'audioBytes=${res.audioBytes!.length} base64Len=${b64.length} demoMode=${db.demoMode}',
        );
        return _json(200, <String, Object?>{
          'text': text,
          'audioBase64': b64,
          'source': 'gnani_tts',
          'isFallback': false,
        });
      }
      stdout.writeln(
        '[API /api/v1/voice/speak] mealId=$mealId status=200 source=text_fallback '
        'audioBytes=0 notice=${res.reason} demoMode=${db.demoMode}',
      );
      return _json(200, <String, Object?>{
        'text': text,
        'audioBase64': null,
        'source': 'text_fallback',
        'isFallback': true,
        'notice': res.reason,
      });
    }

    if (method == 'POST' && path == '/api/v1/voice/proposal') {
      final body = await _readJson(req);
      final mealId = _asInt(body['mealId'], fallback: 104);
      final transcript = (body['transcript'] ?? '').toString();
      return _json(200, await db.createVoiceProposal(mealId: mealId, transcript: transcript));
    }

    if (method == 'POST' && path == '/api/v1/voice/confirm') {
      final body = await _readJson(req);
      final proposalId = (body['proposalId'] ?? '').toString();
      return _json(200, await db.confirmVoiceProposal(proposalId));
    }

    // ==================== ADMIN-ONLY ROUTES ====================
    if (path.startsWith('/api/v1/admin/')) {
      if (claims.role != 'admin') {
        return _json(403, <String, Object?>{'error': 'Admin role required.'});
      }

      if (method == 'GET' && path == '/api/v1/admin/overview') {
        return _json(200, db.getAdminOverview(gnaniConfigured: gnaniConfigured));
      }

      if (method == 'GET' && path == '/api/v1/admin/users') {
        final search = req.url.queryParameters['search'];
        final role = req.url.queryParameters['role'];
        return _json(200, <String, Object?>{
          'users': db.listUsers(search: search, role: role),
        });
      }

      if (method == 'POST' && path == '/api/v1/admin/users') {
        final body = await _readJson(req);
        final created = await db.registerUser(
          name: (body['name'] ?? '').toString(),
          rollNo: (body['rollNo'] ?? '').toString(),
          hostelBlock: (body['hostelBlock'] ?? 'Hostel Block B').toString(),
          role: (body['role'] ?? 'student').toString(),
          pin: (body['pin'] ?? '').toString(),
          mealCredits: _asInt(body['mealCredits'], fallback: 30),
          course: (body['course'] ?? 'B.Tech').toString(),
          batch: (body['batch'] ?? '2026 - 2030').toString(),
          semester: (body['semester'] ?? '1st Semester').toString(),
          actorRole: 'admin',
        );
        return _json(201, <String, Object?>{'user': created});
      }

      final userMatch = RegExp(r'^/api/v1/admin/users/(\d+)$').firstMatch(path);
      if (userMatch != null) {
        final userId = int.parse(userMatch.group(1)!);
        if (method == 'PATCH') {
          final body = await _readJson(req);
          final updated = await db.updateUser(
            userId: userId,
            name: body['name']?.toString(),
            hostelBlock: body['hostelBlock']?.toString(),
            role: body['role']?.toString(),
            mealCredits: body['mealCredits'] != null ? _asInt(body['mealCredits']) : null,
            course: body['course']?.toString(),
            batch: body['batch']?.toString(),
            semester: body['semester']?.toString(),
            isActive: body['isActive'] is bool ? body['isActive'] as bool : null,
            newPin: body['newPin']?.toString(),
            actorRole: 'admin',
          );
          return _json(200, <String, Object?>{'user': updated});
        }
        if (method == 'DELETE') {
          await db.deleteUser(
            userId: userId,
            requesterId: claims.userId,
            actorRole: 'admin',
          );
          return _json(200, <String, Object?>{'deleted': true, 'id': userId});
        }
      }

      final mealMatch = RegExp(r'^/api/v1/admin/meals/(\d+)$').firstMatch(path);
      if (mealMatch != null && method == 'PATCH') {
        final mealId = int.parse(mealMatch.group(1)!);
        final body = await _readJson(req);
        final snap = await db.updateMeal(
          mealId: mealId,
          baseExpected: body['baseExpected'] != null ? _asInt(body['baseExpected']) : null,
          menuName: body['menuName']?.toString(),
          cutoffLabel: body['cutoffLabel']?.toString(),
          cutoffAtIso: body['cutoffAt']?.toString(),
        );
        return _json(200, snap);
      }

      final clearHoldMatch = RegExp(r'^/api/v1/admin/meals/(\d+)/clear-hold$').firstMatch(path);
      if (clearHoldMatch != null && method == 'POST') {
        final mealId = int.parse(clearHoldMatch.group(1)!);
        return _json(200, await db.clearAnomalyHold(mealId: mealId));
      }

      if (method == 'PATCH' && path == '/api/v1/admin/portions') {
        final body = await _readJson(req);
        final updated = await db.updatePortions(
          riceGramsPerStudent: body['riceGramsPerStudent'] != null
              ? _asInt(body['riceGramsPerStudent'])
              : null,
          dalGramsPerStudent: body['dalGramsPerStudent'] != null
              ? _asInt(body['dalGramsPerStudent'])
              : null,
          vegGramsPerStudent: body['vegGramsPerStudent'] != null
              ? _asInt(body['vegGramsPerStudent'])
              : null,
          chaiMlPerStudent: body['chaiMlPerStudent'] != null
              ? _asInt(body['chaiMlPerStudent'])
              : null,
          pakodeGramsPerStudent: body['pakodeGramsPerStudent'] != null
              ? _asInt(body['pakodeGramsPerStudent'])
              : null,
        );
        return _json(200, <String, Object?>{'portionPolicy': updated});
      }

      if (method == 'POST' && path == '/api/v1/admin/reset-demo') {
        final body = await _readJson(req);
        final keepUsers = body['keepCustomUsers'] is bool
            ? body['keepCustomUsers'] as bool
            : true;
        await db.resetDemo(keepCustomUsers: keepUsers);
        return _json(200, db.getAdminOverview(gnaniConfigured: gnaniConfigured));
      }
    }

    return _json(404, <String, Object?>{'error': 'Route not found: $method $path'});
  }

  Response _sseStream(Request req) {
    final controller = StreamController<List<int>>();
    StreamSubscription<Map<String, Object?>>? sub;
    Timer? keepAlive;

    void sendEvent(String eventName, Map<String, Object?> payload) {
      if (controller.isClosed) return;
      final frame = 'event: $eventName\ndata: ${jsonEncode(payload)}\n\n';
      controller.add(utf8.encode(frame));
    }

    sendEvent('connected', <String, Object?>{
      'status': 'live',
      'at': DateTime.now().toIso8601String(),
    });

    sub = db.events.listen((evt) => sendEvent('update', evt));
    keepAlive = Timer.periodic(const Duration(seconds: 20), (_) {
      if (!controller.isClosed) {
        controller.add(utf8.encode(': ping\n\n'));
      }
    });

    controller.onCancel = () async {
      keepAlive?.cancel();
      await sub?.cancel();
    };

    return Response.ok(
      controller.stream,
      headers: <String, String>{
        'Content-Type': 'text/event-stream',
        'Cache-Control': 'no-cache',
        'Connection': 'keep-alive',
        'X-Accel-Buffering': 'no',
      },
      context: <String, Object>{'shelf.io.buffer_output': false},
    );
  }

  SessionClaims? _extractClaims(Request req) {
    final authHeader = req.headers['authorization'];
    if (authHeader != null && authHeader.toLowerCase().startsWith('bearer ')) {
      final token = authHeader.substring(7).trim();
      return auth.verifyToken(token);
    }
    final qToken = req.url.queryParameters['token'];
    if (qToken != null && qToken.isNotEmpty) {
      return auth.verifyToken(qToken);
    }
    return null;
  }

  Future<Map<String, dynamic>> _readJson(Request req) async {
    final raw = await req.readAsString();
    if (raw.trim().isEmpty) return <String, dynamic>{};
    final decoded = jsonDecode(raw);
    if (decoded is Map<String, dynamic>) return decoded;
    throw const FormatException('Expected a JSON object.');
  }

  int _asInt(Object? value, {int fallback = 0}) {
    if (value is int) return value;
    if (value is num) return value.round();
    if (value is String) return int.tryParse(value.trim()) ?? fallback;
    return fallback;
  }

  Response _json(int status, Object payload) {
    return Response(
      status,
      body: jsonEncode(payload),
      headers: <String, String>{'Content-Type': 'application/json; charset=utf-8'},
    );
  }
}
