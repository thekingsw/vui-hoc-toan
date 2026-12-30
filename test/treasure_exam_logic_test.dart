import 'package:flutter_test/flutter_test.dart';
import 'package:toan_lop_5/game/treasure_exam_logic.dart';
import 'package:toan_lop_5/models/question.dart';

Question q(String id,
        {String? reserveOf, int difficulty = 3, String lessonId = 'bai1'}) =>
    Question(
      id: id,
      lessonId: lessonId,
      type: QuestionType.mcq,
      difficulty: difficulty,
      prompt: 'Câu $id',
      options: const ['1', '2'],
      answerRaw: '1',
      reserveOf: reserveOf,
    );

void main() {
  group('phân bổ lũy kế 6-4', () {
    test('tháng 1 toàn câu mới', () {
      expect(treasureCumulativeAllocation(1), [15]);
    });
    test('tháng 2: cũ 6 mới 9', () {
      expect(treasureCumulativeAllocation(2), [6, 9]);
    });
    test('tháng 3: 2/4/9', () {
      expect(treasureCumulativeAllocation(3), [2, 4, 9]);
    });
    test('tháng 4: 1/2/3/9', () {
      expect(treasureCumulativeAllocation(4), [1, 2, 3, 9]);
    });
    test('tháng 5 tổng 15, mới 9, mỗi tháng cũ ít nhất 1', () {
      final a = treasureCumulativeAllocation(5);
      expect(a.fold<int>(0, (x, y) => x + y), 15);
      expect(a.last, 9);
      expect(a.every((n) => n >= 1), isTrue);
    });
    test('tháng 1 gợi ý 3 nền HK1 + 12 mới', () {
      expect(treasureFirstMonthAllocation, [3, 12]);
    });
  });

  group('ma trận Thông tư 27', () {
    test('ánh xạ độ khó sang mức', () {
      expect(treasureMatrixLevel(1), 1);
      expect(treasureMatrixLevel(2), 1);
      expect(treasureMatrixLevel(3), 2);
      expect(treasureMatrixLevel(4), 3);
      expect(treasureMatrixLevel(5), 3);
    });
    test('6/6/3 tổng 15, thi 35 phút', () {
      expect(treasureMatrixCounts.values.fold<int>(0, (a, b) => a + b), 15);
      expect(treasureExamMinutes, 35);
    });
  });

  group('nhặt câu', () {
    test('ưu tiên dự phòng chưa gặp, không trùng gốc', () {
      final pool = [
        q('a'),
        q('a_r1', reserveOf: 'a'),
        q('b'),
        q('c_r1', reserveOf: 'c'),
      ];
      final picked = treasurePickQuestions(
        pool: pool,
        seenIds: {'b'},
        count: 2,
        seed: 7,
      );
      expect(picked.length, 2);
      expect(picked.every((x) => x.reserveOf != null), isTrue);
      final roots = picked.map((x) => x.reserveOf ?? x.id).toSet();
      expect(roots.length, 2);
    });
    test('cùng seed ra cùng đề', () {
      final pool = [for (var i = 0; i < 20; i++) q('q$i')];
      final p1 = treasurePickQuestions(
          pool: pool, seenIds: const {}, count: 5, seed: 42);
      final p2 = treasurePickQuestions(
          pool: pool, seenIds: const {}, count: 5, seed: 42);
      expect(p1.map((x) => x.id), p2.map((x) => x.id));
    });
  });

  group('cảnh báo tuần 3', () {
    test('trước ngày 15 không cảnh báo', () {
      expect(
        treasureReserveAlert(
            today: DateTime(2027, 1, 14), seenReserve: 100, totalReserve: 100),
        TreasureReserveAlert.none,
      );
    });
    test('phủ 80% từ ngày 15 là warn', () {
      expect(
        treasureReserveAlert(
            today: DateTime(2027, 1, 15), seenReserve: 80, totalReserve: 100),
        TreasureReserveAlert.warn,
      );
    });
    test('còn dưới 15 câu chưa gặp là high', () {
      expect(
        treasureReserveAlert(
            today: DateTime(2027, 1, 20), seenReserve: 90, totalReserve: 100),
        TreasureReserveAlert.high,
      );
    });
    test('phủ thấp không cảnh báo', () {
      expect(
        treasureReserveAlert(
            today: DateTime(2027, 1, 20), seenReserve: 10, totalReserve: 100),
        TreasureReserveAlert.none,
      );
    });
  });

  group('dựng đề thật', () {
    IslandData island(String id, int order, String lesson, int n) =>
        IslandData(
          islandId: id,
          title: id,
          order: order,
          grade: 5,
          lessons: [Lesson(lessonId: lesson, kind: 'lesson', title: lesson)],
          questions: [
            for (var d = 1; d <= 5; d++)
              for (var i = 0; i < n; i++)
                q('$lesson-d$d-$i', difficulty: d, lessonId: lesson),
          ],
        );

    test('tháng 1: 15 câu, ma trận 6/6/3, có 3 câu nền đảo đầu', () {
      final exam = buildTreasureExam(
        islands: {
          'a': island('a', 1, 'bai1', 6),
          'b': island('b', 2, 'bai2', 6),
        },
        monthIndex: 1,
        scopeLessonId: 'bai2',
        seenIds: const {},
        seed: 7,
      );
      expect(exam.length, 15);
      final levels = exam.map((e) => treasureMatrixLevel(e.difficulty));
      expect(levels.where((l) => l == 1).length, 6);
      expect(levels.where((l) => l == 2).length, 6);
      expect(levels.where((l) => l == 3).length, 3);
      expect(exam.where((e) => e.lessonId == 'bai1').length, 3);
      // Sắp mức tăng dần: câu vàng 15 là mức 3.
      expect(treasureMatrixLevel(exam.last.difficulty), 3);
    });

    test('mốc phạm vi loại bài sau mốc', () {
      final exam = buildTreasureExam(
        islands: {
          'a': island('a', 1, 'bai1', 8),
          'b': island('b', 2, 'bai2', 8),
        },
        monthIndex: 2,
        scopeLessonId: 'bai1',
        seenIds: const {},
        seed: 3,
      );
      expect(exam.length, 15);
      expect(exam.every((e) => e.lessonId == 'bai1'), isTrue);
    });
  });
}
