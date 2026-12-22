/// Mess-Meter Serverpod Dart client placeholder.
///
/// Run `serverpod generate` from `mess_meter_server/` to regenerate full
/// typed protocol models and endpoint clients from `lib/src/protocol/*.spy.yaml`.
library mess_meter_client;

class MessMeterClientConfig {
  const MessMeterClientConfig({required this.baseUrl});

  /// Production Serverpod Cloud URL is injected via `--dart-define=SERVERPOD_URL=...`
  /// Never commit credentials or API keys into client code.
  final String baseUrl;
}
