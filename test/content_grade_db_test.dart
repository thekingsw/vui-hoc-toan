// Test DB thật (sqflite_common_ffi) cho Đợt 4 bước 2 — lớp của đảo:
// - Migration v17 → v18: cột grade thêm vào content_islands, đảo cũ
//   mặc định lớp 5, không mất nội dung đã tải.
// - replaceIsland lưu đúng lớp (tham số manifest / trường trong file
//   / mặc định 5), loadIsland đọc lại đúng lớp, islandGrades đúng.
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:toan_lop_5/models/question.dart';
import 'package:toan_lop_5/services/content_store.dart';
import 'package:toan_lop_5/services/database_service.dart';
import 'package:toan_lop_5/services/scoring.dart';
import 'package:toan_lop_5/services/variant_generator.dart';

/// Tạo DB v17 tối thiểu: chỉ bảng content_islands theo schema cũ
/// (chưa có cột grade) + 1 đảo đã tải từ trước.
Future<void> _createV17Database(String path) async {
  final db = await openDatabase(path, version: 17,
      onCreate: (db, v) async {
    await db.execute('''
      CREATE TABLE content_islands(
        island_id TEXT PRIMARY KEY, title TEXT NOT NULL,
        ord INTEGER NOT NULL DEFAULT 0, version INTEGER NOT NULL DEFAULT 0)''');
    await db.insert('content_islands', {
      'island_id': 'on_tap_bo_sung',
      'title': 'Ôn tập bổ sung',
      'ord': 1,
      'version': 7,
    });
  });
  await db.close();
}

Map<String, dynamic> _islandJson(String id, {int? grade}) => {
      'island_id': id,
      'title': 'Đảo $id',
      'order': 1,
      if (grade != null) 'grade': grade,
      'lessons': <dynamic>[],
      'questions': <dynamic>[],
    };

Map<String, dynamic> _questionJson(
  String id, {
  String variantMode = 'auto',
  String? reserveOf,
  String? calc,
  int difficulty = 1,
}) =>
    {
      'id': id,
      'lesson_id': 'bai_1',
      'type': 'fill_number',
      'difficulty': difficulty,
      'prompt': 'Một sợi dây dài 4 m, cắt đi 150 cm. Còn lại bao nhiêu cm?',
      'answer': '250',
      'variant_mode': variantMode,
      if (reserveOf != null) 'reserve_of': reserveOf,
      if (calc != null) 'calc': calc,
    };

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late Directory tempDir;
  late AppDatabase appDb;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('content_grade_db_test');
    AppDatabase.testDatabasePath = '${tempDir.path}/test.db';
    appDb = AppDatabase.instance;
  });

  tearDown(() async {
    await appDb.close();
    appDb.activeProfileId = 1;
    AppDatabase.testDatabasePath = null;
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('Lần đầu luôn giữ câu gốc ở cả bốn chế độ', () {
    final reserves = [
      Question.fromJson(_questionJson('dp', reserveOf: 'goc')),
    ];
    for (final mode in ['auto', 'calc', 'reserve', 'fixed']) {
      final q = Question.fromJson(
        _questionJson('goc', variantMode: mode, calc: '4*100-150'),
      );
      expect(
        questionForAttempt(q, repeated: false, reserves: reserves),
        same(q),
        reason: mode,
      );
    }
  });

  test('Lặp lại áp đúng auto, calc, reserve và fixed', () {
    final reserves = [
      Question.fromJson(_questionJson('dp', reserveOf: 'goc')),
    ];
    Question base(String mode, [String? calc]) => Question.fromJson(
          _questionJson('goc', variantMode: mode, calc: calc),
        );
    Question repeat(Question q) => questionForAttempt(
          q,
          repeated: true,
          reserves: reserves,
          random: Random(1),
        );

    for (final mode in ['auto', 'calc']) {
      final q = base(mode, '4*100-150');
      final generated = [
        for (var seed = 1; seed <= 20; seed++)
          questionForAttempt(
            q,
            repeated: true,
            reserves: reserves,
            random: Random(seed),
          ),
      ];
      expect(generated.any((v) => v.prompt != q.prompt), isTrue, reason: mode);
      // calc: không bao giờ lấy dự phòng. auto: sinh biến thể thất bại
      // thì rơi xuống câu dự phòng (reserveId 'dp') — đúng đặc tả.
      expect(
        generated.every((v) =>
            v.id == q.id &&
            (mode == 'calc' ? v.reserveId == null : (v.reserveId == null || v.reserveId == 'dp'))),
        isTrue,
        reason: mode,
      );
    }
    expect(repeat(base('auto')).reserveId, 'dp');
    expect(repeat(base('reserve', '4*100-150')).reserveId, 'dp');
    for (final mode in ['calc', 'fixed']) {
      final q = base(mode);
      expect(repeat(q), same(q));
    }
    final q = base('reserve');
    expect(questionForAttempt(q, repeated: true), same(q));
  });

  test('SQLite: dự phòng chưa gặp trước, sau đó xoay câu gặp lâu nhất', () async {
    final store = ContentStore(appDb);
    await store.replaceIsland({
      ..._islandJson('dao'),
      'lessons': [
        {'lesson_id': 'bai_1', 'kind': 'boss'},
      ],
      'questions': [
        _questionJson('goc', variantMode: 'reserve'),
        {..._questionJson('a', reserveOf: 'goc'), 'answer': '100'},
        _questionJson('b', reserveOf: 'goc'),
      ],
    }, 1, appBuild: 1 << 30);
    final island = (await store.loadIsland('dao'))!;
    final original = island.questions.single;
    expect(island.questionsForLesson('bai_1'), [original]);
    expect(island.bossQuestions, [original]);
    expect(original.variantMode, 'reserve');
    expect(island.reserveQuestions.map((q) => q.reserveOf), ['goc', 'goc']);

    Future<Question> pick() async => questionForAttempt(
          original,
          repeated: true,
          reserves: island.reserveQuestions,
          lastSeen: await appDb.reserveLastSeen(),
        );
    Future<void> show(String id) =>
        appDb.recordQuestionExposure(id, kind: 'reserve');

    // Gặp b trước nên lần chọn tiếp theo phải lấy a.
    await show('b');
    final a = await pick();
    expect(a.reserveId, 'a');
    expect(a.answerText, '100');
    expect(a.id, original.id);
    await show('a');
    await appDb.close();
    expect((await pick()).reserveId, 'b');
    await show('b');
    expect((await pick()).reserveId, 'a');

    await appDb.logAnswer(a.id, false, 'practice', reserveId: a.reserveId);
    final log = (await appDb.answerHistory()).single;
    expect(log['question_id'], original.id);
    expect(log['reserve_id'], 'a');
    expect((await appDb.reviewEntries()).single.questionId, original.id);
    appDb.activeProfileId = 2;
    expect(await appDb.reserveLastSeen(), isEmpty);
  });

  test('Repeated calc keeps intermediate division exact', () {
    final original = Question.fromJson({
      ..._questionJson('goc', variantMode: 'calc', calc: '48/6*6'),
      'prompt': 'There are 48 cakes to share equally among six boxes.',
      'answer': '48',
    });
    var generated = 0;
    for (var seed = 0; seed < 40; seed++) {
      final question = questionForAttempt(
        original,
        repeated: true,
        random: Random(seed),
      );
      if (identical(question, original)) continue;
      generated++;
      final trace = evalCalcTrace(question.calc!)!.$2;
      expect(trace.first.den, BigInt.one);
    }
    expect(generated, greaterThan(0));
  });

  test('Practice exposure persists before an answer is logged', () async {
    await appDb.recordQuestionExposure('goc', kind: 'practice');
    await appDb.close();
    expect(await appDb.answeredQuestionIds(), isEmpty);
    expect(await appDb.shownPracticeQuestionIds(), {'goc'});
    appDb.activeProfileId = 2;
    expect(await appDb.shownPracticeQuestionIds(), isEmpty);
  });

  test('Boss ưu tiên chưa gặp rồi gặp ít nhất trong từng mức', () async {
    final pool = [
      for (final level in [1, 2])
        for (final suffix in ['moi', 'it', 'nhieu'])
          Question.fromJson(_questionJson('${level}_$suffix', difficulty: level)),
    ];
    for (final level in [1, 2]) {
      await appDb.recordQuestionExposure('${level}_it', kind: 'boss');
      for (var j = 0; j < 3; j++) {
        await appDb.recordQuestionExposure('${level}_nhieu', kind: 'boss');
      }
    }
    final counts = await appDb.bossSeenCounts();
    List<String> pick(int perLevel) => selectQuizQuestions(
          pool,
          easyCount: perLevel,
          mediumCount: perLevel,
          seenCounts: counts,
          random: Random(5),
        ).map((q) => q.id).toList();
    expect(pick(1), unorderedEquals(['1_moi', '2_moi']));
    expect(pick(2), unorderedEquals(['1_moi', '1_it', '2_moi', '2_it']));
  });

  test('Migration v30 giữ nhật ký và khởi tạo số lần gặp boss', () async {
    final old = await openDatabase(
      AppDatabase.testDatabasePath!,
      version: 30,
      onCreate: (db, _) => db.execute('''
        CREATE TABLE answer_log(
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          profile_id INTEGER NOT NULL,
          question_id TEXT NOT NULL,
          correct INTEGER NOT NULL,
          answered_at INTEGER NOT NULL,
          mode TEXT NOT NULL
        )
      '''),
    );
    for (final mode in ['quiz', 'quiz', 'practice']) {
      await old.insert('answer_log', {
        'profile_id': 1,
        'question_id': 'goc',
        'correct': 1,
        'answered_at': 123,
        'mode': mode,
      });
    }
    await old.close();

    expect(await appDb.bossSeenCounts(), {'goc': 2});
    expect(await appDb.reserveLastSeen(), isEmpty);
    final history = await appDb.answerHistory();
    expect(history, hasLength(3));
    expect(history.first['reserve_id'], isNull);
    await appDb.recordQuestionExposure('goc', kind: 'boss');
    expect(await appDb.bossSeenCounts(), {'goc': 3});
  });

  test('migration v17 → v18: đảo cũ mặc định lớp 5, giữ nguyên bản ghi',
      () async {
    await _createV17Database(AppDatabase.testDatabasePath!);

    // Mở bằng AppDatabase (version 18) → onUpgrade thêm cột grade.
    final db = await appDb.db;
    final cols = await db.rawQuery('PRAGMA table_info(content_islands)');
    expect(cols.any((c) => c['name'] == 'grade'), isTrue);

    final store = ContentStore(appDb);
    expect(await store.islandGrades(), {'on_tap_bo_sung': 5});
    expect(await store.islandVersions(), {'on_tap_bo_sung': 7});
  });

  test('cài mới v18: replaceIsland lưu đúng lớp theo từng nguồn', () async {
    final store = ContentStore(appDb);

    // Lớp theo tham số (manifest).
    await store.replaceIsland(_islandJson('lop3_a'), 1,
        appBuild: 1 << 30, grade: 3);
    // Lớp theo trường trong file đảo.
    await store.replaceIsland(_islandJson('lop4_a', grade: 4), 1,
        appBuild: 1 << 30);
    // Không có thông tin lớp → mặc định 5.
    await store.replaceIsland(_islandJson('lop5_a'), 1,
        appBuild: 1 << 30);

    expect(await store.islandGrades(),
        {'lop3_a': 3, 'lop4_a': 4, 'lop5_a': 5});

    // loadIsland đọc lại đúng lớp.
    expect((await store.loadIsland('lop3_a'))?.grade, 3);
    expect((await store.loadIsland('lop4_a'))?.grade, 4);
    expect((await store.loadIsland('lop5_a'))?.grade, 5);
  });

  test('cập nhật đảo giữ lớp mới theo manifest', () async {
    final store = ContentStore(appDb);
    await store.replaceIsland(_islandJson('dao_x'), 1,
        appBuild: 1 << 30, grade: 5);
    await store.replaceIsland(_islandJson('dao_x'), 2,
        appBuild: 1 << 30, grade: 3);
    expect(await store.islandGrades(), {'dao_x': 3});
    expect(await store.islandVersions(), {'dao_x': 2});
  });
}
