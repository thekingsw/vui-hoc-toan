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
/// - `weak_skill` → Luyện tập bài khớp kỹ năng [extra] nhất: ưu tiên
///   bài có nhiều câu mang đúng tag đó nhất (vd "so_sanh_so_thap_phan"
///   thì tới bài So sánh số thập phân, không phải bài Phân số thập
///   phân chỉ vì cùng nhóm "số thập phân"); không có tag khớp thì
///   tới bài có nhiều câu cùng nhóm kỹ năng nhất; không tìm thấy thì
///   luyện bài gợi ý.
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
        // 07/12/2026, vụ P: extra là tag thô ("so_sanh_so_thap_phan")
        // mà chỉ gom theo nhóm rộng ("so_thap_phan") rồi lấy bài ĐẦU
        // TIÊN có câu thuộc nhóm thì mở nhầm bài Phân số thập phân.
        // Chọn bài khớp nhất: nhiều câu đúng tag nhất trước, rồi
        // mới tới nhiều câu cùng nhóm nhất; hòa thì lấy bài trước
        // theo thứ tự đảo.
        final want = normalizeTag(extra);
        final wantSkill = skillForTag(extra);
        QuestTarget? best;
        var bestExact = 0;
        var bestGroup = 0;
        for (final d in unlockedIslands()) {
          for (final l in d.lessonsOnly) {
            var exact = 0;
            var group = 0;
            for (final q in d.questionsForLesson(l.lessonId)) {
              if (q.tags.isEmpty) continue;
              if (normalizeTag(q.tags.first) == want) exact++;
              if (skillForTag(q.tags.first) == wantSkill) group++;
            }
            if (exact > bestExact ||
                (exact == bestExact && group > bestGroup)) {
              bestExact = exact;
              bestGroup = group;
              best = QuestTarget(
                  QuestTargetKind.practice, d.islandId, l.lessonId);
            }
          }
        }
        if (best != null && (bestExact > 0 || bestGroup > 0)) return best;
      }
      return suggestedPractice();
    default:
      return suggestedPractice();
  }
}
