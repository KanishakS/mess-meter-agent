import '../domain/portion_policy.dart';

/// Dynamic demo seed generator — NO hardcoded dates anywhere.
/// All dates are generated relative to `DateTime.now()` at runtime.
class DemoSeed {
  const DemoSeed._();

  static String dateKeyFor(DateTime dt) {
    final y = dt.year.toString().padLeft(4, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  static List<Map<String, Object>> seededUsers() => const <Map<String, Object>>[
        <String, Object>{
          'id': 1,
          'name': 'Aakshi Gupta',
          'rollNo': '26BCS1042',
          'hostelBlock': 'Hostel Block B',
          'role': 'student',
          'mealCredits': 22,
          'course': 'BE CSE (AI & ML)',
          'batch': '2026 - 2030',
          'semester': '1st Semester',
          'isDemo': true,
        },
        <String, Object>{
          'id': 2,
          'name': 'Ramesh Verma',
          'rollNo': 'KITCHEN-01',
          'hostelBlock': 'Central Mess Hall',
          'role': 'kitchen',
          'mealCredits': 0,
          'course': 'Head Mess Supervisor',
          'batch': 'Staff',
          'semester': 'Active Shift',
          'isDemo': true,
        },
        <String, Object>{
          'id': 3,
          'name': 'Dr. Hritik Nair',
          'rollNo': 'WARDEN-B',
          'hostelBlock': 'Hostel Block B',
          'role': 'warden',
          'mealCredits': 0,
          'course': 'Hostel Warden Office',
          'batch': 'Faculty',
          'semester': 'AY 2026-27',
          'isDemo': true,
        },
      ];

  static List<Map<String, Object>> mealsForDate(DateTime referenceNow) {
    final baseDay = DateTime(referenceNow.year, referenceNow.month, referenceNow.day);
    final dateKey = dateKeyFor(baseDay);

    return <Map<String, Object>>[
      <String, Object>{
        'id': 101,
        'dateKey': dateKey,
        'type': 'breakfast',
        'cutoffAt': baseDay.add(const Duration(hours: 6, minutes: 30)).toIso8601String(),
        'menuName': 'Poha, Sprouts & Masala Chai',
        'baseExpected': PortionPolicy.demoExpected['breakfast']!,
        'isDemo': true,
      },
      <String, Object>{
        'id': 102,
        'dateKey': dateKey,
        'type': 'lunch',
        'cutoffAt': baseDay.add(const Duration(hours: 10, minutes: 30)).toIso8601String(),
        'menuName': 'Dal Tadka, Jeera Rice & Aloo Gobhi',
        'baseExpected': PortionPolicy.demoExpected['lunch']!,
        'isDemo': true,
      },
      <String, Object>{
        'id': 103,
        'dateKey': dateKey,
        'type': 'snacks',
        'cutoffAt': baseDay.add(const Duration(hours: 15)).toIso8601String(),
        'menuName': 'Ginger Chai & Onion Pakode',
        'baseExpected': PortionPolicy.demoExpected['snacks']!,
        'isDemo': true,
      },
      <String, Object>{
        'id': 104,
        'dateKey': dateKey,
        'type': 'dinner',
        // Keep dinner cutoff dynamically open relative to demo start when needed.
        'cutoffAt': baseDay.add(const Duration(hours: 23, minutes: 30)).toIso8601String(),
        'menuName': 'Dal Mughlai, Kadhai Mushroom & Steamed Rice',
        'baseExpected': PortionPolicy.demoExpected['dinner']!,
        'isDemo': true,
      },
    ];
  }

  /// 7-day rolling food summary in INTEGER grams only (DEMO DATA).
  static List<Map<String, Object>> sevenDaySummaryGrams(DateTime referenceNow) {
    const offsets = <List<int>>[
      // [prepG, consumedG, leftoverG, wastedG, savedG, accuracyPct]
      <int>[248000, 226000, 15900, 6100, 11700, 97],
      <int>[237000, 211900, 17800, 7300, 12900, 95],
      <int>[224000, 192800, 21400, 9800, 18200, 94],
      <int>[253000, 233300, 14500, 5200, 15600, 98],
      <int>[249000, 221900, 19000, 8100, 12400, 96],
      <int>[251000, 228400, 16200, 6400, 13800, 97],
      <int>[256800, 238300, 12300, 6200, 18500, 99],
    ];

    final today = DateTime(referenceNow.year, referenceNow.month, referenceNow.day);
    return List<Map<String, Object>>.generate(offsets.length, (i) {
      final day = today.subtract(Duration(days: offsets.length - 1 - i));
      final row = offsets[i];
      return <String, Object>{
        'dateKey': dateKeyFor(day),
        'isToday': i == offsets.length - 1,
        'preparedGrams': row[0],
        'consumedGrams': row[1],
        'leftoverGrams': row[2],
        'wastedGrams': row[3],
        'savedGrams': row[4],
        'accuracyPercent': row[5],
      };
    });
  }
}
