import 'dart:math';
import '../models/question.dart';
import 'skill_logic.dart';

/// Trần kỹ năng + chọn câu Luyện tập theo tỷ lệ cấp độ khó
/// (GĐ2 đợt mới, anh chốt 13/12/2026 — SPEC mục 4).
///
/// Mỗi kỹ năng của từng bé có "trần" riêng, ban đầu cấp 3: con chỉ
/// gặp câu cấp ≤ trần của kỹ năng đó. Làm tốt ở cấp trần thì nâng
/// trần lên 4 rồi 5; sai nhiều thì hạ một nấc (không dưới 3).
/// Trong lượt luyện 10 câu, câu cấp trần chiếm 10% với lớp 5 (P,
/// mục tiêu hoàn thành chương trình) và 20% với lớp 3 (Q, hướng
/// thi chất lượng cao).

const int defaultCeiling = 3;
const int minCeiling = 3;
const int maxCeiling = 5;

/// Số câu cấp trần tối thiểu tích lũy mới xét nâng/hạ trần.
const int ceilingEvalMinAnswers = 8;
const double ceilingUpRate = 0.75;
const double ceilingDownRate = 0.40;

/// Kỹ năng chuẩn của câu (tag đầu tiên); câu không tag → null.
String? skillOfQuestion(Question q) =>
    q.tags.isEmpty ? null : skillForTag(q.tags.first);

/// Tỷ lệ % câu theo cấp độ khó trong lượt luyện, theo lớp + trần.
/// Lớp 5 theo cột P, các lớp còn lại (3, 4) theo cột Q.
Map<int, double> quotaPercents({required int grade, required int ceiling}) {
  final c = ceiling.clamp(minCeiling, maxCeiling);
  if (grade >= 5) {
    switch (c) {
      case 3:
        return const {1: 40, 2: 50, 3: 10};
      case 4:
        return const {1: 20, 2: 40, 3: 30, 4: 10};
      default:
        return const {1: 10, 2: 30, 3: 30, 4: 20, 5: 10};
    }
  }
  switch (c) {
    case 3:
      return const {1: 30, 2: 50, 3: 20};
    case 4:
      return const {1: 15, 2: 35, 3: 30, 4: 20};
    default:
      return const {1: 5, 2: 25, 3: 25, 4: 25, 5: 20};
  }
}

/// Số câu từng cấp trong lượt [count] câu: làm tròn phần dư lớn
/// nhất (largest remainder), hòa thì cấp có tỷ lệ % cao hơn được
/// trước, vẫn hòa thì cấp thấp hơn trước. Riêng cấp trần giữ đúng
/// số tròn theo tỷ lệ (lượt 10 câu: P = 1, Q = 2).
Map<int, int> quotaCounts({
  required int grade,
  required int ceiling,
  int count = 10,
}) {
  final c = ceiling.clamp(minCeiling, maxCeiling);
  final percents = quotaPercents(grade: grade, ceiling: c);
  final counts = <int, int>{};
  final remainders = <int, double>{};
  var assigned = 0;
  for (final e in percents.entries) {
    final raw = e.value * count / 100;
    counts[e.key] = raw.floor();
    remainders[e.key] = raw - raw.floor();
    assigned += raw.floor();
  }
  final order = percents.keys.toList()
    ..sort((a, b) {
      final r = remainders[b]!.compareTo(remainders[a]!);
      if (r != 0) return r;
      final p = percents[b]!.compareTo(percents[a]!);
      if (p != 0) return p;
      return a.compareTo(b);
    });
  var i = 0;
  while (assigned < count && order.isNotEmpty) {
    counts[order[i % order.length]] = counts[order[i % order.length]]! + 1;
    assigned++;
    i++;
  }
  // Cấp trần đúng số tròn: lệch thì chuyển 1 câu từ/đến cấp đông
  // nhất còn lại (lượt 10 câu không bao giờ lệch, đây là lưới an
  // toàn cho count khác).
  final ceilingExact = (percents[c]! * count / 100).round();
  while ((counts[c] ?? 0) > ceilingExact) {
    counts[c] = counts[c]! - 1;
    final donor = counts.keys
        .where((k) => k != c)
        .reduce((a, b) => counts[a]! >= counts[b]! ? a : b);
    counts[donor] = counts[donor]! + 1;
  }
  while ((counts[c] ?? 0) < ceilingExact) {
    final donor = counts.keys
        .where((k) => k != c && counts[k]! > 0)
        .reduce((a, b) => counts[a]! >= counts[b]! ? a : b);
    counts[donor] = counts[donor]! - 1;
    counts[c] = (counts[c] ?? 0) + 1;
  }
  counts.removeWhere((_, v) => v <= 0);
  return counts;
}

/// Trạng thái trần của 1 kỹ năng: trần hiện tại + bộ đếm câu cấp
/// trần (đúng/tổng, lần trả lời đầu) tích lũy từ lần đổi trần gần
/// nhất.
class CeilingState {
  const CeilingState({
    this.ceiling = defaultCeiling,
    this.accCorrect = 0,
    this.accTotal = 0,
  });

  final int ceiling;
  final int accCorrect;
  final int accTotal;

  CeilingState copyWith({int? ceiling, int? accCorrect, int? accTotal}) {
    return CeilingState(
      ceiling: ceiling ?? this.ceiling,
      accCorrect: accCorrect ?? this.accCorrect,
      accTotal: accTotal ?? this.accTotal,
    );
  }
}

/// Kết quả xét trần sau một lượt: trạng thái mới + trần có đổi
/// không + lý do (để ghi log ceiling_change).
class CeilingUpdate {
  const CeilingUpdate(this.state, {this.changed = false, this.reason = ''});

  final CeilingState state;
  final bool changed;
  final String reason;
}

/// Cộng kết quả lần đầu của các câu ở cấp trần trong lượt vừa xong
/// vào bộ đếm rồi xét nâng/hạ:
/// - Đủ ≥8 câu và đúng ≥75% → nâng trần 1 nấc (tối đa 5), đếm lại.
/// - Đủ ≥8 câu và đúng ≤40% → hạ trần 1 nấc (tối thiểu 3), đếm lại.
/// - Chưa đủ hoặc ở giữa hai ngưỡng → giữ bộ đếm, tích lũy tiếp.
/// Đã ở trần 5 mà vẫn ≥75% (hoặc trần 3 mà vẫn ≤40%) thì đếm lại
/// từ đầu để bộ đếm không phình vô hạn.
CeilingUpdate applyCeilingResults(
    CeilingState state, List<bool> ceilingResults) {
  if (ceilingResults.isEmpty) return CeilingUpdate(state);
  final correct = state.accCorrect + ceilingResults.where((ok) => ok).length;
  final total = state.accTotal + ceilingResults.length;
  if (total < ceilingEvalMinAnswers) {
    return CeilingUpdate(
        state.copyWith(accCorrect: correct, accTotal: total));
  }
  final rate = correct / total;
  final pct = (rate * 100).round();
  if (rate >= ceilingUpRate) {
    if (state.ceiling >= maxCeiling) {
      return CeilingUpdate(
          state.copyWith(accCorrect: 0, accTotal: 0));
    }
    return CeilingUpdate(
      CeilingState(ceiling: state.ceiling + 1),
      changed: true,
      reason:
          'Đúng $correct/$total câu cấp trần ($pct%) — nâng trần lên ${state.ceiling + 1}',
    );
  }
  if (rate <= ceilingDownRate) {
    if (state.ceiling <= minCeiling) {
      return CeilingUpdate(
          state.copyWith(accCorrect: 0, accTotal: 0));
    }
    return CeilingUpdate(
      CeilingState(ceiling: state.ceiling - 1),
      changed: true,
      reason:
          'Đúng $correct/$total câu cấp trần ($pct%) — hạ trần xuống ${state.ceiling - 1}',
    );
  }
  return CeilingUpdate(state.copyWith(accCorrect: correct, accTotal: total));
}

/// Trần của bài: trần của kỹ năng chiếm đa số trong kho câu của
/// bài (hòa thì lấy trần cao hơn để con được thử thách). Bài không
/// câu nào có tag → trần mặc định 3.
int lessonCeiling(List<Question> pool, Map<String, int> ceilings) {
  final freq = <String, int>{};
  for (final q in pool) {
    final skill = skillOfQuestion(q);
    if (skill != null) freq[skill] = (freq[skill] ?? 0) + 1;
  }
  if (freq.isEmpty) return defaultCeiling;
  var bestSkill = freq.keys.first;
  for (final e in freq.entries) {
    final bestCount = freq[bestSkill]!;
    final eCeiling = ceilings[e.key] ?? defaultCeiling;
    final bestCeiling = ceilings[bestSkill] ?? defaultCeiling;
    if (e.value > bestCount ||
        (e.value == bestCount && eCeiling > bestCeiling)) {
      bestSkill = e.key;
    }
  }
  return (ceilings[bestSkill] ?? defaultCeiling)
      .clamp(minCeiling, maxCeiling);
}

/// Chọn câu cho 1 lượt Luyện tập theo trần kỹ năng + tỷ lệ cấp.
///
/// - Điều kiện vào lượt: cấp câu ≤ trần của kỹ năng của chính câu
///   đó (câu không tag theo trần của bài). Không bao giờ vượt trần.
/// - Số câu từng cấp theo [quotaCounts] với trần của bài.
/// - Trong từng cấp: ưu tiên câu từng sai → chưa làm → còn lại,
///   xáo trộn trong nhóm; câu vừa làm ở lượt gần nhất của bài bị
///   đẩy xuống cuối nhóm ưu tiên của nó (chống thuộc đề) nhưng vẫn
///   được chọn nếu không còn câu khác.
/// - Cấp nào thiếu câu (bài cũ chỉ có cấp 1–3) thì bù từ cấp gần
///   nhất còn câu đủ điều kiện, hòa khoảng cách thì lấy cấp thấp
///   hơn trước. Kho đủ điều kiện ít hơn [count] thì trả ít hơn —
///   thà lượt ngắn còn hơn vượt trần.
List<Question> selectPracticeByCeiling(
  List<Question> pool,
  Set<String> answeredIds,
  Set<String> wrongIds, {
  required int grade,
  required Map<String, int> ceilings,
  int count = 10,
  Set<String> lastRoundIds = const {},
  Random? random,
}) {
  final rng = random ?? Random();
  final ceilOfLesson = lessonCeiling(pool, ceilings);

  int ceilingOf(Question q) {
    final skill = skillOfQuestion(q);
    if (skill == null) return ceilOfLesson;
    return (ceilings[skill] ?? defaultCeiling).clamp(minCeiling, maxCeiling);
  }

  final eligible = pool.where((q) => q.difficulty <= ceilingOf(q)).toList();

  // Thứ hạng ưu tiên: sai (0) < chưa làm (1) < còn lại (2); trong
  // cùng hạng, câu của lượt gần nhất xuống sau.
  int priorityOf(Question q) {
    final base = wrongIds.contains(q.id)
        ? 0
        : !answeredIds.contains(q.id)
            ? 1
            : 2;
    return base * 2 + (lastRoundIds.contains(q.id) ? 1 : 0);
  }

  final byLevel = <int, List<Question>>{};
  for (final q in eligible) {
    byLevel.putIfAbsent(q.difficulty, () => []).add(q);
  }
  for (final list in byLevel.values) {
    list.shuffle(rng);
    // Sắp ổn định theo ưu tiên sau khi xáo: giữ ngẫu nhiên trong
    // cùng hạng ưu tiên.
    final indexed = list.asMap().entries.toList()
      ..sort((a, b) {
        final p = priorityOf(a.value).compareTo(priorityOf(b.value));
        return p != 0 ? p : a.key.compareTo(b.key);
      });
    list
      ..clear()
      ..addAll(indexed.map((e) => e.value));
  }

  final quotas = quotaCounts(grade: grade, ceiling: ceilOfLesson, count: count);
  final picked = <Question>[];
  final pickedIds = <String>{};

  void takeFrom(int level, int n) {
    final list = byLevel[level] ?? const <Question>[];
    for (final q in list) {
      if (n <= 0) break;
      if (pickedIds.contains(q.id)) continue;
      picked.add(q);
      pickedIds.add(q.id);
      n--;
    }
  }

  final levels = quotas.keys.toList()..sort();
  for (final level in levels) {
    takeFrom(level, quotas[level]!);
  }
  // Bù thiếu theo từng cấp: cấp nào thiếu câu thì lấy từ cấp gần
  // nhất còn câu đủ điều kiện (hòa khoảng cách → cấp thấp trước).
  for (final level in levels) {
    var deficit = quotas[level]! -
        picked.where((q) => q.difficulty == level).length;
    if (deficit <= 0) continue;
    final nearLevels = byLevel.keys.where((l) => l != level).toList()
      ..sort((a, b) {
        final da = (a - level).abs();
        final db = (b - level).abs();
        return da != db ? da.compareTo(db) : a.compareTo(b);
      });
    for (final near in nearLevels) {
      if (deficit <= 0) break;
      final before = picked.length;
      takeFrom(near, deficit);
      deficit -= picked.length - before;
    }
  }
  return picked.take(count).toList();
}
