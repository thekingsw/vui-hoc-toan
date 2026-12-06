// Logic thuần: bấm vào thẻ nhiệm vụ ngày (chưa xong) thì đưa bé
// tới đâu. Không chạm DB/UI — giao diện chỉ việc mở màn hình theo
// kết quả ở đây.

import '../models/question.dart';
import 'skill_logic.dart';

enum QuestTargetKind {
  /// Màn Ôn lại (câu đến hạn).
  review,

  /// Màn Học (thẻ bài) của một bài cụ thể.
  lesson,

  /// Màn Luyện tập của một bài cụ thể.
  practice,
}

class QuestTarget {
  const QuestTarget(this.kind, [this.islandId, this.lessonId]);

  final QuestTargetKind kind;
  final String? islandId;
  final String? lessonId;
}

/// Chọn đích đến cho nhiệm vụ [questId]:
/// - `review_due` → màn Ôn lại.
/// - `new_lesson` → màn Học của bài đầu tiên chưa xem (theo thứ tự
///   đảo đã mở); hết bài chưa xem thì luyện bài gợi ý.
/// - `weak_skill` → Luyện tập bài đầu tiên có câu thuộc kỹ năng
///   [extra]; không tìm thấy thì luyện bài gợi ý.
/// - còn lại (`practice_one`/`combo3`/`answer_any`) → Luyện tập
///   bài gợi ý: bài đầu tiên chưa xong trên đảo hiện tại (xong hết
///   thì bài đầu tiên của đảo hiện tại, đảo hiện tại chưa có dữ
///   liệu thì bài đầu tiên của đảo đã mở đầu tiên).
/// Trả null khi chưa có đảo nào có dữ liệu để đi.
QuestTarget? questTargetFor({
  required String questId,
  required String? extra,
  required List<String> islandOrder,
  required Map<String, IslandData> islands,
  required Set<String> unlockedIds,
  required Map<String, Set<String>> doneByIsland,
  required Map<String, Set<String>> viewedByIsland,
  required String currentIsland,
}) {
  Iterable<IslandData> unlockedIslands() sync* {
    for (final id in islandOrder) {
      if (!unlockedIds.contains(id)) continue;
      final d = islands[id];
      if (d != null) yield d;
    }
  }

  QuestTarget? suggestedPractice() {
    final cur = islands[currentIsland];
    if (cur != null && cur.lessonsOnly.isNotEmpty) {
      final done = doneByIsland[currentIsland] ?? const <String>{};
      for (final l in cur.lessonsOnly) {
        if (!done.contains(l.lessonId)) {
          return QuestTarget(
              QuestTargetKind.practice, cur.islandId, l.lessonId);
        }
      }
      return QuestTarget(QuestTargetKind.practice, cur.islandId,
          cur.lessonsOnly.first.lessonId);
    }
    for (final d in unlockedIslands()) {
      if (d.lessonsOnly.isNotEmpty) {
        return QuestTarget(
            QuestTargetKind.practice, d.islandId, d.lessonsOnly.first.lessonId);
      }
    }
    return null;
  }

  switch (questId) {
    case 'review_due':
      return const QuestTarget(QuestTargetKind.review);
    case 'new_lesson':
      for (final d in unlockedIslands()) {
        final viewed = viewedByIsland[d.islandId] ?? const <String>{};
        for (final l in d.lessonsOnly) {
          if (!viewed.contains(l.lessonId)) {
            return QuestTarget(
                QuestTargetKind.lesson, d.islandId, l.lessonId);
          }
        }
      }
      return suggestedPractice();
    case 'weak_skill':
      if (extra != null && extra.isNotEmpty) {
        final skill = skillForTag(extra);
        for (final d in unlockedIslands()) {
          for (final l in d.lessonsOnly) {
            final hasSkill = d
                .questionsForLesson(l.lessonId)
                .any((q) =>
                    q.tags.isNotEmpty && skillForTag(q.tags.first) == skill);
            if (hasSkill) {
              return QuestTarget(
                  QuestTargetKind.practice, d.islandId, l.lessonId);
            }
          }
        }
      }
      return suggestedPractice();
    default:
      return suggestedPractice();
  }
}
