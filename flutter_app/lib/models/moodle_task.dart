class MoodleTask {
  final String uid;
  final String title;
  final String course;
  final DateTime deadline;
  bool isDone;

  MoodleTask({
    required this.uid,
    required this.title,
    required this.course,
    required this.deadline,
    this.isDone = false,
  });

  factory MoodleTask.fromMap(String uid, Map<dynamic, dynamic> map) {
    final cleanTitle = (map['title'] ?? '')
        .toString()
        .replaceAll(r'&amp\;', '&')
        .replaceAll('&amp;', '&');
    final int dueEpoch = (map['due_epoch'] is int)
        ? map['due_epoch'] as int
        : int.tryParse(map['due_epoch']?.toString() ?? '0') ?? 0;

    return MoodleTask(
      uid: uid,
      title: cleanTitle,
      course: (map['course'] ?? '').toString(),
      deadline: DateTime.fromMillisecondsSinceEpoch(dueEpoch * 1000),
      isDone: (map['is_done'] ?? false) as bool,
    );
  }
}