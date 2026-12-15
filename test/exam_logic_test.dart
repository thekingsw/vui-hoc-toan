import 'package:flutter_test/flutter_test.dart';
import 'package:toan_lop_5/models/question.dart';
import 'package:toan_lop_5/services/exam_logic.dart';

Question q(String id, String lessonId) => Question(
      id: id,
      lessonId: lessonId,
      type: QuestionType.mcq,
      difficulty: 1,
      prompt: 'Câu $id',
      options: const ['1', '2'],
      answerRaw: '1',
    );

IslandData island(String id, List<Lesson> lessons, List<Question> qs) =>
    IslandData(islandId: id, title: id, order: 0, lessons: lessons, questions: qs);

void main() {
  group('examSetsFromIslands', () {
    test('chỉ lấy bài de_thi_, sắp bộ đề theo id, câu theo thứ tự đề', () {
      final isl = island('on_tap_hk1', [
        Lesson(lessonId: 'on_tap_1', kind: 'lesson', title: 'Ôn tập'),
        Lesson(lessonId: 'de_thi_cuoi_ky_1_b', kind: 'boss', title: 'Đề 2'),
        Lesson(lessonId: 'de_thi_cuoi_ky_1', kind: 'boss', title: 'Đề 1'),
      ], [
        q('de_thi_cuoi_ky_1_b_002', 'de_thi_cuoi_ky_1_b'),
        q('de_thi_cuoi_ky_1_b_001', 'de_thi_cuoi_ky_1_b'),
        q('de_thi_cuoi_ky_1_001', 'de_thi_cuoi_ky_1'),
        q('on_tap_1_001', 'on_tap_1'),
      ]);
      final sets = examSetsFromIslands([isl]);
      expect(sets.map((s) => s.title), ['Đề 1', 'Đề 2']);
      expect(sets[1].questions.map((e) => e.id),
          ['de_thi_cuoi_ky_1_b_001', 'de_thi_cuoi_ky_1_b_002']);
      expect(sets[0].islandId, 'on_tap_hk1');
    });

    test('bộ đề không có câu thì bỏ qua', () {
      final isl = island('x', [
        Lesson(lessonId: 'de_thi_trong', kind: 'boss', title: 'Đề trống'),
      ], []);
      expect(examSetsFromIslands([isl]), isEmpty);
    });

    test('đảo không có đề thi thì không có bộ đề', () {
      final isl = island('dao_1', [
        Lesson(lessonId: 'bai_1', kind: 'lesson', title: 'Bài 1'),
        Lesson(lessonId: 'boss_dao_1', kind: 'boss', title: 'Boss'),
      ], [q('boss_dao_1_001', 'boss_dao_1')]);
      expect(examSetsFromIslands([isl]), isEmpty);
    });
  });
}
