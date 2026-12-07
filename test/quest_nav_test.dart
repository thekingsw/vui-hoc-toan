import 'package:flutter_test/flutter_test.dart';
import 'package:toan_lop_5/models/question.dart';
import 'package:toan_lop_5/services/quest_nav_logic.dart';

Question q(String id, String lessonId, String tag) => Question(
      id: id,
      lessonId: lessonId,
      type: QuestionType.mcq,
      difficulty: 1,
      prompt: 'p',
      answerRaw: '1',
      tags: [tag],
    );

IslandData island(String id, List<String> lessonIds,
        {Map<String, String> tagByLesson = const {}}) =>
    IslandData(
      islandId: id,
      title: id,
      order: 0,
      lessons: [
        for (final lid in lessonIds)
          Lesson(lessonId: lid, kind: 'lesson', title: lid),
      ],
      questions: [
        for (final e in tagByLesson.entries) q('${e.key}_q', e.key, e.value),
      ],
    );

void main() {
  final islands = {
    'i1': island('i1', ['l1', 'l2'],
        tagByLesson: {'l1': 'so_tu_nhien', 'l2': 'cong_so_thap_phan'}),
    'i2': island('i2', ['l3'], tagByLesson: {'l3': 'dien-tich-hinh-tron'}),
    'i3': island('i3', ['l4']),
  };
  const order = ['i1', 'i2', 'i3'];

  QuestTarget? target(
    String questId, {
    String? extra,
    Set<String> unlocked = const {'i1', 'i2'},
    Map<String, Set<String>> done = const {},
    Map<String, Set<String>> viewed = const {},
    String current = 'i1',
  }) =>
      questTargetFor(
        questId: questId,
        extra: extra,
        islandOrder: order,
        islands: islands,
        unlockedIds: unlocked,
        doneByIsland: done,
        viewedByIsland: viewed,
        currentIsland: current,
      );

  group('questTargetFor', () {
    test('review_due tới màn Ôn lại', () {
      expect(target('review_due')!.kind, QuestTargetKind.review);
    });

    test('new_lesson tới bài đầu tiên chưa xem trên đảo đã mở', () {
      final t = target('new_lesson', viewed: {
        'i1': {'l1'},
      });
      expect(t!.kind, QuestTargetKind.lesson);
      expect(t.islandId, 'i1');
      expect(t.lessonId, 'l2');
    });

    test('new_lesson không vào đảo chưa mở', () {
      final t = target('new_lesson', viewed: {
        'i1': {'l1', 'l2'},
        'i2': {'l3'},
      });
      // i3 chưa mở nên không chọn l4; rơi về luyện bài gợi ý.
      expect(t!.kind, QuestTargetKind.practice);
      expect(t.islandId, 'i1');
    });

    test('weak_skill tới bài có câu thuộc kỹ năng yếu', () {
      final t = target('weak_skill', extra: 'dien_tich_chu_vi');
      expect(t!.kind, QuestTargetKind.practice);
      expect(t.islandId, 'i2');
      expect(t.lessonId, 'l3');
    });

    test('weak_skill nhận cả mã tag thô cũ', () {
      final t = target('weak_skill', extra: 'cong_so_thap_phan');
      expect(t!.lessonId, 'l2');
    });

    test('practice_one tới bài đầu tiên chưa xong của đảo hiện tại', () {
      final t = target('practice_one', done: {
        'i1': {'l1'},
      });
      expect(t!.kind, QuestTargetKind.practice);
      expect(t.lessonId, 'l2');
    });

    test('combo3 và answer_any cũng tới bài gợi ý', () {
      expect(target('combo3')!.lessonId, 'l1');
      expect(target('answer_any')!.lessonId, 'l1');
    });

    test('đảo hiện tại xong hết thì luyện lại bài đầu tiên', () {
      final t = target('practice_one', done: {
        'i1': {'l1', 'l2'},
      });
      expect(t!.lessonId, 'l1');
    });

    // Hồi quy vụ P 07/12/2026: nhiệm vụ "So sánh số thập phân" mở
    // nhầm bài Phân số thập phân vì chỉ gom nhóm rộng rồi lấy bài
    // đầu tiên có câu thuộc nhóm.
    test('weak_skill ưu tiên bài có câu đúng tag yếu, không lấy bài đầu tiên cùng nhóm', () {
      final real = {
        'on_tap_bo_sung': island('on_tap_bo_sung', ['phan_so_thap_phan'],
            tagByLesson: {'phan_so_thap_phan': 'doi_phan_so_thap_phan'}),
        'so_thap_phan': island('so_thap_phan', ['so_sanh_so_thap_phan'],
            tagByLesson: {'so_sanh_so_thap_phan': 'so_sanh_so_thap_phan'}),
      };
      const realOrder = ['on_tap_bo_sung', 'so_thap_phan'];
      final t = questTargetFor(
        questId: 'weak_skill',
        extra: 'so_sanh_so_thap_phan',
        islandOrder: realOrder,
        islands: real,
        unlockedIds: const {'on_tap_bo_sung', 'so_thap_phan'},
        doneByIsland: const {},
        viewedByIsland: const {},
        currentIsland: 'on_tap_bo_sung',
      );
      expect(t!.kind, QuestTargetKind.practice);
      expect(t.islandId, 'so_thap_phan');
      expect(t.lessonId, 'so_sanh_so_thap_phan');
    });

    test('weak_skill với mã nhóm thì tới bài có nhiều câu thuộc nhóm nhất', () {
      IslandData multi(String id, String lessonId, String tag, int n) =>
          IslandData(
            islandId: id,
            title: id,
            order: 0,
            lessons: [Lesson(lessonId: lessonId, kind: 'lesson', title: lessonId)],
            questions: [
              for (var i = 0; i < n; i++) q('${lessonId}_q$i', lessonId, tag),
            ],
          );
      final islands2 = {
        'a': multi('a', 'phan_so_thap_phan', 'doi_phan_so_thap_phan', 1),
        'b': multi('b', 'so_sanh_so_thap_phan', 'so_sanh_so_thap_phan', 2),
      };
      final t = questTargetFor(
        questId: 'weak_skill',
        extra: 'so_thap_phan',
        islandOrder: const ['a', 'b'],
        islands: islands2,
        unlockedIds: const {'a', 'b'},
        doneByIsland: const {},
        viewedByIsland: const {},
        currentIsland: 'a',
      );
      expect(t!.lessonId, 'so_sanh_so_thap_phan');
    });

    test('chưa có dữ liệu đảo nào thì null', () {
      final t = questTargetFor(
        questId: 'practice_one',
        extra: null,
        islandOrder: order,
        islands: const {},
        unlockedIds: const {'i1'},
        doneByIsland: const {},
        viewedByIsland: const {},
        currentIsland: 'i1',
      );
      expect(t, isNull);
    });
  });
}
