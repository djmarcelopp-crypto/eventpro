/// Who produced a timeline entry (operational memory only).
enum TimelineActor { play, user, system }

extension TimelineActorLabel on TimelineActor {
  String get labelPt => switch (this) {
    TimelineActor.play => 'DJ PRO AI',
    TimelineActor.user => 'USER',
    TimelineActor.system => 'SYSTEM',
  };
}
