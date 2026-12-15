import '../models/question.dart';

/// Một bộ đề thi nguyên vẹn (ngân hàng đề, anh chốt 15/12/2026):
/// bài dạng boss có id bắt đầu bằng `de_thi_`, làm nguyên bộ đúng thứ tự.
class ExamSet {
  ExamSet({
    required this.lessonId,
    required this.title,
    required this.islandId,
    required this.questions,
  });

  final String lessonId;
  final String title;
  final String islandId;

  /// Câu của bộ đề, đã sắp theo thứ tự trong đề (hậu tố số của id).
  final List<Question> questions;
}

bool isExamLessonId(String lessonId) => lessonId.startsWith('de_thi_');

/// Gom các bộ đề từ mọi đảo đã nạp, sắp theo id bài (đề 1, 2, 3...).
/// Bộ đề không có câu nào thì bỏ qua.
List<ExamSet> examSetsFromIslands(Iterable<IslandData> islands) {
  final sets = <ExamSet>[];
  for (final island in islands) {
    for (final lesson in island.lessons) {
      if (!isExamLessonId(lesson.lessonId)) continue;
      final questions = island.questionsForLesson(lesson.lessonId)
        ..sort((a, b) => a.id.compareTo(b.id));
      if (questions.isEmpty) continue;
      sets.add(ExamSet(
        lessonId: lesson.lessonId,
        title: lesson.title,
        islandId: island.islandId,
        questions: questions,
      ));
    }
  }
  sets.sort((a, b) => a.lessonId.compareTo(b.lessonId));
  return sets;
}
