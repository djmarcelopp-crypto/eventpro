/// INT-032 — operational memory priority.
enum MemoryPriority { low, normal, high, critical }

extension MemoryPriorityLabel on MemoryPriority {
  String get labelPt => switch (this) {
    MemoryPriority.low => 'LOW',
    MemoryPriority.normal => 'NORMAL',
    MemoryPriority.high => 'HIGH',
    MemoryPriority.critical => 'CRITICAL',
  };

  int get rank => switch (this) {
    MemoryPriority.critical => 4,
    MemoryPriority.high => 3,
    MemoryPriority.normal => 2,
    MemoryPriority.low => 1,
  };
}
