// Test GĐ2 đợt mới: trần kỹ năng + chọn câu Luyện tập theo tỷ lệ
// cấp độ khó (anh chốt 13/12/2026, SPEC mục 4).
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:toan_lop_5/models/question.dart';
import 'package:toan_lop_5/services/ceiling_logic.dart';

Question _q(String id, int difficulty, {String tag = 'ti_so'}) {
  return Question(
    id: id,
    lessonId: 'bai_1',
    type: QuestionType.mcq,
    difficulty: difficulty,
    prompt: 'Câu $id',
    options: const ['1', '2', '3', '4'],
    answerRaw: '1',
    tags: [tag],
  );
}

/// Kho câu đủ mọi cấp: [perLevel] câu mỗi cấp 1–5.
List<Question> _pool(int perLevel, {String tag = 'ti_so'}) => [
      for (var level = 1; level <= 5; level++)
        for (var i = 0; i < perLevel; i++) _q('l${level}_$i', level, tag: tag),
    ];

Map<int, int> _levelCounts(List<Question> qs) {
  final counts = <int, int>{};
  for (final q in qs) {
    counts[q.difficulty] = (counts[q.difficulty] ?? 0) + 1;
  }
  return counts;
}

void main() {
  group('quotaCounts lượt 10 câu', () {
    test('P lớp 5 trần 3: 4/5/1', () {
      expect(quotaCounts(grade: 5, ceiling: 3), {1: 4, 2: 5, 3: 1});
    });
    test('P lớp 5 trần 4: 2/4/3/1', () {
      expect(quotaCounts(grade: 5, ceiling: 4), {1: 2, 2: 4, 3: 3, 4: 1});
    });
    test('P lớp 5 trần 5: 1/3/3/2/1', () {
      expect(
          quotaCounts(grade: 5, ceiling: 5), {1: 1, 2: 3, 3: 3, 4: 2, 5: 1});
    });
    test('Q lớp 3 trần 3: 3/5/2', () {
      expect(quotaCounts(grade: 3, ceiling: 3), {1: 3, 2: 5, 3: 2});
    });
    test('Q lớp 3 trần 4: cấp trần đúng 2, tổng 10', () {
      final counts = quotaCounts(grade: 3, ceiling: 4);
      expect(counts[4], 2);
      expect(counts.values.fold(0, (a, b) => a + b), 10);
      // 15/35/30/20 → phần dư lớn nhất: 1/4/3/2.
      expect(counts, {1: 1, 2: 4, 3: 3, 4: 2});
    });
    test('Q lớp 3 trần 5: cấp trần đúng 2, tổng 10', () {
      final counts = quotaCounts(grade: 3, ceiling: 5);
      expect(counts[5], 2);
      expect(counts.values.fold(0, (a, b) => a + b), 10);
      // 5/25/25/25/20 → 0/3/3/2/2 (cấp 1 chỉ 5% nên 0 câu/lượt).
      expect(counts, {2: 3, 3: 3, 4: 2, 5: 2});
    });
  });

  group('applyCeilingResults nâng/hạ trần', () {
    test('chưa đủ 8 câu cấp trần thì tích lũy tiếp', () {
      final u = applyCeilingResults(
          const CeilingState(), [true, true, true, true, true]);
      expect(u.changed, isFalse);
      expect(u.state.ceiling, 3);
      expect(u.state.accCorrect, 5);
      expect(u.state.accTotal, 5);
    });

    test('đủ 8 câu đúng ≥75% thì nâng trần, đếm lại từ đầu', () {
      final u = applyCeilingResults(
        const CeilingState(accCorrect: 5, accTotal: 6),
        [true, true], // tổng 7/8 = 87,5%
      );
      expect(u.changed, isTrue);
      expect(u.state.ceiling, 4);
      expect(u.state.accTotal, 0);
      expect(u.reason, contains('nâng trần'));
    });

    test('đúng đúng 75% (6/8) vẫn nâng', () {
      final u = applyCeilingResults(const CeilingState(),
          [true, true, true, true, true, true, false, false]);
      expect(u.changed, isTrue);
      expect(u.state.ceiling, 4);
    });

    test('đủ 8 câu đúng ≤40% thì hạ trần nhưng không dưới 3', () {
      final u = applyCeilingResults(
        const CeilingState(ceiling: 4),
        [true, false, false, true, false, false, false, true], // 3/8
      );
      expect(u.changed, isTrue);
      expect(u.state.ceiling, 3);

      final atFloor = applyCeilingResults(const CeilingState(),
          [false, false, false, false, false, false, false, true]);
      expect(atFloor.changed, isFalse);
      expect(atFloor.state.ceiling, 3);
      expect(atFloor.state.accTotal, 0); // đếm lại, không phình bộ đếm
    });

    test('ở giữa hai ngưỡng thì giữ bộ đếm tích lũy', () {
      final u = applyCeilingResults(const CeilingState(ceiling: 4),
          [true, true, true, true, false, false, false, false]); // 4/8=50%
      expect(u.changed, isFalse);
      expect(u.state.ceiling, 4);
      expect(u.state.accCorrect, 4);
      expect(u.state.accTotal, 8);
    });

    test('trần 5 đúng tốt vẫn ở 5, đếm lại', () {
      final u = applyCeilingResults(const CeilingState(ceiling: 5),
          List.filled(8, true));
      expect(u.changed, isFalse);
      expect(u.state.ceiling, 5);
      expect(u.state.accTotal, 0);
    });
  });

  group('selectPracticeByCeiling', () {
    test('không bao giờ vượt trần kỹ năng', () {
      final picked = selectPracticeByCeiling(
        _pool(10),
        {},
        {},
        grade: 5,
        ceilings: const {},
        random: Random(1),
      );
      expect(picked.length, 10);
      expect(picked.every((q) => q.difficulty <= 3), isTrue);
      expect(_levelCounts(picked), {1: 4, 2: 5, 3: 1});
    });

    test('trần 5 lớp 3: đúng tỷ lệ Q, 2 câu cấp 5', () {
      final picked = selectPracticeByCeiling(
        _pool(10),
        {},
        {},
        grade: 3,
        ceilings: const {'ti_so': 5},
        random: Random(2),
      );
      expect(_levelCounts(picked), {2: 3, 3: 3, 4: 2, 5: 2});
    });

    test('bài cũ chỉ có cấp 1–3, trần 5: bù từ cấp gần nhất, đủ 10', () {
      final pool = [
        for (var level = 1; level <= 3; level++)
          for (var i = 0; i < 10; i++) _q('l${level}_$i', level),
      ];
      final picked = selectPracticeByCeiling(
        pool,
        {},
        {},
        grade: 5,
        ceilings: const {'ti_so': 5},
        random: Random(3),
      );
      expect(picked.length, 10);
      expect(picked.every((q) => q.difficulty <= 3), isTrue);
    });

    test('kỹ năng khác trần khác: câu cấp cao của kỹ năng trần thấp bị loại',
        () {
      // Bài chủ yếu kỹ năng ti_so (trần 5), lẫn câu phan_so trần 3.
      final pool = [
        ..._pool(10),
        _q('ps_5', 5, tag: 'phan_so'),
        _q('ps_4', 4, tag: 'phan_so'),
      ];
      final picked = selectPracticeByCeiling(
        pool,
        {},
        {'ps_5', 'ps_4'}, // từng sai → ưu tiên cao nhất nếu đủ điều kiện
        grade: 3,
        ceilings: const {'ti_so': 5, 'phan_so': 3},
        random: Random(4),
      );
      expect(picked.map((q) => q.id), isNot(contains('ps_5')));
      expect(picked.map((q) => q.id), isNot(contains('ps_4')));
    });

    test('ưu tiên câu từng sai rồi chưa làm trong từng cấp', () {
      final pool = _pool(10);
      final picked = selectPracticeByCeiling(
        pool,
        // Đã làm hết trừ l2_0 (chưa làm); l2_1 từng sai.
        {for (final q in pool) if (q.id != 'l2_0') q.id},
        {'l2_1'},
        grade: 5,
        ceilings: const {},
        random: Random(5),
      );
      final level2 = picked.where((q) => q.difficulty == 2).map((q) => q.id);
      expect(level2, containsAll(['l2_0', 'l2_1']));
    });

    test('tránh câu của lượt gần nhất khi còn câu khác', () {
      final pool = _pool(10);
      final picked = selectPracticeByCeiling(
        pool,
        {},
        {},
        grade: 5,
        ceilings: const {},
        lastRoundIds: {'l3_0', 'l3_1', 'l3_2'},
        random: Random(6),
      );
      final level3 = picked.where((q) => q.difficulty == 3).toList();
      expect(level3.length, 1);
      expect({'l3_0', 'l3_1', 'l3_2'}, isNot(contains(level3.first.id)));
    });

    test('kho đủ điều kiện ít hơn 10 thì trả ít hơn, không vượt trần', () {
      final pool = [
        _q('a', 1),
        _q('b', 2),
        _q('c', 5),
        _q('d', 5),
      ];
      final picked = selectPracticeByCeiling(
        pool,
        {},
        {},
        grade: 5,
        ceilings: const {},
        random: Random(7),
      );
      expect(picked.map((q) => q.id).toSet(), {'a', 'b'});
    });
  });

  group('lessonCeiling', () {
    test('trần của kỹ năng chiếm đa số', () {
      final pool = [
        ..._pool(2),
        _q('ps1', 1, tag: 'phan_so'),
      ];
      expect(lessonCeiling(pool, const {'ti_so': 4, 'phan_so': 5}), 4);
    });

    test('không tag nào thì trần mặc định 3', () {
      final q = Question(
        id: 'x',
        lessonId: 'bai_1',
        type: QuestionType.mcq,
        difficulty: 1,
        prompt: 'x',
        options: const ['1', '2', '3', '4'],
        answerRaw: '1',
      );
      expect(lessonCeiling([q], const {}), 3);
      expect(skillOfQuestion(q), isNull);
    });
  });
}
