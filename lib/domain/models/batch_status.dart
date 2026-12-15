enum BatchStatus {
  pending,
  passed,
  quarantined,
  failed,
  released;

  String get label => switch (this) {
        BatchStatus.pending => 'Pending',
        BatchStatus.passed => 'Passed',
        BatchStatus.quarantined => 'Quarantined',
        BatchStatus.failed => 'Failed',
        BatchStatus.released => 'Released',
      };
}
