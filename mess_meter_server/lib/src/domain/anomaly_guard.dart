/// Deterministic anomaly guard protecting kitchen prep from opt-out spikes.
///
/// Rule: If active opt-outs exceed the 7-day average baseline by MORE than 15%,
/// mark `guardStatus = 'review_required'` and hold the previous safe prep plan.
/// Never auto-reduce food based on an anomalous spike.
class AnomalyGuard {
  const AnomalyGuard({this.spikeThresholdPercent = 15});

  final int spikeThresholdPercent;

  static const String statusNormal = 'normal';
  static const String statusReviewRequired = 'review_required';
  static const String safetyHoldMessage =
      'Unusual spike — keeping the previous prep plan until reviewed.';

  AnomalyDecision evaluate({
    required int baselineOptOuts,
    required int observedOptOuts,
  }) {
    if (baselineOptOuts <= 0) {
      return AnomalyDecision(
        guardStatus: statusNormal,
        shouldHoldPreviousPlan: false,
        baselineOptOuts: baselineOptOuts,
        observedOptOuts: observedOptOuts,
        spikePercent: 0,
        message: null,
      );
    }

    // Integer percentage calculation: ((observed - baseline) * 100) ~/ baseline
    final delta = observedOptOuts - baselineOptOuts;
    final isSpike = delta * 100 > baselineOptOuts * spikeThresholdPercent;
    final spikePercent = delta <= 0 ? 0 : (delta * 100) ~/ baselineOptOuts;

    if (isSpike) {
      return AnomalyDecision(
        guardStatus: statusReviewRequired,
        shouldHoldPreviousPlan: true,
        baselineOptOuts: baselineOptOuts,
        observedOptOuts: observedOptOuts,
        spikePercent: spikePercent,
        message: safetyHoldMessage,
      );
    }

    return AnomalyDecision(
      guardStatus: statusNormal,
      shouldHoldPreviousPlan: false,
      baselineOptOuts: baselineOptOuts,
      observedOptOuts: observedOptOuts,
      spikePercent: spikePercent,
      message: null,
    );
  }
}

class AnomalyDecision {
  const AnomalyDecision({
    required this.guardStatus,
    required this.shouldHoldPreviousPlan,
    required this.baselineOptOuts,
    required this.observedOptOuts,
    required this.spikePercent,
    required this.message,
  });

  final String guardStatus;
  final bool shouldHoldPreviousPlan;
  final int baselineOptOuts;
  final int observedOptOuts;
  final int spikePercent;
  final String? message;
}
