// Test chọn hồ sơ ngay lúc vào app: từ 2 hồ sơ hiện màn
// «Ai đang học nào?» và chỉ chốt nhiệm vụ cho bé được chọn;
// 1 hồ sơ vào thẳng như cũ.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite/sqflite.dart';
import 'package:toan_lop_5/providers/app_providers.dart';
import 'package:toan_lop_5/screens/profile_picker_screen.dart';
import 'package:toan_lop_5/screens/splash_screen.dart';
import 'package:toan_lop_5/services/asset_pack_service.dart';
import 'package:toan_lop_5/services/avatar_logic.dart';
import 'package:toan_lop_5/services/database_service.dart';
import 'package:toan_lop_5/services/profile_logic.dart';
import 'package:toan_lop_5/services/quest_service.dart';
import 'package:toan_lop_5/services/sound_service.dart';

const _q = ChildProfile(
  id: 1,
  name: 'Q',
  grade: 3,
  gender: genderGirl,
  createdAt: 1,
);
const _p = ChildProfile(
  id: 2,
  name: 'P',
  grade: 5,
  gender: genderBoy,
  createdAt: 2,
);

class _FakeSqfliteDb implements Database {
  @override
  dynamic noSuchMethod(Invocation invocation) =>
      Future<List<Map<String, Object?>>>.value(const []);
}

class _FakeDb implements AppDatabase {
  _FakeDb(this._profiles, this.savedId);

  final List<ChildProfile> _profiles;
  int? savedId;

  @override
  int activeProfileId = 1;

  @override
  dynamic noSuchMethod(Invocation invocation) => Future<void>.value();

  @override
  Future<Database> get db async => _FakeSqfliteDb();

  @override
  Future<List<ChildProfile>> profiles() async => _profiles;

  @override
  Future<int?> savedActiveProfileId() async => savedId;

  @override
  Future<void> saveActiveProfileId(int id) async => savedId = id;

  @override
  Future<ChildProfile?> profileById(int id) async {
    for (final profile in _profiles) {
      if (profile.id == id) return profile;
    }
    return null;
  }

  @override
  Future<bool> isSoundOn() async => true;

  @override
  Future<bool> isReduceEffects() async => false;

  @override
  Future<bool> isMusicEnabled() async => true;

  @override
  Future<bool> isHapticsEnabled() async => true;

  @override
  Future<bool> isAllowSkipQuestion() async => false;

  @override
  Future<bool> isMinigameTimer() async => false;

  @override
  Future<int> tipReadSeconds() async => 10;

  final Map<int, String> childPins = {};
  final List<int> resetPinFor = [];

  @override
  Future<bool> verifyChildPin(int profileId, String pin) async =>
      pin == (childPins[profileId] ?? defaultChildPin);

  @override
  Future<void> setChildPin(int profileId, String newPin) async =>
      childPins[profileId] = newPin;

  @override
  Future<void> resetChildPin(int profileId) async {
    resetPinFor.add(profileId);
    childPins.remove(profileId);
  }

  @override
  Future<bool> verifyPin(String pin) async => pin == defaultParentPin;
}

class _FakeQuestService extends QuestService {
  _FakeQuestService(this._fakeDb) : super(_fakeDb);

  final _FakeDb _fakeDb;
  final List<int> ensureTodayFor = [];

  @override
  Future<DayStartInfo> ensureToday() async {
    ensureTodayFor.add(_fakeDb.activeProfileId);
    return const DayStartInfo();
  }
}

class _FakeAssetPackService extends AssetPackService {
  _FakeAssetPackService(super.db);

  @override
  Future<bool> prepareForSplash() async => true;
}

class _FakeSoundService implements SoundService {
  @override
  bool enabled = true;

  @override
  bool musicEnabled = true;

  @override
  Future<void> playTap() async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => Future<void>.value();
}

Future<ProviderContainer> _pumpSplash(
  WidgetTester tester, {
  required _FakeDb fakeDb,
  required _FakeQuestService fakeQuest,
}) async {
  tester.view.devicePixelRatio = 1.0;
  tester.view.physicalSize = const Size(360, 800);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final container = ProviderContainer(
    overrides: [
      databaseProvider.overrideWithValue(fakeDb),
      questServiceProvider.overrideWithValue(fakeQuest),
      assetPackServiceProvider.overrideWithValue(
        _FakeAssetPackService(fakeDb),
      ),
      soundServiceProvider.overrideWithValue(_FakeSoundService()),
      profilesProvider.overrideWith((ref) async => fakeDb._profiles),
      avatarDefsProvider.overrideWith(
        (ref) async => const [
          AvatarDef(id: 'fox_girl', name: 'Cáo bé gái', price: 0),
          AvatarDef(id: 'fox_boy', name: 'Cáo bé trai', price: 0),
        ],
      ),
      profileAvatarIdsProvider.overrideWith((ref) async => const {}),
      islandsProvider.overrideWith((ref) async => const {}),
    ],
  );
  addTearDown(container.dispose);

  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        home: SplashScreen(
          homeBuilder: (_) => const Scaffold(
            body: Center(child: Text('Home giả')),
          ),
        ),
      ),
    ),
  );
  // Màn đầu giữ tối thiểu 3 giây (slogan + thanh loading).
  for (var i = 0; i < 60; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  return container;
}

void main() {
  testWidgets(
      '2 hồ sơ: hiện màn chọn bé, chưa chốt nhiệm vụ; chọn P thì '
      'vào đúng hồ sơ P', (tester) async {
    final fakeDb = _FakeDb(const [_q, _p], 1);
    final fakeQuest = _FakeQuestService(fakeDb);
    final container = await _pumpSplash(
      tester,
      fakeDb: fakeDb,
      fakeQuest: fakeQuest,
    );

    expect(find.byType(ProfilePickerScreen), findsOneWidget);
    // Tiêu đề «Ai đang học nào?» nằm trong ảnh header cắt từ mẫu.
    expect(find.byType(Image), findsWidgets);
    expect(find.text('Q'), findsOneWidget);
    expect(find.text('P'), findsOneWidget);
    expect(find.text('Lần trước'), findsOneWidget);
    // Chưa chọn bé thì chưa chốt chuỗi/nhiệm vụ cho ai.
    expect(fakeQuest.ensureTodayFor, isEmpty);
    expect(container.read(tipReadSecondsProvider), 10);

    await tester.tap(find.byKey(const ValueKey('profile-choice-2')));
    await tester.pumpAndSettle();
    // PIN bé mặc định 1111 mới vào được hồ sơ.
    expect(find.byKey(const ValueKey('pin-input')), findsOneWidget);
    await tester.enterText(
        find.byKey(const ValueKey('pin-input')), '1111');
    await tester.tap(find.byKey(const ValueKey('pin-confirm')));
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }

    expect(find.text('Home giả'), findsOneWidget);
    expect(find.byType(ProfilePickerScreen), findsNothing);
    expect(fakeDb.activeProfileId, 2);
    expect(fakeDb.savedId, 2);
    expect(container.read(activeProfileIdProvider), 2);
    // Nhiệm vụ/chuỗi chốt đúng cho bé vừa chọn (P, lớp 5) — popup
    // Tip ở Home lọc theo hồ sơ này.
    expect(fakeQuest.ensureTodayFor, [2]);
    final active = await container.read(activeProfileProvider.future);
    expect(active?.id, 2);
    expect(active?.grade, 5);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'PIN sai không vào được; phụ huynh đăng nhập vào mọi hồ sơ '
      'và reset PIN bé', (tester) async {
    final fakeDb = _FakeDb(const [_q, _p], 1);
    fakeDb.childPins[2] = '9999';
    final fakeQuest = _FakeQuestService(fakeDb);
    await _pumpSplash(tester, fakeDb: fakeDb, fakeQuest: fakeQuest);

    // PIN mặc định không còn đúng sau khi bé đã đổi.
    await tester.tap(find.byKey(const ValueKey('profile-choice-2')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('pin-input')), '1111');
    await tester.tap(find.byKey(const ValueKey('pin-confirm')));
    await tester.pumpAndSettle();
    expect(find.text('PIN chưa đúng'), findsOneWidget);
    await tester.tap(find.text('Thôi'));
    await tester.pumpAndSettle();
    expect(find.byType(ProfilePickerScreen), findsOneWidget);

    // Phụ huynh đăng nhập PIN mặc định 1234.
    await tester.tap(find.byKey(const ValueKey('parent-login')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('pin-input')), '1234');
    await tester.tap(find.byKey(const ValueKey('pin-confirm')));
    await tester.pumpAndSettle();
    expect(find.text('Đang đăng nhập phụ huynh'), findsOneWidget);

    // Reset PIN của P về 1111.
    await tester.tap(find.byKey(const ValueKey('profile-reset-pin-2')));
    await tester.pumpAndSettle();
    expect(fakeDb.resetPinFor, [2]);
    expect(await fakeDb.verifyChildPin(2, '1111'), isTrue);

    // Phụ huynh vào thẳng hồ sơ P không cần PIN bé.
    await tester.tap(find.byKey(const ValueKey('profile-choice-2')));
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('Home giả'), findsOneWidget);
    expect(fakeDb.activeProfileId, 2);
  });

  testWidgets('1 hồ sơ: vào thẳng, không hiện màn chọn bé', (tester) async {
    final fakeDb = _FakeDb(const [_q], 1);
    final fakeQuest = _FakeQuestService(fakeDb);
    final container = await _pumpSplash(
      tester,
      fakeDb: fakeDb,
      fakeQuest: fakeQuest,
    );

    expect(find.byType(ProfilePickerScreen), findsNothing);
    expect(find.text('Home giả'), findsOneWidget);
    expect(container.read(activeProfileIdProvider), 1);
    expect(fakeQuest.ensureTodayFor, [1]);
    expect(tester.takeException(), isNull);
  });
}
