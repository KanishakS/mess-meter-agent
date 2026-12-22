import 'dart:typed_data';

/// Short-lived in-memory cache for Gnani TTS audio bytes.
/// Cache key: `<mealId>:<planVersion>:<language>:<voice>`
class VoiceCache {
  VoiceCache({this.maxEntries = 32, this.ttl = const Duration(minutes: 15)});

  final int maxEntries;
  final Duration ttl;
  final Map<String, _CacheEntry> _entries = <String, _CacheEntry>{};

  static String buildKey({
    required int mealId,
    required int planVersion,
    String language = 'hi-IN',
    String voice = 'Shivani',
  }) =>
      '$mealId:$planVersion:$language:$voice';

  Uint8List? get(String key) {
    final entry = _entries[key];
    if (entry == null) return null;
    if (DateTime.now().difference(entry.storedAt) > ttl) {
      _entries.remove(key);
      return null;
    }
    return entry.bytes;
  }

  void put(String key, Uint8List bytes) {
    if (_entries.length >= maxEntries) {
      final oldestKey = _entries.keys.first;
      _entries.remove(oldestKey);
    }
    _entries[key] = _CacheEntry(bytes: bytes, storedAt: DateTime.now());
  }

  void clear() => _entries.clear();
}

class _CacheEntry {
  const _CacheEntry({required this.bytes, required this.storedAt});

  final Uint8List bytes;
  final DateTime storedAt;
}
