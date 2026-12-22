import '../app/app_controller.dart';
import '../domain/meal_state.dart';

/// Automated Demo Director executing the exact 9-step hackathon runbook
/// without manual repair.
class DemoDirectorStep {
  const DemoDirectorStep({
    required this.index,
    required this.title,
    required this.caption,
  });

  final int index;
  final String title;
  final String caption;
}

class DemoDirector {
  DemoDirector(this.controller);

  final AppController controller;

  static const List<DemoDirectorStep> steps = <DemoDirectorStep>[
    DemoDirectorStep(
      index: 1,
      title: 'Reset demo baseline',
      caption: 'Dinner starts at 342 students (Rice 42.4 kg, Dal 18.1 kg, Veg 25.0 kg).',
    ),
    DemoDirectorStep(
      index: 2,
      title: 'Student opts out of dinner',
      caption: 'Count shifts authoritatively 342 → 341; rice recomputes 42.4 → 42.3 kg.',
    ),
    DemoDirectorStep(
      index: 3,
      title: 'Kitchen taps Sunao',
      caption: 'Deterministic Hindi sentence generated for current meal plan.',
    ),
    DemoDirectorStep(
      index: 4,
      title: 'Voice correction: 360 students',
      caption: 'Bol Ke Sudhaaro creates a proposal card without mutating state.',
    ),
    DemoDirectorStep(
      index: 5,
      title: 'Confirm voice proposal',
      caption: 'Plan version increments once and recomputes for 360 students.',
    ),
    DemoDirectorStep(
      index: 6,
      title: 'Trigger 15% anomaly spike',
      caption: 'Safety hold activates; previous prep plan is preserved.',
    ),
    DemoDirectorStep(
      index: 7,
      title: 'Log 5 kg rice leftover',
      caption: 'Deterministic rule recommends 119 g/student for tomorrow.',
    ),
    DemoDirectorStep(
      index: 8,
      title: 'Open Warden summary',
      caption: 'Saved-food explanation, trend chart, and alerts appear clearly.',
    ),
  ];

  Future<void> runStep(int stepIndex) async {
    switch (stepIndex) {
      case 1:
        await controller.resetDemo();
        controller.switchRole(UserRole.student);
      case 2:
        await controller.toggleStudentOptOut();
        controller.switchRole(UserRole.kitchen);
      case 3:
        controller.switchRole(UserRole.kitchen);
        await controller.triggerSunao();
      case 4:
        controller.switchRole(UserRole.kitchen);
        await controller.submitVoiceCorrection('360 students honge');
      case 5:
        await controller.confirmVoiceProposal();
      case 6:
        await controller.triggerAnomalyHold();
      case 7:
        await controller.logLeftover(dish: 'rice', leftoverGrams: 5000);
      case 8:
        controller.switchRole(UserRole.warden);
    }
  }
}
