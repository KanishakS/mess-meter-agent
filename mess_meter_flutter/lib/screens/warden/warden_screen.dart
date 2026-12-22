import 'package:flutter/material.dart';
import '../../app/app_controller.dart';
import '../../app/app_theme.dart';
import '../../domain/meal_state.dart';
import '../../domain/mess_math.dart';
import '../../widgets/brand_widgets.dart';

/// Flagship Warden Overview:
/// - Hero emerald saved-food slab with Prediction Accuracy ArcGauge
/// - Asymmetric KPI bento strip
/// - Stacked Food Composition Bar (Consumed / Leftover / Plate Loss)
/// - Anomaly Guard card & What-If simulator
/// - Grid-lined 7-Day Food Trend chart with color legend
/// - DEMO LOGIC silent non-responder estimate & leftover recommendations
class WardenScreen extends StatelessWidget {
  const WardenScreen({super.key, required this.controller});

  final AppController controller;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final summary = c.wardenSummary;
    final snap = c.snapshot;
    final whatIf = c.whatIfSheet;

    if (summary == null || snap == null || whatIf == null) {
      return const Center(child: CircularProgressIndicator(color: MessColors.emerald));
    }

    final totalPrep = summary.foodPreparedGrams <= 0 ? 1 : summary.foodPreparedGrams;
    final consumedFlex = ((summary.foodConsumedGrams / totalPrep) * 100).round().clamp(1, 100);
    final leftoverFlex = ((summary.foodLeftoverGrams / totalPrep) * 100).round().clamp(1, 100);
    final wastedFlex = ((summary.foodWastedGrams / totalPrep) * 100).round().clamp(1, 100);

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
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  'Warden Overview',
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
              ),
              const DemoBadge(label: 'DEMO DATA'),
            ],
          ),
          const SizedBox(height: 14),
          // Emerald Hero Saved-Food Card + Accuracy ArcGauge
          HeroEmeraldSlab(
            padding: const EdgeInsets.all(20),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      const Text(
                        'FOOD SAVED TODAY · ILLUSTRATIVE',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.9,
                          color: MessColors.inkOnEmeraldMuted,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '${MessMath.kgLabel(summary.foodSavedGrams)} kg',
                        style: const TextStyle(
                          fontSize: 42,
                          fontWeight: FontWeight.w900,
                          letterSpacing: -1.4,
                          color: MessColors.inkOnEmerald,
                          fontFeatures: <FontFeature>[FontFeature.tabularFigures()],
                        ),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        '74 pre-meal opt-outs × 250 g demo portion.',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: MessColors.inkOnEmeraldMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Column(
                  children: <Widget>[
                    ArcGauge(
                      value: summary.predictionAccuracyPercent / 100,
                      label: '${summary.predictionAccuracyPercent}%',
                      size: 68,
                      strokeWidth: 6.5,
                      activeColor: MessColors.mintGlow,
                      trackColor: Colors.white.withValues(alpha: 0.16),
                      textColor: MessColors.inkOnEmerald,
                    ),
                    const SizedBox(height: 5),
                    const Text(
                      'Accuracy',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: MessColors.inkOnEmeraldMuted,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          // Asymmetric metric strip
          Row(
            children: <Widget>[
              Expanded(
                child: _miniKpi(
                  '4 Meals Total',
                  MessMath.commaInt(summary.totalStudentsFourMeals),
                  MessColors.emerald,
                  Icons.groups_rounded,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _miniKpi(
                  'Leftover',
                  '${MessMath.kgLabel(summary.foodLeftoverGrams)} kg',
                  MessColors.amber,
                  Icons.inventory_2_rounded,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _miniKpi(
                  'Plate Loss',
                  '${MessMath.kgLabel(summary.foodWastedGrams)} kg',
                  MessColors.terracotta,
                  Icons.delete_outline_rounded,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          // Stacked Food Composition Bar
          ElevatedMessCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    const Expanded(
                      child: Text(
                        'Prepared Food Breakdown',
                        style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800),
                      ),
                    ),
                    Text(
                      '${MessMath.kgLabel(summary.foodPreparedGrams)} kg',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: MessColors.emerald,
                        fontFeatures: <FontFeature>[FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                ClipRRect(
                  borderRadius: BorderRadius.circular(99),
                  child: SizedBox(
                    height: 12,
                    child: Row(
                      children: <Widget>[
                        Expanded(
                          flex: consumedFlex,
                          child: Container(color: MessColors.emerald),
                        ),
                        Expanded(
                          flex: leftoverFlex,
                          child: Container(color: MessColors.amber),
                        ),
                        Expanded(
                          flex: wastedFlex,
                          child: Container(color: MessColors.terracotta),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 14,
                  runSpacing: 6,
                  children: <Widget>[
                    _LegendDot(
                      color: MessColors.emerald,
                      label: 'Consumed ${MessMath.kgLabel(summary.foodConsumedGrams)} kg',
                    ),
                    _LegendDot(
                      color: MessColors.amber,
                      label: 'Leftover ${MessMath.kgLabel(summary.foodLeftoverGrams)} kg',
                    ),
                    _LegendDot(
                      color: MessColors.terracotta,
                      label: 'Loss ${MessMath.kgLabel(summary.foodWastedGrams)} kg',
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          // Anomaly Guard control & alert list
          ElevatedMessCard(
            color: snap.prepSheet.isSafetyHold ? MessColors.amberTint : MessColors.surface,
            borderColor: snap.prepSheet.isSafetyHold
                ? MessColors.amber.withValues(alpha: 0.5)
                : MessColors.border,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    const Icon(Icons.shield_outlined, color: MessColors.amber),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'Anomaly Guard (15% Spike Rule)',
                        style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800),
                      ),
                    ),
                    DemoBadge(label: snap.prepSheet.isSafetyHold ? 'HOLD' : 'NORMAL'),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  snap.prepSheet.isSafetyHold
                      ? (snap.prepSheet.guardMessage ??
                          'Unusual spike — keeping the previous prep plan until reviewed.')
                      : 'Monitors opt-outs vs 7-day baseline. Spike >15% holds the previous safe prep plan.',
                  style: const TextStyle(fontSize: 13, color: MessColors.inkMuted),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: c.triggerAnomalyHold,
                  icon: const Icon(Icons.warning_amber_rounded),
                  label: const Text('Trigger Anomaly Safety Hold'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          // Interactive What-If Simulator
          ElevatedMessCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    const Expanded(
                      child: Text(
                        'What-If Prep Simulator',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: MessColors.emeraldTint,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        '${c.whatIfStudents} students',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w900,
                          color: MessColors.emerald,
                          fontFeatures: <FontFeature>[FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ],
                ),
                Slider(
                  value: c.whatIfStudents.toDouble(),
                  min: 0,
                  max: 500,
                  divisions: 100,
                  activeColor: MessColors.emerald,
                  onChanged: (v) => c.updateWhatIf(v.round()),
                ),
                Wrap(
                  spacing: 8,
                  children: <int>[0, 200, 342, 450].map((preset) {
                    final selected = c.whatIfStudents == preset;
                    return ActionChip(
                      label: Text('$preset'),
                      backgroundColor: selected ? MessColors.emerald : MessColors.canvas,
                      labelStyle: TextStyle(
                        fontWeight: FontWeight.w800,
                        color: selected ? MessColors.inkOnEmerald : MessColors.ink,
                      ),
                      side: BorderSide(
                        color: selected ? MessColors.emerald : MessColors.border,
                      ),
                      onPressed: () => c.updateWhatIf(preset),
                    );
                  }).toList(growable: false),
                ),
                const SizedBox(height: 12),
                if (whatIf.isSnacks)
                  Text(
                    'Chai: ${MessMath.litresLabel(whatIf.chaiMl)} L  ·  Pakode: ${MessMath.kgLabel(whatIf.pakodeGrams)} kg',
                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
                  )
                else
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: _whatIfStat('Rice', '${MessMath.kgLabel(whatIf.riceGrams)} kg', MessColors.emerald),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _whatIfStat('Dal', '${MessMath.kgLabel(whatIf.dalGrams)} kg', MessColors.terracotta),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _whatIfStat('Veg', '${MessMath.kgLabel(whatIf.vegGrams)} kg', MessColors.herb),
                      ),
                    ],
                  ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          // Grid-lined 7-Day Food Trend chart
          ElevatedMessCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        '7-Day Food Trend (kg)',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                      ),
                    ),
                    DemoBadge(label: 'DEMO DATA'),
                  ],
                ),
                const SizedBox(height: 8),
                const Wrap(
                  spacing: 14,
                  runSpacing: 4,
                  children: <Widget>[
                    _LegendDot(color: MessColors.surfaceAlt, label: 'Prepared'),
                    _LegendDot(color: MessColors.emerald, label: 'Consumed'),
                    _LegendDot(color: MessColors.terracotta, label: 'Leftover'),
                  ],
                ),
                const SizedBox(height: 14),
                SizedBox(
                  height: 158,
                  child: Stack(
                    children: <Widget>[
                      // Subtle horizontal guide lines
                      Column(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: List<Widget>.generate(
                          4,
                          (_) => Container(
                            height: 1,
                            color: MessColors.border.withValues(alpha: 0.65),
                          ),
                        ),
                      ),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: summary.trendPoints.map((pt) {
                          const maxG = 280000;
                          final prepH = (pt.preparedGrams / maxG).clamp(0.08, 1.0);
                          final usedH = (pt.consumedGrams / maxG).clamp(0.08, 1.0);
                          final leftH = (pt.leftoverGrams / maxG).clamp(0.05, 1.0);
                          return Expanded(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: <Widget>[
                                Expanded(
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: <Widget>[
                                      _bar(prepH, MessColors.surfaceAlt),
                                      const SizedBox(width: 2.5),
                                      _bar(
                                        usedH,
                                        pt.isToday ? MessColors.emerald : MessColors.herb,
                                      ),
                                      const SizedBox(width: 2.5),
                                      _bar(leftH, MessColors.terracotta),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  pt.label,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: pt.isToday ? FontWeight.w800 : FontWeight.w600,
                                    color: pt.isToday
                                        ? MessColors.emerald
                                        : MessColors.inkMuted,
                                  ),
                                ),
                              ],
                            ),
                          );
                        }).toList(growable: false),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          // Silent Non-Responder DEMO LOGIC card
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: MessColors.emeraldTint,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: MessColors.emerald.withValues(alpha: 0.2)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        'Silent Non-Responder Prediction',
                        style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800),
                      ),
                    ),
                    DemoBadge(label: 'DEMO LOGIC'),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'Predicted eating: ${snap.predictedExpectedDemoLogic} students '
                  '(effective ${snap.prepSheet.effectiveExpected} − ${snap.silentNonResponderEstimate} silent estimate). '
                  'Never presented as live pilot attendance.',
                  style: const TextStyle(fontSize: 12.5, color: MessColors.ink),
                ),
              ],
            ),
          ),
          if (summary.recommendations.isNotEmpty) ...<Widget>[
            const SizedBox(height: 16),
            const Text(
              'Leftover Learning Recommendations',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            ...summary.recommendations.map(
              (rec) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: ElevatedMessCard(
                  padding: const EdgeInsets.all(14),
                  radius: 18,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        '${rec.displayDish}: ${rec.previousPortionGrams} g → ${rec.suggestedPortionGrams} g/student',
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: MessColors.emerald,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        rec.reason,
                        style: const TextStyle(fontSize: 12.5, color: MessColors.inkMuted),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _miniKpi(String label, String value, Color accent, IconData icon) {
    return ElevatedMessCard(
      padding: const EdgeInsets.all(12),
      radius: 20,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(icon, size: 16, color: accent),
          const SizedBox(height: 6),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              color: MessColors.inkMuted,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w900,
              color: accent,
              fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }

  Widget _whatIfStat(String label, String value, Color accent) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: BoxDecoration(
        color: MessColors.canvas,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: MessColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            label,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: MessColors.inkMuted,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: TextStyle(
              fontSize: 16.5,
              fontWeight: FontWeight.w900,
              color: accent,
              fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }

  Widget _bar(double heightFactor, Color color) {
    return FractionallySizedBox(
      heightFactor: heightFactor,
      child: Container(
        width: 7,
        decoration: BoxDecoration(
          color: color,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(5)),
        ),
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Container(
          width: 9,
          height: 9,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(3),
            border: Border.all(color: MessColors.border),
          ),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: MessColors.inkMuted,
          ),
        ),
      ],
    );
  }
}
