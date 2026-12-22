import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../app/app_controller.dart';
import '../app/app_theme.dart';
import '../demo/demo_director.dart';
import '../domain/meal_state.dart';

/// Geometric vessel + gauge monogram replacing the old robot icon.
class MessBrandMark extends StatelessWidget {
  const MessBrandMark({super.key, this.size = 38, this.inverted = false});

  final double size;
  final bool inverted;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(size * 0.28),
        boxShadow: inverted
            ? null
            : const <BoxShadow>[
                BoxShadow(
                  color: Color(0x260F3D34),
                  blurRadius: 10,
                  offset: Offset(0, 4),
                ),
              ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Image.asset(
        'assets/icon/app_icon.png',
        fit: BoxFit.cover,
        filterQuality: FilterQuality.high,
      ),
    );
  }
}

/// Elevated white porcelain card with subtle warm ambient shadow.
class ElevatedMessCard extends StatelessWidget {
  const ElevatedMessCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.color = MessColors.surface,
    this.borderColor = MessColors.border,
    this.radius = 24,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color color;
  final Color borderColor;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: borderColor),
        boxShadow: MessColors.cardShadow,
      ),
      child: child,
    );
  }
}

/// Rich Forest Emerald gradient hero slab with subtle concentric arc motif.
class HeroEmeraldSlab extends StatelessWidget {
  const HeroEmeraldSlab({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(22),
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: MessColors.emeraldHeroGradient,
        borderRadius: BorderRadius.circular(28),
        boxShadow: MessColors.heroShadow,
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: <Widget>[
          Positioned(
            right: -36,
            top: -42,
            child: Container(
              width: 150,
              height: 150,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.08),
                  width: 24,
                ),
              ),
            ),
          ),
          Positioned(
            right: 18,
            bottom: -58,
            child: Container(
              width: 120,
              height: 120,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: MessColors.mintGlow.withValues(alpha: 0.06),
              ),
            ),
          ),
          Padding(padding: padding, child: child),
        ],
      ),
    );
  }
}

/// Compact circular progress ring used for meal credits, cutoff, and accuracy.
class ArcGauge extends StatelessWidget {
  const ArcGauge({
    super.key,
    required this.value,
    required this.label,
    this.size = 56,
    this.strokeWidth = 6,
    this.activeColor = MessColors.emerald,
    this.trackColor = MessColors.surfaceAlt,
    this.textColor = MessColors.ink,
  });

  final double value;
  final String label;
  final double size;
  final double strokeWidth;
  final Color activeColor;
  final Color trackColor;
  final Color textColor;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _ArcGaugePainter(
          progress: value.clamp(0.0, 1.0),
          activeColor: activeColor,
          trackColor: trackColor,
          strokeWidth: strokeWidth,
        ),
        child: Center(
          child: Text(
            label,
            style: TextStyle(
              fontSize: size * 0.24,
              fontWeight: FontWeight.w900,
              color: textColor,
              fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
            ),
          ),
        ),
      ),
    );
  }
}

class _ArcGaugePainter extends CustomPainter {
  const _ArcGaugePainter({
    required this.progress,
    required this.activeColor,
    required this.trackColor,
    required this.strokeWidth,
  });

  final double progress;
  final Color activeColor;
  final Color trackColor;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (math.min(size.width, size.height) - strokeWidth) / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);

    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    final activePaint = Paint()
      ..color = activeColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    canvas.drawArc(rect, 0, math.pi * 2, false, trackPaint);
    canvas.drawArc(
      rect,
      -math.pi / 2,
      math.pi * 2 * progress,
      false,
      activePaint,
    );
  }

  @override
  bool shouldRepaint(_ArcGaugePainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.activeColor != activeColor;
}

/// Decorative soundwave bars shown inside the Hindi Sunao TTS box.
class SoundwaveIndicator extends StatelessWidget {
  const SoundwaveIndicator({super.key, this.color = MessColors.emerald});

  final Color color;

  @override
  Widget build(BuildContext context) {
    const heights = <double>[8, 16, 12, 20, 10, 15, 9];
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: heights
          .map(
            (h) => Container(
              width: 3,
              height: h,
              margin: const EdgeInsets.only(right: 3),
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(99),
              ),
            ),
          )
          .toList(growable: false),
    );
  }
}

class DemoBadge extends StatelessWidget {
  const DemoBadge({
    super.key,
    this.label = 'DEMO DATA',
    this.onDark = false,
  });

  final String label;
  final bool onDark;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: onDark
            ? Colors.white.withValues(alpha: 0.14)
            : MessColors.surfaceAlt,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: onDark
              ? Colors.white.withValues(alpha: 0.24)
              : MessColors.border,
        ),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 9.5,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.75,
          color: onDark ? MessColors.inkOnEmerald : MessColors.inkMuted,
        ),
      ),
    );
  }
}

class SyncStatusPill extends StatelessWidget {
  const SyncStatusPill({super.key, required this.mode});

  final SyncMode mode;

  @override
  Widget build(BuildContext context) {
    final (label, dotColor, bg, fg) = switch (mode) {
      SyncMode.liveStream => (
          'Live',
          MessColors.herb,
          MessColors.herbTint,
          MessColors.herb,
        ),
      SyncMode.pollingFallback => (
          '1.5s Poll',
          MessColors.amber,
          MessColors.amberTint,
          MessColors.amber,
        ),
      SyncMode.offline => (
          'Offline',
          MessColors.danger,
          MessColors.dangerTint,
          MessColors.danger,
        ),
      SyncMode.stale => (
          'Stale',
          MessColors.amber,
          MessColors.amberTint,
          MessColors.amber,
        ),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: dotColor.withValues(alpha: 0.22)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: fg,
            ),
          ),
        ],
      ),
    );
  }
}

/// Tactile segmented pill switcher with icons & elevated active pill.
class RoleSwitcherDock extends StatelessWidget {
  const RoleSwitcherDock({
    super.key,
    required this.activeRole,
    required this.onSelect,
  });

  final UserRole activeRole;
  final ValueChanged<UserRole> onSelect;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: MessColors.surfaceAlt,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: MessColors.border),
      ),
      child: Row(
        children: UserRole.values.map((role) {
          final isSelected = role == activeRole;
          final (label, icon) = switch (role) {
            UserRole.student => ('Student', Icons.school_rounded),
            UserRole.kitchen => ('Kitchen', Icons.soup_kitchen_rounded),
            UserRole.warden => ('Warden', Icons.insights_rounded),
          };
          return Expanded(
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () => onSelect(role),
              child: AnimatedContainer(
                duration: AppTheme.fastMotion,
                curve: Curves.easeOutCubic,
                padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
                decoration: BoxDecoration(
                  gradient: isSelected ? MessColors.emeraldHeroGradient : null,
                  borderRadius: BorderRadius.circular(14),
                  boxShadow: isSelected
                      ? const <BoxShadow>[
                          BoxShadow(
                            color: Color(0x280F3D34),
                            blurRadius: 10,
                            offset: Offset(0, 4),
                          ),
                        ]
                      : null,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[
                    Icon(
                      icon,
                      size: 15,
                      color: isSelected
                          ? MessColors.mintGlow
                          : MessColors.inkMuted,
                    ),
                    const SizedBox(width: 5),
                    Flexible(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                          color: isSelected
                              ? MessColors.inkOnEmerald
                              : MessColors.inkMuted,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }).toList(growable: false),
      ),
    );
  }
}

class OfflineOrNoticeBanner extends StatelessWidget {
  const OfflineOrNoticeBanner({
    super.key,
    required this.syncMode,
    this.notice,
    this.queuedCount = 0,
  });

  final SyncMode syncMode;
  final String? notice;
  final int queuedCount;

  @override
  Widget build(BuildContext context) {
    if (syncMode == SyncMode.liveStream && (notice == null || notice!.isEmpty)) {
      return const SizedBox.shrink();
    }
    final isOffline = syncMode == SyncMode.offline;
    final bg = isOffline ? MessColors.dangerTint : MessColors.emeraldTint;
    final border = isOffline
        ? MessColors.danger.withValues(alpha: 0.35)
        : MessColors.emerald.withValues(alpha: 0.22);
    final fg = isOffline ? MessColors.danger : MessColors.emerald;
    final icon = isOffline ? Icons.cloud_off_rounded : Icons.check_circle_outline_rounded;
    final text = notice ??
        (isOffline
            ? 'Offline mode — showing last-known snapshot ($queuedCount queued).'
            : 'Synced.');

    return AnimatedContainer(
      duration: AppTheme.fastMotion,
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(icon, size: 18, color: fg),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: fg,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class EditorialStateView extends StatelessWidget {
  const EditorialStateView({
    super.key,
    required this.state,
    required this.onRetry,
  });

  final UiViewState state;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: ElevatedMessCard(
          padding: const EdgeInsets.all(26),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              if (state == UiViewState.loading) ...<Widget>[
                const CircularProgressIndicator(color: MessColors.emerald),
                const SizedBox(height: 16),
                const Text(
                  'Syncing authoritative meal plan…',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                ),
              ] else if (state == UiViewState.empty) ...<Widget>[
                const Icon(Icons.inbox_outlined, size: 42, color: MessColors.inkMuted),
                const SizedBox(height: 12),
                const Text(
                  'No meals scheduled yet',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Seed demo data or check back once the mess roster publishes.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: MessColors.inkMuted),
                ),
                const SizedBox(height: 16),
                ElevatedButton(onPressed: onRetry, child: const Text('Load Demo Data')),
              ] else ...<Widget>[
                const Icon(Icons.error_outline_rounded, size: 42, color: MessColors.danger),
                const SizedBox(height: 12),
                const Text(
                  'Could not reach Serverpod API',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Last-known data stays safe. Retry or switch to offline demo mode.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: MessColors.inkMuted),
                ),
                const SizedBox(height: 16),
                ElevatedButton(onPressed: onRetry, child: const Text('Retry Sync')),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

void showDemoDirectorSheet(BuildContext context, AppController controller) {
  final director = DemoDirector(controller);
  showModalBottomSheet<void>(
    context: context,
    backgroundColor: MessColors.canvas,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
    ),
    builder: (ctx) {
      return SafeArea(
        child: DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.74,
          minChildSize: 0.45,
          maxChildSize: 0.92,
          builder: (_, scrollCtrl) {
            return ListView(
              controller: scrollCtrl,
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
              children: <Widget>[
                Center(
                  child: Container(
                    width: 44,
                    height: 4,
                    decoration: BoxDecoration(
                      color: MessColors.border,
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                const Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        'Demo Director & Edge States',
                        style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
                      ),
                    ),
                    DemoBadge(label: 'TRACK 1'),
                  ],
                ),
                const SizedBox(height: 6),
                const Text(
                  'Run the exact hackathon acceptance sequence or simulate sync & voice faults.',
                  style: TextStyle(fontSize: 13, color: MessColors.inkMuted),
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: <Widget>[
                    ActionChip(
                      label: const Text('Live Stream'),
                      onPressed: () => controller.setSyncMode(SyncMode.liveStream),
                    ),
                    ActionChip(
                      label: const Text('1.5s Polling'),
                      onPressed: () => controller.setSyncMode(SyncMode.pollingFallback),
                    ),
                    ActionChip(
                      label: const Text('Airplane Mode'),
                      onPressed: () => controller.setSyncMode(SyncMode.offline),
                    ),
                    ActionChip(
                      label: const Text('Voice Timeout'),
                      onPressed: () => controller.toggleSimulateVoiceFailure(
                        !controller.simulateVoiceFailure,
                      ),
                    ),
                    ActionChip(
                      label: const Text('Loading UI'),
                      onPressed: () {
                        controller.setViewState(UiViewState.loading);
                        Navigator.pop(ctx);
                      },
                    ),
                    ActionChip(
                      label: const Text('Empty UI'),
                      onPressed: () {
                        controller.setViewState(UiViewState.empty);
                        Navigator.pop(ctx);
                      },
                    ),
                    ActionChip(
                      label: const Text('Server Error'),
                      onPressed: () {
                        controller.setViewState(UiViewState.serverError);
                        Navigator.pop(ctx);
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                ...DemoDirector.steps.map(
                  (step) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Material(
                      color: MessColors.surface,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18),
                        side: const BorderSide(color: MessColors.border),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 4,
                        ),
                        leading: CircleAvatar(
                          backgroundColor: MessColors.emeraldTint,
                          foregroundColor: MessColors.emerald,
                          child: Text(
                            '${step.index}',
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                        ),
                        title: Text(
                          step.title,
                          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                        ),
                        subtitle: Text(
                          step.caption,
                          style: const TextStyle(fontSize: 12, color: MessColors.inkMuted),
                        ),
                        trailing: const Icon(Icons.play_arrow_rounded, color: MessColors.emerald),
                        onTap: () async {
                          Navigator.pop(ctx);
                          await director.runStep(step.index);
                        },
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      );
    },
  );
}
