/// FEATURE-010 — session lifecycle status (observe only).
enum PlaySessionStatus {
  started,
  planning,
  executing,
  merged,
  completed,
  failed,
}

extension PlaySessionStatusLabel on PlaySessionStatus {
  String get labelPt => name.toUpperCase();
}
