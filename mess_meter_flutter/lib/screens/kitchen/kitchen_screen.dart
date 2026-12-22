import 'package:flutter/material.dart';
import '../../app/app_controller.dart';
import '../../app/app_theme.dart';
import '../../domain/meal_state.dart';
import '../../domain/mess_math.dart';
import '../../widgets/brand_widgets.dart';

/// Flagship Kitchen Command Screen:
/// - Layered gradient emerald HeroEmeraldSlab with 68pt tabular-nums counter
/// - Two-stage cooking bar (Pakka batch / Top-up ready until)
/// - Dish cards with circular tinted icons & exact gram pills
/// - Snacks strictly displays Chai (L) & Pakode (kg)
/// - Voice dock with SoundwaveIndicator + Proposal card + Connector timeline
class KitchenScreen extends StatefulWidget {
  const KitchenScreen({super.key, required this.controller});

  final AppController controller;

  @override
  State<KitchenScreen> createState() => _KitchenScreenState();
}

class _KitchenScreenState extends State<KitchenScreen> {
  final TextEditingController _voiceInputCtrl =
      TextEditingController(text: '360 students honge');
  int _leftoverGrams = 5000;
  String _selectedDish = 'rice';

  @override
  void dispose() {
    _voiceInputCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final snap = c.snapshot;
    if (snap == null) {
      return const Center(child: CircularProgressIndicator(color: MessColors.emerald));
    }

    final prep = snap.prepSheet;
    final ratioBase = prep.topUpBoundStudents <= 0 ? 1 : prep.topUpBoundStudents;
    final pakkaFraction = (prep.pakkaBatchStudents / ratioBase).clamp(0.0, 1.0);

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
          // Meal switcher chips
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: snap.slots.map((slot) {
                final selected = slot.mealId == snap.mealId;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    selected: selected,
                    label: Text(slot.label),
                    showCheckmark: false,
                    selectedColor: MessColors.emerald,
                    labelStyle: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: selected ? MessColors.inkOnEmerald : MessColors.ink,
                    ),
                    backgroundColor: MessColors.surface,
                    side: BorderSide(
                      color: selected ? MessColors.emerald : MessColors.border,
                    ),
                    onSelected: (_) => c.selectMeal(slot.mealId),
                  ),
                );
              }).toList(growable: false),
            ),
          ),
          const SizedBox(height: 12),
          // Anomaly Safety Hold Banner
          if (prep.isSafetyHold) ...<Widget>[
            ElevatedMessCard(
              padding: const EdgeInsets.all(14),
              color: MessColors.amberTint,
              borderColor: MessColors.amber.withValues(alpha: 0.45),
              radius: 20,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  const Icon(Icons.shield_rounded, color: MessColors.amber),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        const Text(
                          'SAFETY HOLD ACTIVE',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.8,
                            color: MessColors.amber,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          prep.guardMessage ??
                              'Unusual spike — keeping the previous prep plan until reviewed.',
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: MessColors.ink,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],
          // HERO SLAB — Layered Forest Emerald with 68pt tabular-nums counter
          HeroEmeraldSlab(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: <Widget>[
                    Text(
                      '${prep.mealType.toUpperCase()} · PLAN v${prep.planVersion}',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.9,
                        color: MessColors.inkOnEmeraldMuted,
                      ),
                    ),
                    const DemoBadge(label: 'DEMO DATA', onDark: true),
                  ],
                ),
                const SizedBox(height: 8),
                AnimatedSwitcher(
                  duration: AppTheme.fastMotion,
                  transitionBuilder: (child, anim) => ScaleTransition(
                    scale: Tween<double>(begin: 0.94, end: 1.0).animate(anim),
                    child: FadeTransition(opacity: anim, child: child),
                  ),
                  child: Text(
                    '${prep.effectiveExpected}',
                    key: ValueKey<int>(prep.effectiveExpected),
                    style: const TextStyle(
                      fontSize: 68, // >= 56pt requirement!
                      fontWeight: FontWeight.w900,
                      height: 0.98,
                      letterSpacing: -2.2,
                      color: MessColors.inkOnEmerald,
                      fontFeatures: <FontFeature>[FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'students expected · ${prep.activeOptOuts} active opt-out(s)',
                  style: const TextStyle(
                    fontSize: 13.5,
                    color: MessColors.inkOnEmeraldMuted,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 16),
                // Two-stage cooking meter
                Container(
                  padding: const EdgeInsets.all(13),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(17),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.1),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Wrap(
                        spacing: 12,
                        runSpacing: 4,
                        children: <Widget>[
                          Text(
                            'Pakka batch: ${prep.pakkaBatchStudents} students',
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                              color: MessColors.inkOnEmerald,
                            ),
                          ),
                          Text(
                            'Top-up ready until: ${prep.topUpBoundStudents} students',
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: MessColors.inkOnEmeraldMuted,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 9),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(99),
                        child: LinearProgressIndicator(
                          value: pakkaFraction,
                          minHeight: 8,
                          backgroundColor: Colors.white.withValues(alpha: 0.16),
                          valueColor: const AlwaysStoppedAnimation<Color>(MessColors.mintGlow),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          // Quantity cards — Snacks NEVER shows rice/dal/veg!
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  prep.isSnacks ? 'Snacks Quantities' : 'Cook Quantities',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              const DemoBadge(label: 'DEMO PORTIONS'),
            ],
          ),
          const SizedBox(height: 10),
          if (prep.isSnacks) ...<Widget>[
            _quantityCard(
              icon: Icons.local_cafe_rounded,
              title: 'Masala Chai',
              valueLabel: '${MessMath.litresLabel(prep.chaiMl)} L',
              subLabel: '${MessMath.commaInt(prep.chaiMl)} ml',
              perStudentLabel: '${MessMath.chaiMlPerStudent} ml/st',
              color: MessColors.terracotta,
              tint: MessColors.terracottaTint,
              fraction: 0.72,
            ),
            const SizedBox(height: 10),
            _quantityCard(
              icon: Icons.local_fire_department_rounded,
              title: 'Onion Pakode',
              valueLabel: '${MessMath.kgLabel(prep.pakodeGrams)} kg',
              subLabel: '${MessMath.commaInt(prep.pakodeGrams)} g',
              perStudentLabel: '${MessMath.pakodeGramsPerStudent} g/st',
              color: MessColors.amber,
              tint: MessColors.amberTint,
              fraction: 0.65,
            ),
          ] else ...<Widget>[
            _quantityCard(
              icon: Icons.rice_bowl_rounded,
              title: 'Steamed Rice (Chawal)',
              valueLabel: '${MessMath.kgLabel(prep.riceGrams)} kg',
              subLabel: '${MessMath.commaInt(prep.riceGrams)} g',
              perStudentLabel: '${prep.ricePerStudentGrams} g/st',
              color: MessColors.emerald,
              tint: MessColors.emeraldTint,
              fraction: 0.85,
            ),
            const SizedBox(height: 10),
            _quantityCard(
              icon: Icons.soup_kitchen_rounded,
              title: 'Dal',
              valueLabel: '${MessMath.kgLabel(prep.dalGrams)} kg',
              subLabel: '${MessMath.commaInt(prep.dalGrams)} g',
              perStudentLabel: '${prep.dalPerStudentGrams} g/st',
              color: MessColors.terracotta,
              tint: MessColors.terracottaTint,
              fraction: 0.45,
            ),
            const SizedBox(height: 10),
            _quantityCard(
              icon: Icons.eco_rounded,
              title: 'Veg (Sabzi)',
              valueLabel: '${MessMath.kgLabel(prep.vegGrams)} kg',
              subLabel: '${MessMath.commaInt(prep.vegGrams)} g',
              perStudentLabel: '${prep.vegPerStudentGrams} g/st',
              color: MessColors.herb,
              tint: MessColors.herbTint,
              fraction: 0.62,
            ),
          ],
          const SizedBox(height: 16),
          // Hindi Voice Control Dock
          ElevatedMessCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                const Row(
                  children: <Widget>[
                    Icon(Icons.record_voice_over_rounded, color: MessColors.emerald),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Gnani Hindi Voice Proxy',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                      ),
                    ),
                    DemoBadge(label: 'SERVER ONLY'),
                  ],
                ),
                const SizedBox(height: 12),
                ElevatedButton.icon(
                  onPressed: c.triggerSunao,
                  icon: const Icon(Icons.volume_up_rounded),
                  label: const Text('Sunao'),
                ),
                if (c.lastVoiceSpeak != null) ...<Widget>[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: MessColors.emeraldTint,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: MessColors.emerald.withValues(alpha: 0.2),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        const Row(
                          children: <Widget>[
                            SoundwaveIndicator(),
                            SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                'HINDI SCRIPT · DETERMINISTIC',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.7,
                                  color: MessColors.emerald,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          c.lastVoiceSpeak!.text,
                          style: const TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w700,
                            color: MessColors.emerald,
                            height: 1.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                if (c.voiceError != null) ...<Widget>[
                  const SizedBox(height: 8),
                  Text(
                    c.voiceError!,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: MessColors.amber,
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                const Divider(color: MessColors.border),
                const SizedBox(height: 10),
                TextField(
                  controller: _voiceInputCtrl,
                  decoration: InputDecoration(
                    labelText: 'Bol Ke Sudhaaro transcript (demo mic input)',
                    prefixIcon: const Icon(Icons.mic_none_rounded, size: 19),
                    filled: true,
                    fillColor: MessColors.canvas,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(15),
                      borderSide: const BorderSide(color: MessColors.border),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: () => c.submitVoiceCorrection(_voiceInputCtrl.text),
                  icon: const Icon(Icons.mic_rounded),
                  label: const Text('Bol Ke Sudhaaro'),
                ),
                if (c.pendingProposal != null) ...<Widget>[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: MessColors.terracottaTint,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: MessColors.terracotta.withValues(alpha: 0.4),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        Text(
                          'You said: ${c.pendingProposal!.displaySummary}',
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 2),
                        const Text(
                          'Apply this correction?',
                          style: TextStyle(fontSize: 13, color: MessColors.inkMuted),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: <Widget>[
                            Expanded(
                              child: ElevatedButton(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: MessColors.emerald,
                                ),
                                onPressed: c.confirmVoiceProposal,
                                child: const Text('Confirm'),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: OutlinedButton(
                                onPressed: c.cancelVoiceProposal,
                                child: const Text('Cancel'),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
          // Deterministic Leftover Logger
          ElevatedMessCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                const Row(
                  children: <Widget>[
                    Icon(Icons.scale_rounded, color: MessColors.terracotta, size: 20),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Record Post-Meal Leftover',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  children: <String>['rice', 'dal', 'veg'].map((dish) {
                    final active = _selectedDish == dish;
                    return ChoiceChip(
                      selected: active,
                      showCheckmark: false,
                      label: Text(dish.toUpperCase()),
                      selectedColor: MessColors.emerald,
                      labelStyle: TextStyle(
                        color: active ? MessColors.inkOnEmerald : MessColors.ink,
                        fontWeight: FontWeight.w700,
                      ),
                      onSelected: (_) => setState(() => _selectedDish = dish),
                    );
                  }).toList(growable: false),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 2,
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: <Widget>[
                    const Text(
                      'Leftover measured',
                      style: TextStyle(fontSize: 12.5, color: MessColors.inkMuted),
                    ),
                    Text(
                      '${MessMath.kgLabel(_leftoverGrams)} kg (${MessMath.commaInt(_leftoverGrams)} g)',
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontFeatures: <FontFeature>[FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
                Slider(
                  value: _leftoverGrams.toDouble(),
                  min: 0,
                  max: 10000,
                  divisions: 20,
                  activeColor: MessColors.terracotta,
                  onChanged: (v) => setState(() => _leftoverGrams = v.round()),
                ),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(backgroundColor: MessColors.terracotta),
                  onPressed: () => c.logLeftover(
                    dish: _selectedDish,
                    leftoverGrams: _leftoverGrams,
                  ),
                  icon: const Icon(Icons.check_rounded),
                  label: const Text('Log Leftover'),
                ),
                if (c.lastLeftoverRec != null) ...<Widget>[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(13),
                    decoration: BoxDecoration(
                      color: MessColors.herbTint,
                      borderRadius: BorderRadius.circular(15),
                    ),
                    child: Text(
                      'Next suggestion: ${c.lastLeftoverRec!.suggestedPortionGrams} g/student — ${c.lastLeftoverRec!.reason}',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: MessColors.herb,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
          // Live Activity Timeline with connector dots
          const Text(
            'Live Activity Feed',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          ElevatedMessCard(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Column(
              children: snap.activityFeed.take(5).toList().asMap().entries.map((entry) {
                final idx = entry.key;
                final item = entry.value;
                final isLast = idx == snap.activityFeed.take(5).length - 1;
                final dotColor = switch (item.eventType) {
                  'anomaly_hold' => MessColors.amber,
                  'opt_out' => MessColors.terracotta,
                  'undo_opt_out' => MessColors.herb,
                  _ => MessColors.emerald,
                };
                return IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      SizedBox(
                        width: 20,
                        child: Column(
                          children: <Widget>[
                            const SizedBox(height: 5),
                            Container(
                              width: 10,
                              height: 10,
                              decoration: BoxDecoration(
                                color: dotColor,
                                shape: BoxShape.circle,
                              ),
                            ),
                            if (!isLast)
                              Expanded(
                                child: Container(
                                  width: 2,
                                  color: MessColors.border,
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Padding(
                          padding: EdgeInsets.only(bottom: isLast ? 0 : 12),
                          child: Text(
                            item.message,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              height: 1.35,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(growable: false),
            ),
          ),
        ],
      ),
    );
  }

  Widget _quantityCard({
    required IconData icon,
    required String title,
    required String valueLabel,
    required String subLabel,
    required String perStudentLabel,
    required Color color,
    required Color tint,
    required double fraction,
  }) {
    return ElevatedMessCard(
      padding: const EdgeInsets.all(16),
      radius: 22,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: tint,
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(icon, color: color, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      title,
                      style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800),
                    ),
                    Text(
                      subLabel,
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: MessColors.inkMuted,
                        fontFeatures: <FontFeature>[FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                valueLabel,
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                  color: color,
                  fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(99),
                  child: LinearProgressIndicator(
                    value: fraction,
                    minHeight: 8,
                    backgroundColor: MessColors.surfaceAlt,
                    valueColor: AlwaysStoppedAnimation<Color>(color),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: MessColors.canvas,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: MessColors.border),
                ),
                child: Text(
                  perStudentLabel,
                  style: const TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: MessColors.inkMuted,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
