// Dữ liệu giả cho test widget góc phụ huynh (không dùng DB thật:
// sqflite_ffi chạy trên isolate riêng, future của nó không hoàn tất
// trong vùng fake-async của testWidgets nên test treo).
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:toan_lop_5/providers/app_providers.dart';
import 'package:toan_lop_5/services/badge_service.dart';
import 'package:toan_lop_5/services/database_service.dart';
import 'package:toan_lop_5/services/profile_logic.dart';
import 'package:toan_lop_5/services/quest_logic.dart';
import 'package:toan_lop_5/services/quest_service.dart';

class ParentFakeDb implements AppDatabase {
  @override
  dynamic noSuchMethod(Invocation i) => Future<void>.value();

  @override
  Future<bool> verifyPin(String pin) async => pin == '1234';

  @override
  Future<int> coins({int? profileId}) async => 1234;

  @override
  Future<({int total, int correct})> recentActivity(
          {int days = 7, int? profileId}) async =>
      (total: 42, correct: 32);

  @override
  Future<int> dueReviewCount({int? profileId}) async => 5;

  @override
  Future<Map<String, List<(int, bool)>>> skillWindows({int? profileId}) async {
    // Cửa sổ 20 câu/kỹ năng: yếu nhất là diện tích/chu vi (20%),
    // rồi số thập phân (30%), đổi đơn vị (60%).
    const seed = <String, int>{
      'dien_tich_chu_vi': 4,
      'so_thap_phan': 6,
      'doi_don_vi': 12,
      'hinh_hoc': 18,
      'so_tu_nhien': 10,
    };
    return {
      for (final e in seed.entries)
        e.key: [
          for (var i = 0; i < 20; i++) (i, i < e.value),
        ],
    };
  }

  @override
  Future<Map<String, IslandProgress>> allIslandProgress(
      {int? profileId}) async {
    return {
      'lop3_on_tap_bo_sung': IslandProgress(
          islandId: 'lop3_on_tap_bo_sung', bestStars: 2, unlocked: true),
      'lop3_bang_nhan_chia': IslandProgress(
          islandId: 'lop3_bang_nhan_chia',
          bestStars: 3,
          unlocked: true,
          unlockedByParent: true),
    };
  }

  @override
  Future<List<ChildProfile>> profiles() async => _cannedProfiles;

  int tipReadSecondsValue = -1;

  @override
  Future<int> tipReadSeconds() async => tipReadSecondsValue;

  @override
  Future<void> setTipReadSeconds(int seconds) async {
    tipReadSecondsValue = seconds;
  }
}

const List<ChildProfile> _cannedProfiles = [
  ChildProfile(id: 1, name: 'Q', grade: 3, gender: genderGirl, createdAt: 0),
  ChildProfile(id: 2, name: 'P', grade: 5, gender: genderBoy, createdAt: 0),
];

class ParentFakeQuest extends QuestService {
  ParentFakeQuest(super.db);

  @override
  Future<StreakState> streakStateFor(int? profileId) async =>
      const StreakState(current: 5, best: 7);

  @override
  Future<List<QuestView>> todayQuestsFor(int? profileId) async => const [
        QuestView(
            id: 'practice_one',
            target: 1,
            progress: 1,
            extra: null,
            claimed: false),
        QuestView(
            id: 'review_due',
            target: 3,
            progress: 1,
            extra: null,
            claimed: false),
        QuestView(
            id: 'combo3', target: 3, progress: 0, extra: null, claimed: false),
      ];
}

/// Nạp font thật (Nunito/Baloo2/MaterialIcons) để đo chữ tiếng Việt
/// đúng cỡ khi kiểm tràn. Gọi trong tester.runAsync vì File.readAsBytes
/// là I/O thật, không hoàn tất trong vùng fake-async của testWidgets.
Future<void> loadTestFonts() async {
  for (final e in const [
    ('Nunito', 'assets/fonts/Nunito.ttf'),
    ('Baloo2', 'assets/fonts/Baloo2.ttf'),
  ]) {
    final loader = FontLoader(e.$1);
    loader
        .addFont(File(e.$2).readAsBytes().then((b) => ByteData.view(b.buffer)));
    await loader.load();
  }
  // MaterialIcons nằm trong SDK Flutter đang chạy test — tìm theo đường
  // dẫn của Dart đang chạy, KHÔNG gán cứng đường dẫn máy dev (trên
  // runner CI Flutter nằm chỗ khác, gán cứng làm 6 test góc phụ huynh
  // đỏ PathNotFoundException). Không tìm thấy thì bỏ qua, icon hiện
  // ô vuông nhưng đo tràn chữ vẫn đúng.
  final iconsPath = _materialIconsPath();
  if (iconsPath != null) {
    final icons = FontLoader('MaterialIcons');
    icons.addFont(
        File(iconsPath).readAsBytes().then((b) => ByteData.view(b.buffer)));
    await icons.load();
  }
}

/// Tìm MaterialIcons-Regular.otf trong SDK Flutter đang chạy test,
/// không gán cứng đường dẫn máy: đi lên từ file thực thi đang chạy
/// (dart hoặc flutter_tester, vị trí khác nhau tùy cách chạy) và
/// thử cả FLUTTER_ROOT nếu có.
String? _materialIconsPath() {
  const relative = 'artifacts/material_fonts/MaterialIcons-Regular.otf';
  final candidates = <String>[];
  final flutterRoot = Platform.environment['FLUTTER_ROOT'];
  if (flutterRoot != null && flutterRoot.isNotEmpty) {
    candidates.add('$flutterRoot/bin/cache/$relative');
  }
  var dir = File(Platform.resolvedExecutable).parent;
  for (var i = 0; i < 8; i++) {
    candidates.add('${dir.path}/$relative');
    candidates.add('${dir.path}/bin/cache/$relative');
    final parent = dir.parent;
    if (parent.path == dir.path) break;
    dir = parent;
  }
  for (final candidate in candidates) {
    if (File(candidate).existsSync()) return candidate;
  }
  return null;
}

/// BadgeService giả: skills() thật nạp `assets/config/skills.json` qua
/// rootBundle — trong testWidgets, lời gọi này treo ở test thứ hai trở
/// đi trong cùng tiến trình (mock kênh 'flutter/assets' + Future.wait
/// trong vùng fake-async không hoàn tất), làm bảng kỹ năng không bao
/// giờ hiện và test cuộn tìm không thấy mục tiêu. Giả này trả đúng
/// 13 tên kỹ năng trong skills.json nên giao diện render giống thật.
class FakeBadgeService extends BadgeService {
  FakeBadgeService(super.db);

  static const _names = <String, String>{
    'cong_tru_thap_phan': 'Cộng trừ số thập phân',
    'dien_tich_chu_vi': 'Diện tích và chu vi',
    'doi_don_vi': 'Đổi đơn vị đo',
    'hinh_hoc': 'Hình học',
    'nhan_chia_thap_phan': 'Nhân chia số thập phân',
    'phan_so': 'Phân số',
    'so_thap_phan': 'Số thập phân',
    'so_tu_nhien': 'Số tự nhiên',
    'the_tich': 'Thể tích',
    'thoi_gian_van_toc': 'Thời gian và vận tốc',
    'thong_ke': 'Thống kê',
    'ti_so': 'Tỉ số và phần trăm',
    'toan_loi_van': 'Toán có lời văn',
  };

  @override
  Future<Map<String, SkillInfo>> skills() async => {
        for (final e in _names.entries)
          e.key: SkillInfo(
            id: e.key,
            name: e.value,
            icon: 'star',
            badgeName: e.value,
            desc: '',
          ),
      };
}

/// Override provider cho test góc phụ huynh (dùng chung cho render +
/// layout overflow). FakeDb đủ cho mọi lời gọi khi render 3 tab.
List<Override> parentTestOverrides(AppDatabase fakeDb) => [
      databaseProvider.overrideWithValue(fakeDb),
      badgeServiceProvider.overrideWithValue(FakeBadgeService(fakeDb)),
      questServiceProvider.overrideWithValue(ParentFakeQuest(fakeDb)),
      profilesProvider.overrideWith((ref) async => _cannedProfiles),
      activeProfileIdProvider.overrideWith((ref) => 1),
    ];
