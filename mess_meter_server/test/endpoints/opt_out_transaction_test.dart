import 'package:mess_meter_server/src/endpoints/mess_store.dart';
import 'package:test/test.dart';

void main() {
  late AuthoritativeMessStore store;

  setUp(() {
    store = AuthoritativeMessStore.instance;
    store.resetToDemo(DateTime.now());
  });

  test('double tap opt-out does not reduce count twice', () {
    store.toggleOptOut(
      studentId: 1,
      mealId: 104,
      action: 'opt_out',
      idempotencyKey: 'tap-1',
    );
    final second = store.toggleOptOut(
      studentId: 1,
      mealId: 104,
      action: 'opt_out',
      idempotencyKey: 'tap-2',
    );
    expect(second.prepSheet.effectiveExpected, 341);
    expect(second.prepSheet.activeOptOuts, 1);
  });

  test('undo restores count before cutoff and late request is rejected', () {
    store.toggleOptOut(studentId: 1, mealId: 104, action: 'opt_out');
    final undone = store.toggleOptOut(studentId: 1, mealId: 104, action: 'undo');
    expect(undone.prepSheet.effectiveExpected, 342);

    expect(
      () => store.toggleOptOut(
        studentId: 1,
        mealId: 104,
        action: 'opt_out',
        nowOverride: DateTime.now().add(const Duration(days: 2)),
      ),
      throwsStateError,
    );
  });

  test('voice correction proposal applies exactly once on confirmation', () {
    final proposal = store.createVoiceProposal(
      mealId: 104,
      transcript: '360 students honge',
    );
    expect(store.buildSnapshot().prepSheet.effectiveExpected, 342);

    final afterFirstConfirm = store.confirmVoiceProposal(proposal.proposalId);
    final afterSecondConfirm = store.confirmVoiceProposal(proposal.proposalId);
    expect(afterFirstConfirm.prepSheet.effectiveExpected, 360);
    expect(
      afterSecondConfirm.prepSheet.planVersion,
      afterFirstConfirm.prepSheet.planVersion,
    );
  });
}
