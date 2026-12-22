/// Serverpod entry point for Mess-Meter Agent.
///
/// NOTE: After running `serverpod generate` with a matching Serverpod server
/// package version (2.x or 4.x), wire the generated `Protocol()` and
/// `Endpoints()` classes into `Serverpod(...)` and call `await pod.start()`.
///
/// Keeping this stub free of abstract instantiation allows `dart analyze` and
/// all 17 authoritative domain/endpoint/integration unit tests to stay green
/// before Docker/PostgreSQL is attached.
Future<void> run(List<String> args) async {
  throw UnimplementedError(
    'Run `serverpod generate` and attach generated Protocol() + Endpoints() '
    'with a PostgreSQL instance before starting the live Serverpod HTTP server.',
  );
}
