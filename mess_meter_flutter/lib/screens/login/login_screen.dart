import 'package:flutter/material.dart';
import '../../app/app_controller.dart';
import '../../app/app_theme.dart';
import '../../domain/meal_state.dart';
import '../../widgets/brand_widgets.dart';

/// Flagship editorial sign-in screen with layered emerald hero slab,
/// live sync preview chip, tactile role switcher, and ambient backdrop.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, required this.controller});

  final AppController controller;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  UserRole _selectedRole = UserRole.student;
  final TextEditingController _pinController = TextEditingController();

  @override
  void dispose() {
    _pinController.dispose();
    super.dispose();
  }

  (String, String, String, IconData) _roleProfile(UserRole role) {
    return switch (role) {
      UserRole.student => (
          'Aakshi Gupta',
          '26BCS1042 · Hostel Block B',
          'Opt out or undo meals before cutoff and see exact deterministic food impact.',
          Icons.school_rounded,
        ),
      UserRole.kitchen => (
          'Ramesh Verma',
          'KITCHEN-01 · Central Mess Hall',
          '68pt live prep headcount, Hindi Sunao audio, voice proposals & leftover logs.',
          Icons.soup_kitchen_rounded,
        ),
      UserRole.warden => (
          'Dr. Hritik Nair',
          'WARDEN-B · Hostel Block B',
          'What-if simulator, 15% anomaly safety holds, 7-day trends & policy insights.',
          Icons.insights_rounded,
        ),
    };
  }

  @override
  Widget build(BuildContext context) {
    final (name, meta, summary, icon) = _roleProfile(_selectedRole);
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: <Color>[Color(0xFFEDE7DA), Color(0xFFF6F2E9), Color(0xFFE4EEEA)],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 460),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    const Row(
                      children: <Widget>[
                        MessBrandMark(size: 42),
                        SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                'Mess-Meter',
                                style: TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.5,
                                ),
                              ),
                              Text(
                                'NOVEX · TRACK 1',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 1.0,
                                  color: MessColors.inkMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        DemoBadge(label: 'DEMO DATA'),
                      ],
                    ),
                    const SizedBox(height: 20),
                    // Rich Emerald Hero Slab
                    HeroEmeraldSlab(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.2),
                              ),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                Icon(Icons.bolt_rounded, size: 13, color: MessColors.mintGlow),
                                SizedBox(width: 4),
                                Flexible(
                                  child: Text(
                                    'Deterministic Food-Planning Agent',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: MessColors.inkOnEmerald,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 16),
                          const Text(
                            'Cook for who\nis actually eating.',
                            style: TextStyle(
                              fontSize: 31,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.9,
                              height: 1.1,
                              color: MessColors.inkOnEmerald,
                            ),
                          ),
                          const SizedBox(height: 10),
                          const Text(
                            'Server-verified counts, integer-gram prep sheets, and Hindi voice control — zero guesswork.',
                            style: TextStyle(
                              fontSize: 13.5,
                              color: MessColors.inkOnEmeraldMuted,
                              height: 1.42,
                            ),
                          ),
                          const SizedBox(height: 16),
                          // Live micro-stat strip inside hero
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            children: <Widget>[
                              _heroPill('342 → 341 live sync'),
                              _heroPill('42.4 → 42.3 kg rice'),
                              _heroPill('Hindi Voice Proxy'),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    const Text(
                      'CHOOSE WORKSPACE',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.9,
                        color: MessColors.inkMuted,
                      ),
                    ),
                    const SizedBox(height: 10),
                    RoleSwitcherDock(
                      activeRole: _selectedRole,
                      onSelect: (r) => setState(() => _selectedRole = r),
                    ),
                    const SizedBox(height: 14),
                    // Elevated role preview & PIN card
                    ElevatedMessCard(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          Row(
                            children: <Widget>[
                              Container(
                                width: 48,
                                height: 48,
                                decoration: BoxDecoration(
                                  color: MessColors.emeraldTint,
                                  borderRadius: BorderRadius.circular(15),
                                ),
                                child: Icon(icon, color: MessColors.emerald, size: 24),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    Text(
                                      name,
                                      style: const TextStyle(
                                        fontSize: 16.5,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    Text(
                                      meta,
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: MessColors.inkMuted,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Text(
                            summary,
                            style: const TextStyle(
                              fontSize: 13,
                              color: MessColors.inkMuted,
                              height: 1.4,
                            ),
                          ),
                          const SizedBox(height: 14),
                          TextField(
                            controller: _pinController,
                            keyboardType: TextInputType.number,
                            obscureText: true,
                            decoration: InputDecoration(
                              labelText: 'Demo PIN (optional — default 1234)',
                              prefixIcon: const Icon(Icons.lock_outline_rounded, size: 19),
                              filled: true,
                              fillColor: MessColors.canvas,
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(15),
                                borderSide: const BorderSide(color: MessColors.border),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(15),
                                borderSide: const BorderSide(color: MessColors.border),
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),
                          ElevatedButton.icon(
                            onPressed: widget.controller.isBusy
                                ? null
                                : () => widget.controller.login(
                                      _selectedRole,
                                      pin: _pinController.text.trim(),
                                    ),
                            icon: const Icon(Icons.arrow_forward_rounded),
                            label: Text(
                              widget.controller.isBusy ? 'Entering…' : 'Open Workspace',
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    const Text(
                      'Illustrative prototype figures clearly tagged DEMO DATA. Production auth & pilot data follow later.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 11.5, color: MessColors.inkMuted),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _heroPill(String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: MessColors.inkOnEmerald,
        ),
      ),
    );
  }
}
