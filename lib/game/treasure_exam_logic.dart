/// Logic nhặt đề thi tháng lũy kế Đảo Kho Báu (anh chốt
/// 30/12/2026, spec docs/SPEC_dao_kho_bau_thi_thang.md):
/// tháng mới 60%, tháng cũ 40% chia giảm dần; ma trận 3 mức
/// Thông tư 27 tỉ lệ 40/40/20 trên 15 câu = 6/6/3; thi 35 phút;
/// giữa tháng (tuần 3) cảnh báo khi câu dự phòng sắp hết.
/// Logic thuần, có unit test.

import '../models/question.dart';
import 'treasure_logic.dart' show treasureQuestionCount;

/// Thời gian làm bài thi Đảo Kho Báu: 35 phút (anh chốt).
const int treasureExamMinutes = 35;

/// Mức nhận thức theo Thông tư 27 ánh xạ từ độ khó app:
/// cấp 1–2 → M1 nhận biết, cấp 3 → M2 kết nối, cấp 4–5 → M3
/// vận dụng.
int treasureMatrixLevel(int difficulty) {
  if (difficulty <= 2) return 1;
  if (difficulty == 3) return 2;
  return 3;
}

/// Số câu mỗi mức trong đề 15 câu: M1 6, M2 6, M3 3 (40/40/20).
const Map<int, int> treasureMatrixCounts = {1: 6, 2: 6, 3: 3};

/// Phân bổ 15 câu theo các tháng lũy kế, danh sách cũ → mới.
/// Tháng mới nhất 9 câu (60%), 6 câu còn lại chia cho các tháng
/// cũ giảm dần theo tuổi: tháng 3 → [2, 4, 9], tháng 4 →
/// [1, 2, 3, 9], tháng 5 → [1, 1, 2, 2, 9]. Một tháng duy
/// nhất (tháng 1) → [15] toàn câu mới.
List<int> treasureCumulativeAllocation(int monthCount) {
  if (monthCount <= 1) return const [treasureQuestionCount];
  const newest = 9; // 60% của 15
  var rest = treasureQuestionCount - newest; // 6
  final oldCount = monthCount - 1;
  // Trọng số tháng cũ: càng gần tháng mới càng nặng.
  final weights = [for (var i = 1; i <= oldCount; i++) i];
  final weightSum = weights.fold<int>(0, (a, b) => a + b);
  final old = List<int>.filled(oldCount, 0);
  var assigned = 0;
  for (var i = 0; i < oldCount; i++) {
    old[i] = (rest * weights[i] / weightSum).floor();
    assigned += old[i];
  }
  // Phần dư do làm tròn dồn cho tháng cũ gần nhất trước.
  var i = oldCount - 1;
  while (assigned < rest) {
    old[i]++;
    assigned++;
    i = i == 0 ? oldCount - 1 : i - 1;
  }
  // Mỗi tháng cũ ít nhất 1 câu để lũy kế có mặt đủ các tháng,
  // lấy từ tháng cũ nặng nhất nếu có tháng bị 0.
  for (var j = 0; j < oldCount; j++) {
    if (old[j] == 0) {
      var donor = 0;
      for (var k = 1; k < oldCount; k++) {
        if (old[k] > old[donor]) donor = k;
      }
      if (old[donor] > 1) {
        old[donor]--;
        old[j] = 1;
      }
    }
  }
  return [...old, newest];
}

/// Phân bổ tháng 1 theo gợi ý 12 câu mới + 3 câu nền học kỳ 1.
/// Trả [nền HK1, tháng 1].
const List<int> treasureFirstMonthAllocation = [3, 12];

/// Nhặt câu cho một ô (tháng, mức): ưu tiên câu bé chưa gặp,
/// trong đó ưu tiên bản dự phòng trước câu gốc để bé không nhớ
/// đáp án nguyên văn; thiếu câu chưa gặp mới dùng câu đã gặp.
/// [pool] là câu thuộc tháng+mức đó, [seenIds] câu bé đã gặp
/// (gồm cả id gốc và id dự phòng đã hiển thị), [count] số cần.
List<Question> treasurePickQuestions({
  required List<Question> pool,
  required Set<String> seenIds,
  required int count,
  required int seed,
}) {
  if (count <= 0 || pool.isEmpty) return const [];
  final sorted = [...pool]..sort((a, b) {
      int rank(Question q) {
        final seen = seenIds.contains(q.id) ||
            (q.reserveOf != null && seenIds.contains(q.reserveOf));
        if (!seen && q.reserveOf != null) return 0;
        if (!seen) return 1;
        if (q.reserveOf != null) return 2;
        return 3;
      }

      final r = rank(a).compareTo(rank(b));
      if (r != 0) return r;
      // Trộn ổn định theo seed để mỗi đợt một đề khác nhau
      // nhưng cùng seed ra cùng đề (kiểm chứng được).
      return (a.id.hashCode ^ seed).compareTo(b.id.hashCode ^ seed);
    });
  // Không lấy hai câu cùng một gốc trong một đề.
  final picked = <Question>[];
  final usedRoots = <String>{};
  for (final q in sorted) {
    final root = q.reserveOf ?? q.id;
    if (!usedRoots.add(root)) continue;
    picked.add(q);
    if (picked.length >= count) break;
  }
  return picked;
}

/// Cảnh báo giữa tháng: từ tuần 3 (ngày 15 trở đi) nếu độ phủ
/// câu dự phòng trong phạm vi tháng đạt ngưỡng thì báo anh tạo
/// thêm câu. [seenReserve]/[totalReserve] của một hồ sơ.
enum TreasureReserveAlert { none, warn, high }

TreasureReserveAlert treasureReserveAlert({
  required DateTime today,
  required int seenReserve,
  required int totalReserve,
}) {
  if (today.day < 15 || totalReserve <= 0) {
    return TreasureReserveAlert.none;
  }
  final unseen = totalReserve - seenReserve;
  if (unseen < treasureQuestionCount) return TreasureReserveAlert.high;
  if (seenReserve / totalReserve >= 0.8) return TreasureReserveAlert.warn;
  return TreasureReserveAlert.none;
}

/// Dựng đề thi thật 15 câu từ dữ liệu đảo của lớp bé.
///
/// Phạm vi: mọi bài (không boss) từ đảo đầu tới [scopeLessonId]
/// theo thứ tự đảo/bài; không có mốc thì lấy toàn bộ đảo của lớp.
/// Tháng 1: 3 câu nền từ đảo đầu tiên (ôn học kỳ 1) + 12 câu
/// phần còn lại tới mốc. Tháng sau: nhặt lũy kế toàn phạm vi
/// theo ma trận 6/6/3, ưu tiên câu chưa gặp/dự phòng.
/// Đề sắp M1 → M2 → M3 để câu vàng 5/10/15 rơi cuối mỗi mức.
/// Thiếu câu mức nào thì bù từ mức kề để đủ 15 nếu kho đủ.
List<Question> buildTreasureExam({
  required Map<String, IslandData> islands,
  required int monthIndex,
  required String? scopeLessonId,
  required Set<String> seenIds,
  required int seed,
}) {
  final ordered = islands.values.toList()
    ..sort((a, b) => a.order.compareTo(b.order));
  // Thứ tự bài toàn cục + đảo chứa bài.
  final lessonOrder = <String, int>{};
  final lessonIslandOrder = <String, int>{};
  var seq = 0;
  for (final island in ordered) {
    for (final lesson in island.lessons) {
      lessonOrder[lesson.lessonId] = seq++;
      lessonIslandOrder[lesson.lessonId] = island.order;
    }
  }
  final scopeSeq = scopeLessonId == null
      ? null
      : lessonOrder[scopeLessonId];
  final bossLessons = <String>{
    for (final island in ordered)
      for (final lesson in island.lessons)
        if (lesson.isBoss) lesson.lessonId,
  };
  bool inScope(Question q) {
    if (bossLessons.contains(q.lessonId)) return false;
    if (scopeSeq == null) return true;
    final s = lessonOrder[q.lessonId];
    return s != null && s <= scopeSeq;
  }

  final all = <Question>[
    for (final island in ordered) ...[
      ...island.questions.where(inScope),
      ...island.reserveQuestions.where(inScope),
    ],
  ];
  final firstIslandOrder = ordered.isEmpty ? -1 : ordered.first.order;
  final foundation = monthIndex <= 1
      ? all
          .where((q) => lessonIslandOrder[q.lessonId] == firstIslandOrder)
          .toList()
      : const <Question>[];
  final main = monthIndex <= 1
      ? all
          .where((q) => lessonIslandOrder[q.lessonId] != firstIslandOrder)
          .toList()
      : all;

  List<Question> pickByMatrix(
      List<Question> pool, Map<int, int> counts, Set<String> usedRoots) {
    final out = <Question>[];
    for (final level in [1, 2, 3]) {
      final need = counts[level] ?? 0;
      if (need <= 0) continue;
      final picked = treasurePickQuestions(
        pool: pool
            .where((q) =>
                treasureMatrixLevel(q.difficulty) == level &&
                !usedRoots.contains(q.reserveOf ?? q.id))
            .toList(),
        seenIds: seenIds,
        count: need,
        seed: seed + level,
      );
      for (final q in picked) {
        usedRoots.add(q.reserveOf ?? q.id);
      }
      out.addAll(picked);
    }
    return out;
  }

  final usedRoots = <String>{};
  final exam = <Question>[];
  if (monthIndex <= 1 && foundation.isNotEmpty && main.isNotEmpty) {
    // 3 nền HK1 ở mức 1-2 đầu đề + 12 câu tháng 1 đủ ma trận
    // phần còn lại (M1 4, M2 5, M3 3) để tổng vẫn 6/6/3.
    exam.addAll(pickByMatrix(foundation, const {1: 2, 2: 1}, usedRoots));
    exam.addAll(pickByMatrix(main, const {1: 4, 2: 5, 3: 3}, usedRoots));
  } else {
    exam.addAll(pickByMatrix(all, treasureMatrixCounts, usedRoots));
  }
  // Bù thiếu từ toàn kho, vẫn ưu tiên chưa gặp.
  if (exam.length < treasureQuestionCount) {
    final extra = treasurePickQuestions(
      pool: all
          .where((q) => !usedRoots.contains(q.reserveOf ?? q.id))
          .toList(),
      seenIds: seenIds,
      count: treasureQuestionCount - exam.length,
      seed: seed + 99,
    );
    exam.addAll(extra);
  }
  // Sắp theo mức tăng dần, giữ nguyên thứ tự nhặt trong mức.
  final indexed = exam.asMap().entries.toList()
    ..sort((a, b) {
      final l = treasureMatrixLevel(a.value.difficulty)
          .compareTo(treasureMatrixLevel(b.value.difficulty));
      return l != 0 ? l : a.key.compareTo(b.key);
    });
  return indexed.map((e) => e.value).take(treasureQuestionCount).toList();
}
