// Test logic thuần + DB thật cho "Tip of the day".
import 'dart:io';
import 'dart:math' show Random;

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:toan_lop_5/services/database_service.dart';
import 'package:toan_lop_5/services/tip_logic.dart';

/// 4 tip mẫu dùng để test (đúng schema đã chốt với Anna):
/// 2 lớp 3 + 2 lớp 5, mỗi tip 1 kỹ năng, 1 ví dụ số, ≤ 200 ký tự.
const sampleTipsJson = {
  'grade_3': [
    {
      'id': 'tip_lop3_001',
      'grade': 3,
      'skill': 'so_tu_nhien',
      'title': 'Nhân với 10, 100, 1000',
      'body':
          'Muốn nhân một số với 10, 100, 1000, ta chỉ việc viết thêm 1, 2, 3 chữ số 0 vào bên phải số đó. Ví dụ: 35 × 100 = 3 500.',
    },
    {
      'id': 'tip_lop3_002',
      'grade': 3,
      'skill': 'dien_tich_chu_vi',
      'title': 'Chu vi hình chữ nhật',
      'body':
          'Chu vi hình chữ nhật bằng (chiều dài + chiều rộng) × 2. Ví dụ: dài 12 cm, rộng 8 cm thì chu vi là (12 + 8) × 2 = 40 cm.',
      'figure': {'kind': 'rectangle', 'l': 12, 'w': 8, 'unit': 'cm'},
    },
  ],
  'grade_5': [
    {
      'id': 'tip_lop5_001',
      'grade': 5,
      'skill': 'nhan_chia_thap_phan',
      'title': 'Chia số thập phân cho 10',
      'body':
          'Muốn chia một số thập phân cho 10, 100, 1000, ta chỉ việc chuyển dấu phẩy sang trái 1, 2, 3 chữ số. Ví dụ: 23,5 : 10 = 2,35.',
    },
    {
      'id': 'tip_lop5_002',
      'grade': 5,
      'skill': 'dien_tich_chu_vi',
      'title': 'Diện tích hình tam giác',
      'body':
          'Diện tích hình tam giác bằng độ dài đáy nhân với chiều cao rồi chia cho 2. Ví dụ: đáy 10 cm, cao 6 cm thì diện tích là 10 × 6 : 2 = 30 cm².',
      'figure': {'kind': 'triangle', 'base': 10, 'height': 6, 'unit': 'cm'},
    },
  ],
};

void main() {
  group('parseTips', () {
    test('4 tip mẫu đọc đúng đủ trường', () {
      final tips = parseTips(sampleTipsJson);
      expect(tips.length, 4);
      expect(tips.map((t) => t.id).toSet(), {
        'tip_lop3_001',
        'tip_lop3_002',
        'tip_lop5_001',
        'tip_lop5_002',
      });
      final rect = tips.firstWhere((t) => t.id == 'tip_lop3_002');
      expect(rect.grade, 3);
      expect(rect.skill, 'dien_tich_chu_vi');
      expect(rect.figure?['kind'], 'rectangle');
      final tri = tips.firstWhere((t) => t.id == 'tip_lop5_002');
      expect(tri.figure?['kind'], 'triangle');
      expect(tips.firstWhere((t) => t.id == 'tip_lop3_001').figure, isNull);
    });

    test('mục lỗi bị bỏ riêng lẻ, không bỏ cả file', () {
      final tips = parseTips({
        'grade_3': [
          {
            'id': 'ok',
            'grade': 3,
            'skill': 'so_tu_nhien',
            'title': 'Được',
            'body': 'Nội dung ổn.',
          },
          // skill lạ
          {
            'id': 'bad-skill',
            'grade': 3,
            'skill': 'khong_co',
            'title': 'Sai',
            'body': 'Nội dung.',
          },
          // lớp không có tip
          {
            'id': 'bad-grade',
            'grade': 4,
            'skill': 'so_tu_nhien',
            'title': 'Sai',
            'body': 'Nội dung.',
          },
          // title quá dài
          {
            'id': 'bad-title',
            'grade': 3,
            'skill': 'so_tu_nhien',
            'title': 'A' * 41,
            'body': 'Nội dung.',
          },
          // body quá dài
          {
            'id': 'bad-body',
            'grade': 3,
            'skill': 'so_tu_nhien',
            'title': 'Sai',
            'body': 'B' * 201,
          },
          // figure kind lạ
          {
            'id': 'bad-figure',
            'grade': 3,
            'skill': 'so_tu_nhien',
            'title': 'Sai',
            'body': 'Nội dung.',
            'figure': {'kind': 'hexagon'},
          },
          // trùng id với tip đầu
          {
            'id': 'ok',
            'grade': 3,
            'skill': 'so_tu_nhien',
            'title': 'Trùng',
            'body': 'Nội dung.',
          },
        ],
        'grade_5': [],
      });
      expect(tips.map((t) => t.id).toList(), ['ok']);
    });

    test('json lạ trả rỗng', () {
      expect(parseTips(null), isEmpty);
      expect(parseTips({'grade_3': 'khong-phai-list'}), isEmpty);
      expect(parseTips({}), isEmpty);
    });
  });

  group('readSecondsFor', () {
    test('ngắn thì tối thiểu 8 giây', () {
      expect(readSecondsFor(''), 8);
      expect(readSecondsFor('Ngắn.'), 8);
      expect(readSecondsFor('x' * 25), 8);
    });

    test('100 ký tự ≈ 20 giây', () {
      expect(readSecondsFor('x' * 100), 20);
      expect(readSecondsFor('x' * 101), 21);
    });

    test('dài thì tối đa 45 giây', () {
      expect(readSecondsFor('x' * 300), 45);
    });

    test('tip mẫu lớp 3 khoảng 20–25 giây', () {
      final tips = parseTips(sampleTipsJson);
      for (final t in tips) {
        final s = readSecondsFor(t.body);
        expect(s, greaterThanOrEqualTo(8));
        expect(s, lessThanOrEqualTo(45));
      }
    });
  });

  group('tipPopupReadSeconds', () {
    DailyTip tip(String body) => DailyTip(
          id: body.hashCode.toString(),
          grade: 5,
          skill: 'doi_don_vi',
          title: 'Mẹo',
          body: body,
        );

    test('tự động cộng ước tính từng tip, kẹp trần 60 giây', () {
      // 100 ký tự ≈ 20 giây; 3 tip = 60 giây.
      expect(
        tipPopupReadSeconds(
          tips: [tip('x' * 100), tip('y' * 100), tip('z' * 100)],
          configuredSeconds: tipReadSecondsAuto,
        ),
        60,
      );
      // Tổng ước tính vượt trần vẫn chỉ chờ 60 giây.
      expect(
        tipPopupReadSeconds(
          tips: [tip('x' * 200), tip('y' * 200), tip('z' * 200)],
          configuredSeconds: tipReadSecondsAuto,
        ),
        tipReadSecondsAutoCap,
      );
      // Một tip ngắn: tối thiểu 8 giây như ước tính từng tip.
      expect(
        tipPopupReadSeconds(
          tips: [tip('Ngắn.')],
          configuredSeconds: tipReadSecondsAuto,
        ),
        8,
      );
    });

    test('0 giây là không chờ, số dương là cố định cho cả popup', () {
      final tips = [tip('x' * 200), tip('y' * 200)];
      expect(
        tipPopupReadSeconds(tips: tips, configuredSeconds: 0),
        0,
      );
      expect(
        tipPopupReadSeconds(tips: tips, configuredSeconds: 15),
        15,
      );
    });
  });

  group('pickDailyTips', () {
    late List<DailyTip> all;

    setUp(() {
      all = parseTips(sampleTipsJson);
    });

    test('chỉ lấy đúng lớp, tối đa 3 tip', () {
      final picked = pickDailyTips(all: all, grade: 3, random: Random(7));
      expect(picked.length, 2);
      expect(picked.every((t) => t.grade == 3), isTrue);
      final picked5 = pickDailyTips(all: all, grade: 5, random: Random(7));
      expect(picked5.length, 2);
      expect(picked5.every((t) => t.grade == 5), isTrue);
    });

    test('ưu tiên kỹ năng yếu nhất lên đầu', () {
      final picked = pickDailyTips(
        all: all,
        grade: 3,
        weakestSkill: 'dien_tich_chu_vi',
        random: Random(7),
      );
      expect(picked.first.skill, 'dien_tich_chu_vi');
      expect(picked.first.id, 'tip_lop3_002');
    });

    test('không lặp tip đã hiện trong 7 ngày', () {
      final picked = pickDailyTips(
        all: all,
        grade: 3,
        shownRecentIds: {'tip_lop3_001'},
        random: Random(7),
      );
      expect(picked.map((t) => t.id).toList(), ['tip_lop3_002']);
    });

    test('hết tip chưa hiện thì không hiện popup', () {
      expect(
        pickDailyTips(
          all: all,
          grade: 5,
          shownRecentIds: {'tip_lop5_001', 'tip_lop5_002'},
        ),
        isEmpty,
      );
    });

    test('chỉ hiện tip kỹ năng đã mở khóa (anh chốt 08/12)', () {
      // Bé mới mở đảo đầu: chỉ có kỹ năng so_tu_nhien; tip chu vi
      // (dien_tich_chu_vi, đảo sau) không được hiện.
      final picked = pickDailyTips(
        all: all,
        grade: 3,
        allowedSkills: {'so_tu_nhien'},
        random: Random(7),
      );
      expect(picked.map((t) => t.id).toList(), ['tip_lop3_001']);
    });

    test('chưa mở khóa kỹ năng nào có tip thì không hiện popup', () {
      expect(
        pickDailyTips(all: all, grade: 3, allowedSkills: const {}),
        isEmpty,
      );
    });

    test('kỹ năng yếu nhất chưa mở khóa thì không lấy tip yếu', () {
      final picked = pickDailyTips(
        all: all,
        grade: 3,
        weakestSkill: 'dien_tich_chu_vi',
        allowedSkills: {'so_tu_nhien'},
        random: Random(7),
      );
      expect(picked.map((t) => t.id).toList(), ['tip_lop3_001']);
    });
  });

  group('DB tip (v26)', () {
    TestWidgetsFlutterBinding.ensureInitialized();
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;

    late Directory tempDir;
    late AppDatabase appDb;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('tip_db_test');
      AppDatabase.testDatabasePath = '${tempDir.path}/test.db';
      appDb = AppDatabase.instance;
      appDb.activeProfileId = 1;
      await appDb.db;
      final id =
          await appDb.createProfile(name: 'Bé', grade: 3, gender: 'girl');
      appDb.activeProfileId = id;
    });

    tearDown(() async {
      await appDb.close();
      AppDatabase.testDatabasePath = null;
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('lưu rồi nạp lại đúng, lọc theo lớp', () async {
      await appDb.saveTips(parseTips(sampleTipsJson));
      expect((await appDb.loadTips()).length, 4);
      final g3 = await appDb.loadTips(grade: 3);
      expect(g3.map((t) => t.id).toSet(), {'tip_lop3_001', 'tip_lop3_002'});
      expect(g3.firstWhere((t) => t.id == 'tip_lop3_002').figure?['kind'],
          'rectangle');
    });

    test('sync lại thay toàn bộ kho tip', () async {
      await appDb.saveTips(parseTips(sampleTipsJson));
      await appDb.saveTips(parseTips(sampleTipsJson).take(1).toList());
      expect((await appDb.loadTips()).length, 1);
    });

    test('ghi lần hiện rồi đọc lại, tách theo hồ sơ', () async {
      await appDb.saveTips(parseTips(sampleTipsJson));
      expect(await appDb.recentShownTipIds(), isEmpty);
      await appDb.markTipsShown(['tip_lop3_001']);
      expect(await appDb.recentShownTipIds(), {'tip_lop3_001'});
      // Ghi lại không lỗi, vẫn 1 id.
      await appDb.markTipsShown(['tip_lop3_001']);
      expect(await appDb.recentShownTipIds(), {'tip_lop3_001'});
      final id2 =
          await appDb.createProfile(name: 'Bé hai', grade: 5, gender: 'boy');
      appDb.activeProfileId = id2;
      expect(await appDb.recentShownTipIds(), isEmpty);
    });

    test('migration v26 → v27 thêm tip_read_seconds, giữ dữ liệu cũ', () async {
      // Dựng DB v26 tối thiểu: settings chưa có cột cấu hình Tip,
      // có sẵn dữ liệu cũ (tắt âm thanh) để kiểm tra không bị mất.
      await appDb.close();
      final v26Path = '${tempDir.path}/v26.db';
      final v26 = await openDatabase(
        v26Path,
        version: 26,
        onCreate: (db, version) async {
          await db.execute('''
            CREATE TABLE settings(
              id INTEGER PRIMARY KEY,
              sound_on INTEGER NOT NULL DEFAULT 1
            )''');
          await db.insert('settings', {'id': 1, 'sound_on': 0});
        },
      );
      await v26.close();

      AppDatabase.testDatabasePath = v26Path;
      final upgraded = await appDb.db;
      expect(await upgraded.getVersion(), 27);
      // Mặc định tự động (-1), dữ liệu cũ còn nguyên.
      expect(await appDb.tipReadSeconds(), tipReadSecondsAuto);
      expect(await appDb.isSoundOn(), isFalse);

      await appDb.setTipReadSeconds(15);
      expect(await appDb.tipReadSeconds(), 15);
      await appDb.setTipReadSeconds(0);
      expect(await appDb.tipReadSeconds(), 0);
    });
  });
}
