import 'package:flutter/material.dart';
import '../../app/app_controller.dart';
import '../../app/app_theme.dart';
import '../../domain/meal_state.dart';
import '../../domain/mess_math.dart';
import '../../widgets/brand_widgets.dart';

/// Polished Student Dashboard with radial cutoff gauge, elevated cards,
/// crisp meal slot switcher, category-tinted menu rows, and circular
/// Meal Credits ring gauge.
class StudentScreen extends StatefulWidget {
  const StudentScreen({super.key, required this.controller});

  final AppController controller;

  @override
  State<StudentScreen> createState() => _StudentScreenState();
}

class _StudentScreenState extends State<StudentScreen> {
  bool _showProfileDetails = false;

  String _monthShort(int m) => const <String>[
        'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
        'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
      ][m - 1];

  String _weekdayShort(int wd) =>
      const <String>['M', 'T', 'W', 'T', 'F', 'S', 'S'][wd - 1];

  IconData _categoryIcon(String cat) {
    return switch (cat.toLowerCase()) {
      'dal' => Icons.soup_kitchen_rounded,
      'veg' => Icons.eco_rounded,
      'main' => Icons.rice_bowl_rounded,
      'drink' => Icons.local_cafe_rounded,
      'snack' => Icons.cookie_rounded,
      _ => Icons.restaurant_rounded,
    };
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final snap = c.snapshot;
    final user = c.currentUser!;

    if (snap == null) {
      return const Center(child: CircularProgressIndicator(color: MessColors.emerald));
    }

    final activeSlot = snap.slots.firstWhere(
      (s) => s.mealId == snap.mealId,
      orElse: () => snap.slots.last,
    );
    final now = DateTime.now();

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          OfflineOrNoticeBanner(
            syncMode: c.syncMode,
            notice: c.bannerNotice,
            queuedCount: c.queuedOfflineActions,
          ),
          if (c.syncMode != SyncMode.liveStream || c.bannerNotice != null)
            const SizedBox(height: 12),
          // Greeting header
          Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'Hi, ${user.name.split(' ').first}',
                      style: Theme.of(context).textTheme.headlineMedium,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${user.hostelBlock} · ${_monthShort(now.month)} ${now.day}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              const DemoBadge(),
            ],
          ),
          const SizedBox(height: 14),
          // Dynamic 7-day date strip
          SizedBox(
            height: 66,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: 7,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (_, idx) {
                final day = DateTime(now.year, now.month, now.day).add(Duration(days: idx - 1));
                final isToday = idx == 1;
                return AnimatedContainer(
                  duration: AppTheme.fastMotion,
                  width: 50,
                  decoration: BoxDecoration(
                    gradient: isToday ? MessColors.emeraldHeroGradient : null,
                    color: isToday ? null : MessColors.surface,
                    borderRadius: BorderRadius.circular(17),
                    border: Border.all(
                      color: isToday ? Colors.transparent : MessColors.border,
                    ),
                    boxShadow: isToday ? MessColors.heroShadow : null,
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[
                      Text(
                        _weekdayShort(day.weekday),
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: isToday
                              ? MessColors.inkOnEmeraldMuted
                              : MessColors.inkMuted,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '${day.day}',
                        style: TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w800,
                          color: isToday ? MessColors.inkOnEmerald : MessColors.ink,
                        ),
                      ),
                      if (isToday)
                        Container(
                          margin: const EdgeInsets.only(top: 3),
                          width: 4,
                          height: 4,
                          decoration: const BoxDecoration(
                            color: MessColors.mintGlow,
                            shape: BoxShape.circle,
                          ),
                        ),
                    ],
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 16),
          // Meal selector pills
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: snap.slots.map((slot) {
              final selected = slot.mealId == snap.mealId;
              return InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () => c.selectMeal(slot.mealId),
                child: AnimatedContainer(
                  duration: AppTheme.fastMotion,
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    gradient: selected ? MessColors.emeraldHeroGradient : null,
                    color: selected ? null : MessColors.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: selected ? Colors.transparent : MessColors.border,
                    ),
                    boxShadow: selected ? MessColors.cardShadow : null,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: slot.isOpen
                              ? (selected ? MessColors.mintGlow : MessColors.herb)
                              : MessColors.inkMuted.withValues(alpha: 0.35),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        slot.label,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: selected ? MessColors.inkOnEmerald : MessColors.ink,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }).toList(growable: false),
          ),
          const SizedBox(height: 16),
          // Elevated Opt-out Action Hero with ArcGauge cutoff ring
          ElevatedMessCard(
            padding: const EdgeInsets.all(20),
            color: snap.studentOptedOut ? MessColors.herbTint : MessColors.surface,
            borderColor: snap.studentOptedOut
                ? MessColors.herb.withValues(alpha: 0.38)
                : MessColors.border,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            '${activeSlot.label.toUpperCase()} · CUTOFF ${activeSlot.cutoffLabel}',
                            style: const TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.7,
                              color: MessColors.inkMuted,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            snap.studentOptedOut
                                ? 'You skipped ${activeSlot.label}.'
                                : 'Are you eating ${activeSlot.label}?',
                            style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    ArcGauge(
                      value: activeSlot.isOpen ? 0.68 : 1.0,
                      label: activeSlot.isOpen ? '2h' : 'End',
                      size: 54,
                      strokeWidth: 5.5,
                      activeColor: snap.studentOptedOut
                          ? MessColors.herb
                          : (activeSlot.isOpen ? MessColors.terracotta : MessColors.inkMuted),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  snap.studentOptedOut
                      ? 'Kitchen headcount updated via server: ${snap.prepSheet.effectiveExpected} students.'
                      : 'Skipping before cutoff prevents 250 g of cooked food waste (DEMO PORTIONS).',
                  style: const TextStyle(fontSize: 13, color: MessColors.inkMuted),
                ),
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: snap.studentOptedOut
                        ? MessColors.emerald
                        : MessColors.terracotta,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: activeSlot.isOpen ? c.toggleStudentOptOut : null,
                  icon: Icon(
                    snap.studentOptedOut
                        ? Icons.undo_rounded
                        : Icons.no_meals_rounded,
                  ),
                  label: Text(
                    !activeSlot.isOpen
                        ? 'Cutoff Closed'
                        : (snap.studentOptedOut
                            ? "I'm Eating ${activeSlot.label} (Undo)"
                            : "I Won't Eat ${activeSlot.label}"),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          // Clean menu card with tinted category icons
          ElevatedMessCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        "Today's ${activeSlot.label} Menu",
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                    const DemoBadge(label: 'DEMO PORTIONS'),
                  ],
                ),
                const SizedBox(height: 12),
                ...activeSlot.items.map(
                  (item) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Row(
                      children: <Widget>[
                        Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            color: MessColors.canvas,
                            borderRadius: BorderRadius.circular(11),
                          ),
                          child: Icon(
                            _categoryIcon(item.category),
                            size: 17,
                            color: MessColors.emerald,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            item.name,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: MessColors.canvas,
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(color: MessColors.border),
                          ),
                          child: Text(
                            item.category,
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: MessColors.inkMuted,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          // Deterministic food impact card
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: <Color>[Color(0xFFE3F2EB), Color(0xFFEBF6F0)],
              ),
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: MessColors.emerald.withValues(alpha: 0.18)),
            ),
            child: Row(
              children: <Widget>[
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: MessColors.emerald,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(Icons.eco_rounded, color: MessColors.mintGlow, size: 22),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        '${MessMath.kgLabel(snap.prepSheet.activeOptOuts * 250)} kg avoided this meal',
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: MessColors.emerald,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${snap.prepSheet.activeOptOuts} opt-out(s) × 250 g demo portion = ${snap.prepSheet.activeOptOuts * 250} g (DEMO DATA).',
                        style: const TextStyle(fontSize: 12, color: MessColors.ink),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          // Collapsible profile & Meal Credits ArcGauge card
          Material(
            color: MessColors.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(24),
              side: const BorderSide(color: MessColors.border),
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: <Widget>[
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                  onTap: () => setState(() => _showProfileDetails = !_showProfileDetails),
                  leading: ArcGauge(
                    value: user.mealCredits / 30,
                    label: '${user.mealCredits}',
                    size: 46,
                    strokeWidth: 5,
                    activeColor: MessColors.terracotta,
                  ),
                  title: Text(
                    'Meal Credits: ${user.mealCredits}/30',
                    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5),
                  ),
                  subtitle: Text(
                    '${user.rollNo} · ${user.course} · DEMO DATA',
                    style: const TextStyle(fontSize: 12, color: MessColors.inkMuted),
                  ),
                  trailing: Icon(
                    _showProfileDetails
                        ? Icons.keyboard_arrow_up_rounded
                        : Icons.keyboard_arrow_down_rounded,
                  ),
                ),
                if (_showProfileDetails)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    child: Column(
                      children: <Widget>[
                        const Divider(color: MessColors.border),
                        _detailRow('Batch', user.batch),
                        _detailRow('Semester', user.semester),
                        _detailRow('Hostel', user.hostelBlock),
                        _detailRow(
                          'Demo Logic Estimate',
                          '${snap.predictedExpectedDemoLogic} eating (DEMO LOGIC)',
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _detailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Text(
              label,
              style: const TextStyle(fontSize: 12.5, color: MessColors.inkMuted),
            ),
          ),
          Text(
            value,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}
