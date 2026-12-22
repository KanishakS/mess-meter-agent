import 'package:flutter/material.dart';
import '../domain/meal_state.dart';
import '../screens/kitchen/kitchen_screen.dart';
import '../screens/login/login_screen.dart';
import '../screens/student/student_screen.dart';
import '../screens/warden/warden_screen.dart';
import '../widgets/brand_widgets.dart';
import 'app_controller.dart';
import 'app_theme.dart';

/// Root workspace router rendering Login or the shared role shell.
/// On wide desktop screens, centers the workspace inside a crisp elevated
/// editorial frame over a soft warm backdrop; on phones, goes full-bleed.
class AppRouter extends StatelessWidget {
  const AppRouter({super.key, required this.controller});

  final AppController controller;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final user = controller.currentUser;
        if (user == null) {
          return LoginScreen(controller: controller);
        }

        return LayoutBuilder(
          builder: (context, constraints) {
            final isWide = constraints.maxWidth >= 700;

            final shellContent = Column(
              children: <Widget>[
                // Sleek shared top bar
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 12, 8),
                  child: Row(
                    children: <Widget>[
                      const MessBrandMark(size: 36),
                      const SizedBox(width: 10),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              'Mess-Meter',
                              style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.4,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            Text(
                              'TRACK 1 · NOVEX',
                              style: TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.9,
                                color: MessColors.inkMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      SyncStatusPill(mode: controller.syncMode),
                      const SizedBox(width: 6),
                      Material(
                        color: MessColors.surface,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                          side: const BorderSide(color: MessColors.border),
                        ),
                        child: IconButton(
                          visualDensity: VisualDensity.compact,
                          tooltip: 'Demo Director',
                          onPressed: () => showDemoDirectorSheet(context, controller),
                          icon: const Icon(
                            Icons.auto_fix_high_rounded,
                            size: 19,
                            color: MessColors.emerald,
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                      Material(
                        color: MessColors.surface,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                          side: const BorderSide(color: MessColors.border),
                        ),
                        child: IconButton(
                          visualDensity: VisualDensity.compact,
                          tooltip: 'Sign out',
                          onPressed: controller.logout,
                          icon: const Icon(
                            Icons.logout_rounded,
                            size: 19,
                            color: MessColors.inkMuted,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  child: RoleSwitcherDock(
                    activeRole: user.role,
                    onSelect: controller.switchRole,
                  ),
                ),
                Expanded(
                  child: AnimatedSwitcher(
                    duration: AppTheme.fastMotion,
                    switchInCurve: Curves.easeOutCubic,
                    child: switch (controller.viewState) {
                      UiViewState.ready => KeyedSubtree(
                          key: ValueKey<UserRole>(user.role),
                          child: switch (user.role) {
                            UserRole.student => StudentScreen(controller: controller),
                            UserRole.kitchen => KitchenScreen(controller: controller),
                            UserRole.warden => WardenScreen(controller: controller),
                          },
                        ),
                      _ => EditorialStateView(
                          state: controller.viewState,
                          onRetry: controller.resetDemo,
                        ),
                    },
                  ),
                ),
              ],
            );

            if (!isWide) {
              return Scaffold(body: SafeArea(child: shellContent));
            }

            return Scaffold(
              body: Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: <Color>[Color(0xFFE7E0D0), Color(0xFFF3EFE6), Color(0xFFE2ECE8)],
                  ),
                ),
                child: SafeArea(
                  child: Center(
                    child: Container(
                      width: 560,
                      margin: const EdgeInsets.symmetric(vertical: 16),
                      decoration: BoxDecoration(
                        color: MessColors.canvas,
                        borderRadius: BorderRadius.circular(32),
                        border: Border.all(color: MessColors.border, width: 1.2),
                        boxShadow: const <BoxShadow>[
                          BoxShadow(
                            color: Color(0x1C0F3D34),
                            blurRadius: 48,
                            offset: Offset(0, 22),
                          ),
                          BoxShadow(
                            color: Color(0x0A000000),
                            blurRadius: 10,
                            offset: Offset(0, 4),
                          ),
                        ],
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: shellContent,
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}
