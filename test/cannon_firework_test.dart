// Hồi quy lỗi pháo hoa Đại bác không hiện trên máy thật (30/11):
// Stack chính của _body dùng fit mặc định (loose) nên co theo con
// không-Positioned lớn nhất — lớp đạn. Đạn bay xong, lớp đạn thành
// SizedBox.shrink → Stack sập chiều rộng về 0, cắt sạch thùng + pháo
// hoa đúng lúc nổ. Test dựng đúng CannonScreen thật, bắn trúng thùng
// đúng và kiểm tra FireworkBurst đang chạy (u trong (0,1)) đồng thời
// Stack chính vẫn đầy chiều rộng màn hình.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:toan_lop_5/game/minigame/cannon_screen.dart';
import 'package:toan_lop_5/game/minigame/mini_widgets.dart';
import 'package:toan_lop_5/models/question.dart';
import 'package:toan_lop_5/providers/app_providers.dart';
import 'package:toan_lop_5/services/database_service.dart';
import 'package:toan_lop_5/services/haptic_service.dart';
import 'package:toan_lop_5/services/quest_service.dart';
import 'package:toan_lop_5/services/sound_service.dart';

class FakeDb implements AppDatabase {
  final List<String> logged = [];

  @override
  dynamic noSuchMethod(Invocation i) {
    switch (i.memberName) {
      case #answeredQuestionIds:
      case #wrongQuestionIds:
        return Future<Set<String>>.value(<String>{});
      case #logAnswer:
        logged.add('${i.positionalArguments[0]}:${i.positionalArguments[1]}');
        return Future<void>.value();
      default:
        return super.noSuchMethod(i);
    }
  }
}

class FakeSound implements SoundService {
  @override
  dynamic noSuchMethod(Invocation i) => Future<void>.value();
}

class FakeQuest extends QuestService {
  FakeQuest(super.db);

  @override
  Future<void> onAnswer({
    required bool ok,
    required int comboAfter,
    required String? skill,
    required String mode,
  }) async {}
}

Question _mcq(String id) => Question(
      id: id,
      lessonId: 'bai1',
      type: QuestionType.mcq,
      difficulty: 1,
      prompt: '2 + 2 = ?',
      options: const ['3', '4', '5', '6'],
      answerRaw: '4',
    );

void main() {
  testWidgets('Đại bác: bắn trúng thì pháo hoa chạy và Stack không sập',
      (tester) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(411, 915);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final fakeDb = FakeDb();
    final island = IslandData(
      islandId: 'dao1',
      title: 'Đảo 1',
      order: 1,
      lessons: const [],
      questions: [_mcq('q1'), _mcq('q2'), _mcq('q3')],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(fakeDb),
          soundServiceProvider.overrideWithValue(FakeSound()),
          hapticServiceProvider.overrideWithValue(HapticService()),
          questServiceProvider.overrideWithValue(FakeQuest(fakeDb)),
          islandsProvider.overrideWith((ref) async => {'dao1': island}),
          islandProgressProvider.overrideWith((ref) async => {
                'dao1': IslandProgress(islandId: 'dao1', unlocked: true),
              }),
          minigameTimerProvider.overrideWith((ref) => false),
        ],
        child: const MaterialApp(home: CannonScreen()),
      ),
    );
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(find.byType(BarrelAnswer), findsNWidgets(4));

    final bodyStack = find
        .descendant(
            of: find.byType(LayoutBuilder), matching: find.byType(Stack))
        .first;
    expect(tester.getSize(bodyStack).width, 411);

    // Bắn thùng đáp án đúng.
    final correctBarrel =
        find.byWidgetPredicate((w) => w is BarrelAnswer && w.label == '4');
    await tester.tap(correctBarrel);

    // Ngắm 250ms + đạn 350ms + ghi log → pháo hoa bắt đầu; tua tiếp
    // ~300ms vào giữa hiệu ứng.
    final burstFinder = find.byType(FireworkBurst);
    var burstRunning = false;
    for (var step = 0; step < 40 && !burstRunning; step++) {
      await tester.pump(const Duration(milliseconds: 50));
      if (burstFinder.evaluate().isNotEmpty &&
          tester.widget<FireworkBurst>(burstFinder).u > 0.05) {
        burstRunning = true;
      }
    }
    expect(burstRunning, isTrue,
        reason: 'pháo hoa phải bắt đầu chạy sau khi bắn trúng');
    await tester.pump(const Duration(milliseconds: 250));

    final burst = tester.widget<FireworkBurst>(burstFinder);
    expect(burst.u, greaterThan(0));
    expect(burst.u, lessThan(1));
    expect(tester.getSize(burstFinder).width, greaterThan(100));
    // Gốc lỗi cũ: Stack chính sập về 0 trong lúc nổ.
    expect(tester.getSize(bodyStack).width, 411);
    expect(fakeDb.logged, isNotEmpty);
    expect(tester.takeException(), isNull);
  });
}
