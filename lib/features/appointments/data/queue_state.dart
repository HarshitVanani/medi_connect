import 'package:cloud_firestore/cloud_firestore.dart';

/// Result of the wait-time estimate for one token.
class QueueEstimate {
  final int peopleAhead;
  final int minutes;

  const QueueEstimate({required this.peopleAhead, required this.minutes});
}

/// Today's queue for one doctor (collection: queues/{doctorUid_yyyy-MM-dd}).
class QueueState {
  final int lastToken; // highest token handed out today
  final int nowServing; // token currently in the room (0 = nobody)
  final int servedUpTo; // highest token already called in
  final int avgMinutes; // doctor's average consultation length
  final int priorityCount; // urgent cases given priority today (shown to patients)
  final List<int> handledNos; // booking numbers already accepted / declined

  const QueueState({
    required this.lastToken,
    required this.nowServing,
    required this.servedUpTo,
    required this.avgMinutes,
    this.priorityCount = 0,
    this.handledNos = const <int>[],
  });

  static const QueueState empty = QueueState(
    lastToken: 0,
    nowServing: 0,
    servedUpTo: 0,
    avgMinutes: 10,
  );

  factory QueueState.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final Map<String, dynamic> d = doc.data() ?? <String, dynamic>{};
    return QueueState(
      lastToken: (d['lastToken'] as num?)?.toInt() ?? 0,
      nowServing: (d['nowServing'] as num?)?.toInt() ?? 0,
      servedUpTo: (d['servedUpTo'] as num?)?.toInt() ?? 0,
      avgMinutes: (d['avgMinutes'] as num?)?.toInt() ?? 10,
      priorityCount: (d['priorityCount'] as num?)?.toInt() ?? 0,
      handledNos: ((d['handledNos'] as List<dynamic>?) ?? <dynamic>[])
          .whereType<num>()
          .map((num n) => n.toInt())
          .toList(),
    );
  }

  /// People ahead of [token] and an estimated wait in minutes.
  /// Cancelled tokens ahead are still counted until the doctor passes them,
  /// so the estimate gets more accurate as the queue moves.
  QueueEstimate estimateFor(int token) {
    final int gap = token - servedUpTo - 1;
    final int waitingAhead = gap < 0 ? 0 : gap;
    final bool inRoom = nowServing > 0 && nowServing < token;
    final double minutes =
        waitingAhead * avgMinutes + (inRoom ? avgMinutes * 0.5 : 0);
    return QueueEstimate(
      peopleAhead: waitingAhead + (inRoom ? 1 : 0),
      minutes: minutes.ceil(),
    );
  }
}
