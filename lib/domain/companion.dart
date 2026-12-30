import 'time.dart';

/// Picks what Gale says: the most specific thing that is true now and was not
/// said in the last seven days. [said] maps line ids to when they were said.
String? pickLine({
  required List<({String id, String when})> lines,

  /// The situations that are true, most specific first.
  required List<String> truths,
  required Map<String, int> said,
  required int now,
}) {
  bool fresh(String id) => (said[id] ?? 0) <= now - weekMs;
  for (final when in truths) {
    final open = [
      for (final l in lines)
        if (l.when == when && fresh(l.id)) l.id,
    ];
    if (open.isNotEmpty) return open[(now ~/ hourMs) % open.length];
  }
  return null; // better silent than repeating
}
