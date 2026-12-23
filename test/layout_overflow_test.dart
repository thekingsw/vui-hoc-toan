// test/layout_overflow_test.dart
// Bắt lỗi «RenderFlex overflowed» ở nhiều cỡ màn hình và cỡ chữ.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'test_asset_cache.dart';
import 'package:toan_lop_5/game/boss/boss_arena.dart';
import 'package:toan_lop_5/game/boss/boss_escape_actions.dart';
import 'package:toan_lop_5/game/minigame/mini_widgets.dart';
import 'package:toan_lop_5/game/minigame/noel_screen.dart';
import 'package:toan_lop_5/game/minigame/noel_widgets.dart';
import 'package:toan_lop_5/game/map/boat_scene.dart';
import 'package:toan_lop_5/game/mascot/emote_effects.dart';
import 'package:toan_lop_5/game/mascot/mascot_controller.dart';
import 'package:toan_lop_5/game/mascot/outfit_mascot.dart';
import 'package:toan_lop_5/game/shop/loadout.dart';
import 'package:toan_lop_5/game/shop/shop_screen.dart';
import 'package:toan_lop_5/game/shop/shop_stage.dart';
import 'package:toan_lop_5/game/mascot/outfits.dart';
import 'package:toan_lop_5/game/shop/shop_items.dart';
import 'package:toan_lop_5/providers/app_providers.dart';
import 'package:toan_lop_5/services/badge_service.dart';
import 'package:toan_lop_5/widgets/badge_award_dialog.dart';
import 'package:toan_lop_5/widgets/badge_frame.dart';
import 'package:toan_lop_5/widgets/bottle_widget.dart';
import 'package:toan_lop_5/widgets/grade_waiting_view.dart';
import 'package:toan_lop_5/widgets/home_dock.dart';
import 'package:toan_lop_5/widgets/home_hud.dart';
import 'package:toan_lop_5/game/island/island_build_logic.dart';
import 'package:toan_lop_5/game/island/island_home_view.dart';
import 'package:toan_lop_5/game/map/companion_logic.dart';
import 'package:toan_lop_5/game/map/companion_sprite.dart';
import 'package:toan_lop_5/widgets/map_trial_bar.dart';
import 'package:toan_lop_5/services/profile_logic.dart';
import 'package:toan_lop_5/services/avatar_logic.dart';
import 'package:toan_lop_5/game/shop/avatar_card.dart';
import 'package:toan_lop_5/widgets/profile_avatar.dart';
import 'package:toan_lop_5/widgets/profile_form.dart';
import 'package:toan_lop_5/widgets/profile_switch_sheet.dart';
import 'package:toan_lop_5/game/map/map_theme_logic.dart';
import 'package:toan_lop_5/game/map/map_theme_painter.dart';
import 'package:toan_lop_5/game/shop/market_logic.dart';
import 'package:toan_lop_5/game/shop/shop_7c_widgets.dart';
import 'package:toan_lop_5/game/shop/shop_decor_widgets.dart';
import 'package:toan_lop_5/screens/my_island_screen.dart';
import 'package:toan_lop_5/widgets/letter_dialog.dart';
import 'package:toan_lop_5/game/effects/session_progress.dart';
import 'package:toan_lop_5/services/quest_logic.dart';
import 'package:toan_lop_5/game/game_image.dart';
import 'package:toan_lop_5/services/asset_pack_service.dart';
import 'package:toan_lop_5/widgets/asset_download_view.dart';
import 'package:toan_lop_5/widgets/snowfall.dart';
import 'package:toan_lop_5/widgets/streak_progress_sheet.dart';
import 'package:toan_lop_5/widgets/quest_sheet.dart';
import 'package:toan_lop_5/services/quest_service.dart';
import 'package:toan_lop_5/game/scene/node_done_badge.dart';
import 'package:toan_lop_5/widgets/profile_picker.dart';
import 'package:toan_lop_5/screens/parent_screen.dart';
import 'package:toan_lop_5/screens/profile_picker_screen.dart';
import 'package:toan_lop_5/services/tip_logic.dart';
import 'package:toan_lop_5/widgets/data_update_banner.dart';
import 'package:toan_lop_5/widgets/tip_dialog.dart';
import 'package:toan_lop_5/services/database_service.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'parent_fake_data.dart';
import 'shop_fake_data.dart';

const _sizes = <String, Size>{
  'nhỏ 320x568': Size(320, 568),
  'chuẩn 360x640': Size(360, 640),
  'lớn 411x891': Size(411, 891),
};
const _textScales = <double>[1.0, 1.3];

Future<void> pumpLayout(
  WidgetTester tester,
  Widget child, {
  required Size size,
  required double textScale,
}) async {
  tester.view.devicePixelRatio = 3.0;
  tester.view.physicalSize = size * 3.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    ProviderScope(
      child: MaterialApp(
        builder: (context, c) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(textScale)),
          child: c!,
        ),
        home: Scaffold(
          backgroundColor: const Color(0xFF4FC3F7),
          body: child,
        ),
      ),
    ),
  );
  await tester.pump();
  expect(tester.takeException(), isNull);
}

/// Chạy một widget ở mọi tổ hợp cỡ màn hình × cỡ chữ.
void layoutCases(String name, Widget Function() build) {
  for (final s in _sizes.entries) {
    for (final k in _textScales) {
      testWidgets('$name · ${s.key} · chữ x$k không tràn', (tester) async {
        await pumpLayout(tester, build(), size: s.value, textScale: k);
      });
    }
  }
}

void main() {
  setUpAll(useDiskAssets);
  // HUD với dữ liệu xấu nhất: số rất lớn, chuỗi dài, có chấm đỏ.
  layoutCases(
    'HomeHud',
    () => Align(
      alignment: Alignment.topCenter,
      child: HomeHud(
        stars: 9999,
        coins: 1234567,
        streakDays: 365,
        streakActiveToday: true,
        menuDot: true,
        onMenuTap: () {},
      ),
    ),
  );

  layoutCases(
    'HomeHud (mới bắt đầu)',
    () => Align(
      alignment: Alignment.topCenter,
      child: HomeHud(
        stars: 0,
        coins: 0,
        streakDays: 0,
        streakActiveToday: false,
        menuDot: false,
        onMenuTap: () {},
      ),
    ),
  );

  // Dock đủ 5 ô và có chấm đỏ ở mọi ô.
  layoutCases(
    'HomeDock',
    () => Align(
      alignment: Alignment.bottomCenter,
      child: HomeDock(
        dots: {for (final s in DockSlot.values) s: true},
        onSelect: (_) {},
      ),
    ),
  );

  // Dock 4 ô như đang dùng (chưa có Sân chơi).
  layoutCases(
    'HomeDock 4 ô',
    () => Align(
      alignment: Alignment.bottomCenter,
      child: HomeDock(
        dots: const {DockSlot.quests: true},
        visibleSlots: const [
          DockSlot.map,
          DockSlot.quests,
          DockSlot.shop,
          DockSlot.more,
        ],
        onSelect: (_) {},
      ),
    ),
  );

  // Dock có badge số nhiệm vụ chưa xong + chấm đỏ cùng lúc (badge
  // góc phải, chấm đỏ góc trái) — số 2 chữ số là trường hợp xấu nhất.
  layoutCases(
    'HomeDock badge số',
    () => Align(
      alignment: Alignment.bottomCenter,
      child: HomeDock(
        dots: const {DockSlot.quests: true, DockSlot.more: true},
        badges: const {DockSlot.quests: 12},
        onSelect: (_) {},
      ),
    ),
  );

  // Chai thư (F3) có thư chưa mở.
  layoutCases(
    'BottleWidget',
    () => Align(
      alignment: Alignment.bottomRight,
      child: BottleWidget(hasUnopened: true, onTap: () {}),
    ),
  );

  // Tờ thư (F3) với thư dài nhất 200 ký tự + xu.
  layoutCases(
    'LetterDialog',
    () => LetterDialog(
      text: 'Ba tự hào về con lắm! ' * 9,
      dateLabel: '29/11/2026',
      coins: 50,
      onClose: () {},
    ),
  );

  // Khung huy hiệu (F4) các bậc + chưa đạt + huy hiệu mới (chấm đỏ).
  layoutCases(
    'BadgeFrame',
    () => const Wrap(
      alignment: WrapAlignment.center,
      spacing: 8,
      runSpacing: 8,
      children: [
        BadgeFrame(icon: 'pie_chart', tier: 3, earned: true),
        BadgeFrame(icon: 'calculate', tier: 1, earned: true),
        BadgeFrame(icon: 'star', tier: 0, earned: false),
        BadgeFrame(icon: 'star', tier: 0, earned: true, isNew: true),
      ],
    ),
  );

  // Dialog nhận huy hiệu (F4) tên dài.
  layoutCases(
    'BadgeAwardDialog',
    () => const BadgeAwardDialog(
      award: BadgeAward(
        badgeId: 'skill:phan_so:3',
        title: 'Thợ săn phân số',
        subtitle: 'Bậc Vàng · Phân số',
        icon: 'pie_chart',
        coins: 40,
        tier: 3,
      ),
      onClose: _noop,
    ),
  );
  // Linh vật trang phục (F8) — canvas 1,3× không tràn.
  layoutCases(
    'OutfitMascot',
    () => const Center(
      child: OutfitMascot(mood: MascotMood.happy, size: 140, animate: false),
    ),
  );

  // Cảnh thuyền (F8) ở cỡ sân khấu cửa hàng.
  layoutCases(
    'BoatScene',
    () => const Center(
      child: BoatScene(
        outfit: noneOutfit,
        boat: ShopItem(
          id: 'boat_wood',
          name: 'Thuyền gỗ',
          slot: 'boat',
          price: 0,
          asset: 'assets/images/items/boat_wood.webp',
          anchorX: 0.5,
          anchorY: 0.5,
          anchorScale: 1,
        ),
        size: 220,
        animate: false,
      ),
    ),
  );
  // Sân khấu cửa hàng hợp nhất (F9): đủ trang phục + thuyền + cờ.
  layoutCases(
    'ShopStage',
    () => SizedBox(
      height: 240,
      child: ShopStage(
        preview: const Loadout(
          outfit: noneOutfit,
          boat: ShopItem(
            id: 'boat_gold',
            name: 'Thuyền vàng',
            slot: 'boat',
            price: 300,
            asset: 'assets/images/items/boat_gold.webp',
            anchorX: 0.5,
            anchorY: 0.5,
            anchorScale: 1,
          ),
          flag: ShopItem(
            id: 'flag_special',
            name: 'Cờ đảo đặc biệt',
            slot: 'flag',
            price: 80,
            asset: 'assets/images/items/flag_special.webp',
            anchorX: 0.5,
            anchorY: 0.5,
            anchorScale: 1,
          ),
        ),
        controller: MascotController(),
        defaultBoat: const ShopItem(
          id: 'boat_wood',
          name: 'Thuyền gỗ',
          slot: 'boat',
          price: 0,
          asset: 'assets/images/items/boat_wood.webp',
          anchorX: 0.5,
          anchorY: 0.5,
          anchorScale: 1,
        ),
        animate: false,
      ),
    ),
  );
  // Hiệu ứng hoạt cảnh (F9 mục 3.4) chồng trên linh vật.
  layoutCases(
    'EmoteEffects',
    () => const SizedBox(
      width: 160,
      height: 160,
      child: Stack(
        children: [
          StarRing(u: 0.5, size: 160),
          SparkleStars(u: 0.55, size: 160),
          MusicNotes(t: 0.6, size: 160),
          ThoughtDots(t: 0.6, size: 160),
        ],
      ),
    ),
  );

  // Sân boss thanh máu (F5) — dạng đầy đủ với tên boss dài nhất.
  layoutCases(
    'BossArena',
    () => const Align(
      alignment: Alignment.topCenter,
      child: BossArena(
        hits: 5,
        total: 10,
        bossId: 'crab',
        bossName: 'Bạch Tuộc Tám Chiêu',
        hue: 40,
        combo: 3,
        lastCorrect: true,
        answerSeq: 5,
      ),
    ),
  );

  // Sân boss có hàng rương mốc máu: 7 trúng = 2 rương mở + 1 rương
  // đóng, kèm chữ «Boss nổi giận!» của pha 2.
  layoutCases(
    'BossArena rương mốc máu',
    () => const Align(
      alignment: Alignment.topCenter,
      child: BossArena(
        hits: 7,
        total: 10,
        bossId: 'octopus',
        bossName: 'Bạch Tuộc Tám Chiêu',
        hue: 40,
        combo: 2,
        lastCorrect: true,
        answerSeq: 7,
      ),
    ),
  );

  // Sân boss dạng mini 56 dp khi bàn phím mở (F5).
  layoutCases(
    'BossArena mini',
    () => const Align(
      alignment: Alignment.topCenter,
      child: BossArena(
        hits: 9,
        total: 10,
        bossId: 'ghostship',
        bossName: 'Tàu Ma Cầu Vồng',
        hue: 440,
        mini: true,
      ),
    ),
  );

  // Hai nút khi boss chạy thoát (F5.4): «Làm lại» + «Ôn bài» xếp dọc.
  layoutCases(
    'BossEscapeActions',
    () => const Align(
      alignment: Alignment.topCenter,
      child: Padding(
        padding: EdgeInsets.all(16),
        child: BossEscapeActions(onRetry: _noop, onReview: _noop),
      ),
    ),
  );

  // BossEscapeActions: thấy đủ hai nút và bấm được (F5.4).
  testWidgets('BossEscapeActions hiện hai nút và gọi đúng callback',
      (tester) async {
    var retried = 0;
    var reviewed = 0;
    await pumpLayout(
      tester,
      Align(
        alignment: Alignment.topCenter,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: BossEscapeActions(
            onRetry: () => retried++,
            onReview: () => reviewed++,
          ),
        ),
      ),
      size: const Size(360, 640),
      textScale: 1.0,
    );
    expect(find.text('Làm lại'), findsOneWidget);
    expect(find.text('Ôn bài'), findsOneWidget);
    // Vùng chạm mỗi nút ≥ 56 dp (SPEC nút cho trẻ).
    for (final label in ['Làm lại', 'Ôn bài']) {
      final size = tester.getSize(
        find.ancestor(
          of: find.text(label),
          matching: find.byType(ElevatedButton),
        ),
      );
      expect(size.height, greaterThanOrEqualTo(56), reason: label);
    }
    await tester.tap(find.text('Làm lại'));
    await tester.tap(find.text('Ôn bài'));
    expect(retried, 1);
    expect(reviewed, 1);
  });

  // Nút khóa Tàu ma ở thanh dưới cửa hàng (chữ dài, màn hẹp).
  layoutCases(
    'BossLockButton',
    () => const Align(
      alignment: Alignment.bottomCenter,
      child: Padding(
        padding: EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: SizedBox(
          height: 56,
          width: double.infinity,
          child:
              BossLockButton(text: 'Đánh bại boss Tàu Ma ở đảo 6 để mở khóa!'),
        ),
      ),
    ),
  );

  // F6: thẻ trò trong Sân chơi (chữ dài nhất: mô tả Đại bác).
  layoutCases(
    'MiniGameCard',
    () => const Padding(
      padding: EdgeInsets.all(16),
      child: MiniGameCard(
        title: 'Đại bác',
        subtitle: 'Bắn trúng thùng có đáp án đúng',
        recordText: 'Kỷ lục: 10/10',
        imageAsset: 'assets/images/nodes/node_barrels.webp',
        onPlay: _noop,
      ),
    ),
  );

  // Châu rơi Noel: thẻ trò trong Sân chơi (mô tả dài nhất).
  layoutCases(
    'MiniGameCard Noel',
    () => const Padding(
      padding: EdgeInsets.all(16),
      child: MiniGameCard(
        title: 'Châu rơi Noel',
        subtitle: 'Chạm đúng giỏ quà trước khi châu rơi xuống',
        recordText: 'Kỷ lục: 25 câu đúng',
        imageAsset: 'assets/images/minigame/ornament_red.webp',
        onPlay: _noop,
      ),
    ),
  );

  // Châu rơi Noel: hàng 4 giỏ quà đáp án (số 2 chữ số, có giỏ
  // đang nháy đúng/sai).
  layoutCases(
    'NoelAnswerBasket row',
    () => const Row(
      children: [
        Expanded(child: NoelAnswerBasket(label: '18', onTap: _noop)),
        SizedBox(width: 8),
        Expanded(
            child: NoelAnswerBasket(
                label: '20',
                onTap: _noop,
                state: NoelBasketState.correctFlash)),
        SizedBox(width: 8),
        Expanded(
            child: NoelAnswerBasket(
                label: '9', onTap: _noop, state: NoelBasketState.wrongFlash)),
        SizedBox(width: 8),
        Expanded(child: NoelAnswerBasket(label: '15', onTap: _noop)),
      ],
    ),
  );

  // Châu rơi Noel: quả châu mang phép tính dài nhất.
  layoutCases(
    'NoelOrnament',
    () => const Center(
      child: NoelOrnament(
        label: '18 - 9 = ?',
        assetPath: 'assets/images/minigame/ornament_gold.webp',
      ),
    ),
  );

  // Châu rơi Noel: màn chơi đầy đủ (nền + HUD + vùng rơi + giỏ quà).
  layoutCases(
    'NoelScreen',
    () => const NoelScreen(),
  );

  // F6: hàng thùng đáp án Đại bác (4 thùng ở cỡ hẹp nhất 52 dp như
  // màn 320 dp thật, đáp án dài).
  layoutCases(
    'BarrelAnswer row',
    () => const Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        BarrelAnswer(label: '12 500', size: 52),
        BarrelAnswer(label: '3,405', size: 52, highlightCorrect: true),
        BarrelAnswer(label: 'Hàng nghìn', size: 52),
        BarrelAnswer(label: 'Đúng', size: 52),
      ],
    ),
  );

  // F6: cá mang số Câu cá số — đặt bằng Stack/Positioned như màn thật.
  layoutCases(
    'FishNumber',
    () => const SizedBox(
      height: 220,
      child: Stack(
        children: [
          Positioned(
            left: 10,
            top: 20,
            child: FishNumber(label: '3,405', hueDegrees: 0, size: 110),
          ),
          Positioned(
            right: 10,
            top: 60,
            child: FishNumber(
                label: '12,5', hueDegrees: 120, size: 110, highlight: true),
          ),
          Positioned(
            left: 90,
            top: 130,
            child: FishNumber(
                label: '7', hueDegrees: 240, size: 110, flashWrong: true),
          ),
        ],
      ),
    ),
  );

  // F6: màn kết quả mini game (đủ dải kỷ lục + xu + dòng hết giờ).
  layoutCases(
    'MiniResultView',
    () => MiniResultView(
      correct: 8,
      total: 10,
      praise: 'Khá lắm, con tiến bộ rồi!',
      coinsEarned: 5,
      isNewRecord: true,
      timedOutMessage: 'Hết giờ rồi, con làm được 8 câu!',
      onBack: _noop,
    ),
  );

  // F6: thanh thời gian mini game.
  layoutCases(
    'MiniTimerBar',
    () => const MiniTimerBar(fraction: 0.4),
  );

  // F7 7C.2: viên thuốc Ước mơ (tên món dài + số lớn).
  layoutCases(
    'WishPill',
    () => const Align(
      alignment: Alignment.topCenter,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 20),
        child: WishPill(
          itemName: 'Nhà thám hiểm siêu cấp',
          price: 1234567,
          coins: 999999,
        ),
      ),
    ),
  );

  // F7 7C.2: bảng Ống heo (số lớn, đủ nút, có nút nhận lãi).
  layoutCases(
    'PiggySheet',
    () => PiggySheet(
      balance: 1234567,
      coins: 999999,
      interestDue: true,
      onDeposit: (_) {},
      onWithdraw: (_) {},
      onClaimInterest: _noop,
    ),
  );

  // F7 7C.1: hộp tính tiền Chợ đảo (tên món dài, giá lớn).
  layoutCases(
    'MarketBuyDialog',
    () => const MarketBuyDialog(
      deal: MarketDeal(
        entry: MarketEntry(
            id: 'outfit_explorer', name: 'Nhà thám hiểm', price: 1234567),
        percent: 50,
        salePrice: 617284,
      ),
      onBuyDiscounted: _noop,
      onBuyOriginal: _noop,
    ),
  );

  // F7 7C.3: thanh tiến độ đảo + thẻ công trình (tên dài, giá lớn).
  layoutCases(
    'IslandProgressBar + IslandBuildCard',
    () => const SingleChildScrollView(
      child: Column(
        children: [
          IslandProgressBar(percent: 40),
          IslandBuildCard(
            building: IslandBuilding(
              id: 'dolphin_playground',
              name: 'Sân chơi cá heo',
              desc: 'Nơi cá heo nhảy múa mỗi ngày trên đảo của con.',
              prices: [90, 200, 400],
            ),
            level: 1,
            coins: 999999,
            onUpgrade: _noop,
          ),
        ],
      ),
    ),
  );

  // F7 7C.3: tranh đảo nhà bằng ảnh AI ở khung 250dp như màn thật
  // (đủ 5 công trình: cấp tối đa, đang xây và chưa xây).
  layoutCases(
    'IslandHomeView',
    () => const SizedBox(
      height: 250,
      child: IslandHomeView(levels: {
        'lighthouse': 3,
        'pier': 2,
        'coconut_garden': 1,
        'fish_stall': 3,
        'dolphin_playground': 0,
      }),
    ),
  );

  // F7 7C.4: thẻ chủ đề bản đồ (tên dài, giá lớn, đang dùng/đã có).
  layoutCases(
    'MapThemeCard',
    () => GridView.count(
      crossAxisCount: 3,
      crossAxisSpacing: 10,
      mainAxisSpacing: 10,
      childAspectRatio: 0.80,
      padding: const EdgeInsets.all(12),
      children: const [
        MapThemeCard(
          theme:
              MapTheme(id: 'sunset', name: 'Hoàng hôn', desc: '', price: 150),
          owned: false,
          active: false,
          selected: true,
          coins: 999999,
          onTap: _noop,
          // Chưa sở hữu: có nút «Xem thử» ở góc thẻ.
          onTrialTap: _noop,
        ),
        MapThemeCard(
          theme: MapTheme(id: 'night', name: 'Đêm sao', desc: '', price: 250),
          owned: true,
          active: true,
          selected: false,
          coins: 0,
          onTap: _noop,
        ),
        MapThemeCard(
          theme: MapTheme(id: 'day', name: 'Ban ngày', desc: '', price: 0),
          owned: true,
          active: false,
          selected: false,
          coins: 0,
          onTap: _noop,
        ),
      ],
    ),
  );

  // F7 7C.5: thẻ bạn đồng hành (đủ trạng thái: chưa có, đang cấp,
  // cấp tối đa, đang đi theo).
  layoutCases(
    'CompanionCard',
    () => GridView.count(
      crossAxisCount: 3,
      crossAxisSpacing: 10,
      mainAxisSpacing: 10,
      childAspectRatio: 0.80,
      padding: const EdgeInsets.all(12),
      children: const [
        CompanionCard(
          companion: Companion(
              id: 'dolphin',
              name: 'Cá heo',
              desc: '',
              kind: CompanionKind.swim,
              prices: [90, 200, 400]),
          level: 0,
          active: false,
          selected: true,
          coins: 999999,
          onTap: _noop,
          // Chưa có bạn: có nút «Xem thử» ở góc thẻ.
          onTrialTap: _noop,
        ),
        CompanionCard(
          companion: Companion(
              id: 'turtle',
              name: 'Rùa biển',
              desc: '',
              kind: CompanionKind.swim,
              prices: [90, 200, 400]),
          level: 2,
          active: true,
          selected: false,
          coins: 0,
          onTap: _noop,
        ),
        CompanionCard(
          companion: Companion(
              id: 'seagull',
              name: 'Hải âu',
              desc: '',
              kind: CompanionKind.fly,
              prices: [90, 200, 400]),
          level: 3,
          active: false,
          selected: false,
          coins: 0,
          onTap: _noop,
        ),
      ],
    ),
  );

  // Event Noel: huy hiệu nổi trên sân khấu (có ngày kết thúc +
  // chưa rõ ngày), thẻ chủ đề Đêm Noel + thẻ tuần lộc có nhãn
  // «Noel» góc trái (kèm nút «Xem thử» góc phải) — không tràn ở
  // màn hẹp/chữ to.
  layoutCases(
    'NoelEventBadge có ngày',
    () => Align(
      alignment: Alignment.topLeft,
      child: NoelEventBadge(endDate: '2026-12-26', onTap: _noop),
    ),
  );
  layoutCases(
    'NoelEventBadge chưa rõ ngày',
    () => const Align(
      alignment: Alignment.topLeft,
      child: NoelEventBadge(endDate: '', onTap: _noop),
    ),
  );
  layoutCases(
    'MapThemeCard Đêm Noel',
    () => GridView.count(
      crossAxisCount: 3,
      crossAxisSpacing: 10,
      mainAxisSpacing: 10,
      childAspectRatio: 0.80,
      padding: const EdgeInsets.all(12),
      children: const [
        MapThemeCard(
          theme: MapTheme(
              id: 'noel_night',
              name: 'Đêm Noel',
              desc: '',
              price: 250,
              event: 'noel'),
          owned: false,
          active: false,
          selected: true,
          coins: 999999,
          onTap: _noop,
          onTrialTap: _noop,
          isEvent: true,
        ),
        MapThemeCard(
          theme: MapTheme(
              id: 'noel_night',
              name: 'Đêm Noel',
              desc: '',
              price: 250,
              event: 'noel'),
          owned: true,
          active: true,
          selected: false,
          coins: 0,
          onTap: _noop,
          isEvent: true,
        ),
      ],
    ),
  );
  layoutCases(
    'CompanionCard Tuần lộc',
    () => GridView.count(
      crossAxisCount: 3,
      crossAxisSpacing: 10,
      mainAxisSpacing: 10,
      childAspectRatio: 0.80,
      padding: const EdgeInsets.all(12),
      children: const [
        CompanionCard(
          companion: Companion(
              id: 'reindeer',
              name: 'Tuần lộc',
              desc: '',
              kind: CompanionKind.fly,
              prices: [90, 200, 400],
              images: [
                'companion_reindeer.webp',
                'reindeer_bell.webp',
                'reindeer_wreath.webp',
              ],
              event: 'noel'),
          level: 0,
          active: false,
          selected: true,
          coins: 999999,
          onTap: _noop,
          onTrialTap: _noop,
          isEvent: true,
        ),
        CompanionCard(
          companion: Companion(
              id: 'reindeer',
              name: 'Tuần lộc',
              desc: '',
              kind: CompanionKind.fly,
              prices: [90, 200, 400],
              images: [
                'companion_reindeer.webp',
                'reindeer_bell.webp',
                'reindeer_wreath.webp',
              ],
              event: 'noel'),
          level: 2,
          active: true,
          selected: false,
          coins: 0,
          onTap: _noop,
          isEvent: true,
        ),
      ],
    ),
  );

  // F7 7C.4: lớp phủ chủ đề tràn khung bản đồ (mặt trời/trăng/sao).
  layoutCases(
    'MapThemeOverlay hoàng hôn',
    () => const SizedBox(
      height: 400,
      child: Stack(
        fit: StackFit.expand,
        children: [MapThemeOverlay(themeId: 'sunset', t: 0.7)],
      ),
    ),
  );
  layoutCases(
    'MapThemeOverlay đêm sao',
    () => const SizedBox(
      height: 400,
      child: Stack(
        fit: StackFit.expand,
        children: [MapThemeOverlay(themeId: 'night', t: 1.3)],
      ),
    ),
  );
  layoutCases(
    'MapThemeOverlay đêm Noel',
    () => const SizedBox(
      height: 400,
      child: Stack(
        fit: StackFit.expand,
        children: [MapThemeOverlay(themeId: 'noel_night', t: 1.3)],
      ),
    ),
  );

  // F7 7C.5: bạn đồng hành cạnh thuyền (cấp 3 có nốt nhạc).
  layoutCases(
    'CompanionSprite',
    () => const Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned(
          left: 40,
          top: 60,
          child: CompanionSprite(
            companion: Companion(
                id: 'dolphin',
                name: 'Cá heo',
                desc: '',
                kind: CompanionKind.swim,
                prices: [90, 200, 400]),
            level: 3,
            width: 44,
            faceRight: true,
          ),
        ),
        Positioned(
          left: 120,
          top: 20,
          child: CompanionSprite(
            companion: Companion(
                id: 'seagull',
                name: 'Hải âu',
                desc: '',
                kind: CompanionKind.fly,
                prices: [90, 200, 400]),
            level: 2,
            width: 40,
          ),
        ),
      ],
    ),
  );

  // Xem thử tạm: thanh «Đang xem thử» (nhãn dài, chữ lớn).
  layoutCases(
    'MapTrialBar',
    () => const Padding(
      padding: EdgeInsets.all(16),
      child: Center(
        child: MapTrialBar(
          label: 'Hoàng hôn + Cá heo',
          onExit: _noop,
        ),
      ),
    ),
  );

  // Đợt 4 bước 2: màn chờ tải nội dung theo lớp (thẻ + nút tải lại).
  layoutCases(
    'GradeWaitingView',
    () => GradeWaitingView(grade: 3, onRetry: _noop),
  );

  layoutCases(
    'GradeWaitingView (đang kiểm tra)',
    () => GradeWaitingView(grade: 4, checking: true, onRetry: _noop),
  );

  // Đợt 4: form hồ sơ (tên dài, chip lớp/giới tính).
  layoutCases(
    'ProfileForm',
    () => Padding(
      padding: const EdgeInsets.all(24),
      child: ProfileForm(
        initialName: 'Nguyễn Trần Phương Anh',
        initialGrade: 3,
        initialGender: 'girl',
        submitLabel: 'Bắt đầu nào!',
        onSubmit: (_, __, ___) {},
      ),
    ),
  );

  // Đợt 4 — avatar hồ sơ: HUD có viên thuốc avatar + tên bé dài
  // nhất (24 ký tự) cùng dữ liệu xấu nhất của 3 chip.
  layoutCases(
    'HomeHud avatar',
    () => Align(
      alignment: Alignment.topCenter,
      child: HomeHud(
        stars: 9999,
        coins: 1234567,
        streakDays: 365,
        streakActiveToday: true,
        menuDot: true,
        onMenuTap: () {},
        avatarAsset: 'assets/images/avatars/avatar_fox_girl.webp',
        profileName: 'Nguyễn Trần Phương Anh',
        profileColor: profileColor(4),
        onAvatarTap: () {},
      ),
    ),
  );

  // Đợt 4 — avatar hồ sơ: avatar tròn ở vài cỡ dùng thật.
  layoutCases(
    'ProfileAvatar',
    () => const Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        ProfileAvatar(
          assetPath: 'assets/images/avatars/avatar_fox_boy.webp',
          color: Color(0xFF1E88E5),
          size: 32,
        ),
        ProfileAvatar(
          assetPath: 'assets/images/avatars/avatar_panda.webp',
          color: Color(0xFFD81B60),
          size: 44,
        ),
        ProfileAvatar(
          assetPath: 'assets/images/avatars/avatar_dolphin.webp',
          color: Color(0xFF43A047),
          size: 52,
        ),
      ],
    ),
  );

  // Đợt 4 — avatar hồ sơ: thẻ ảnh đại diện (miễn phí, đang dùng,
  // chưa mua giá cao) trong lưới 3 cột như cửa hàng thật.
  layoutCases(
    'AvatarCard',
    () => GridView.count(
      crossAxisCount: 3,
      crossAxisSpacing: 10,
      mainAxisSpacing: 10,
      childAspectRatio: 0.80,
      padding: const EdgeInsets.all(12),
      children: [
        AvatarCard(
          def: const AvatarDef(id: 'fox_girl', name: 'Cáo hồng', price: 0),
          owned: true,
          active: true,
          selected: true,
          coins: 999999,
          color: profileColor(4),
          onTap: _noop,
        ),
        AvatarCard(
          def: const AvatarDef(id: 'dolphin', name: 'Cá heo', price: 250),
          owned: false,
          active: false,
          selected: false,
          coins: 0,
          color: profileColor(4),
          onTap: _noop,
        ),
        AvatarCard(
          def: const AvatarDef(id: 'panda', name: 'Gấu trúc', price: 200),
          owned: true,
          active: false,
          selected: false,
          coins: 0,
          color: profileColor(4),
          onTap: _noop,
        ),
      ],
    ),
  );

  // Đợt 4: danh sách đổi bé (tên dài nhất, bé đang chọn).
  layoutCases(
    'ProfilePickerList',
    () => Padding(
      padding: const EdgeInsets.all(16),
      child: ProfilePickerList(
        profiles: const [
          ChildProfile(
              id: 1,
              name: 'Nguyễn Trần Phương Anh',
              grade: 5,
              gender: 'girl',
              createdAt: 1),
          ChildProfile(
              id: 2, name: 'Bé', grade: 3, gender: 'boy', createdAt: 2),
        ],
        activeId: 1,
        onSelect: (_) {},
      ),
    ),
  );

  // Đợt 4 — avatar hồ sơ: danh sách đổi bé hiện avatar từng bé
  // (một bé đã chọn avatar mua, một bé dùng mặc định).
  layoutCases(
    'ProfilePickerList avatar',
    () => Padding(
      padding: const EdgeInsets.all(16),
      child: ProfilePickerList(
        profiles: const [
          ChildProfile(
              id: 1,
              name: 'Nguyễn Trần Phương Anh',
              grade: 5,
              gender: 'girl',
              createdAt: 1),
          ChildProfile(
              id: 2, name: 'Bé', grade: 3, gender: 'boy', createdAt: 2),
        ],
        activeId: 2,
        onSelect: (_) {},
        avatarDefs: const [
          AvatarDef(id: 'fox_boy', name: 'Cáo xanh', price: 0),
          AvatarDef(id: 'fox_girl', name: 'Cáo hồng', price: 0),
          AvatarDef(id: 'panda', name: 'Gấu trúc', price: 200),
        ],
        chosenAvatarIds: const {1: 'panda'},
      ),
    ),
  );

  // Đợt A+B — thanh tiến trình lượt (kèm chữ cổ vũ 2 câu cuối).
  layoutCases(
    'SessionProgressBar gần đích',
    () => const Padding(
      padding: EdgeInsets.all(16),
      child: SessionProgressBar(done: 8, total: 10),
    ),
  );

  layoutCases(
    'SessionProgressBar mới bắt đầu',
    () => const Padding(
      padding: EdgeInsets.all(16),
      child: SessionProgressBar(done: 0, total: 10),
    ),
  );

  // Đợt rương mốc — bảng tiến trình chuỗi (đường mốc thưởng).
  for (final s in _sizes.entries) {
    for (final k in _textScales) {
      for (final cur in const [0, 5, 14, 30]) {
        testWidgets(
            'StreakProgressSheet · ${s.key} · chữ x$k · chuỗi $cur không tràn',
            (tester) async {
          tester.view.devicePixelRatio = 3.0;
          tester.view.physicalSize = s.value * 3.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          await tester.pumpWidget(
            ProviderScope(
              overrides: [
                streakProvider.overrideWith(
                  (ref) async =>
                      StreakState(current: cur, best: cur, month: '2026-12'),
                ),
              ],
              child: MaterialApp(
                builder: (context, c) => MediaQuery(
                  data: MediaQuery.of(context)
                      .copyWith(textScaler: TextScaler.linear(k)),
                  child: c!,
                ),
                home: const Scaffold(body: StreakProgressSheet()),
              ),
            ),
          );
          await tester.pump();
          expect(tester.takeException(), isNull);
        });
      }
    }
  }

  // Mốc giãn đều: 4 rương không đè nhau ở màn 360dp
  // (trước đây mốc 3 và 7 theo tỉ lệ ngày bị sát nhau).
  testWidgets('StreakProgressSheet · 360x640 · 4 rương không đè nhau',
      (tester) async {
    tester.view.devicePixelRatio = 3.0;
    tester.view.physicalSize = const Size(360, 640) * 3.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          streakProvider.overrideWith(
            (ref) async =>
                const StreakState(current: 5, best: 5, month: '2026-12'),
          ),
        ],
        child: const MaterialApp(
          home: Scaffold(body: StreakProgressSheet()),
        ),
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
    final chests = find.byType(GameImage);
    expect(chests, findsNWidgets(4));
    final rects = [
      for (var i = 0; i < 4; i++) tester.getRect(chests.at(i)),
    ]..sort((a, b) => a.left.compareTo(b.left));
    for (var i = 0; i < rects.length - 1; i++) {
      expect(
        rects[i].right <= rects[i + 1].left + 0.5,
        isTrue,
        reason: 'rương ${i + 1} và ${i + 2} đè nhau: '
            '${rects[i]} vs ${rects[i + 1]}',
      );
    }
  });

  // Phase event: màn tải gói asset (đang tải + có lỗi/thử lại).
  layoutCases(
    'AssetDownloadView đang tải',
    () => const AssetDownloadView(
      progress: AssetDownloadProgress(
        downloadedBytes: 5242880,
        totalBytes: 12912189,
        doneFiles: 90,
        totalFiles: 222,
      ),
    ),
  );
  layoutCases(
    'AssetDownloadView lỗi',
    () => AssetDownloadView(
      progress: const AssetDownloadProgress(
        downloadedBytes: 0,
        totalBytes: 12912189,
        doneFiles: 0,
        totalFiles: 222,
      ),
      errorText: 'Chưa tải xong hình ảnh. Kiểm tra mạng rồi thử lại nhé!',
      onRetry: _noop,
    ),
  );
  // Tuyết rơi phủ toàn màn (không chặn chạm, không tràn).
  layoutCases(
    'Snowfall',
    () => const Stack(children: [Positioned.fill(child: Snowfall())]),
  );

  // Thẻ nhiệm vụ: tiêu đề dài 2 dòng + tiến trình 0/5 vẫn nằm gọn
  // trong thẻ (trước đây height cố định 72 làm thanh đè viền dưới).
  for (final s in _sizes.entries) {
    for (final k in _textScales) {
      testWidgets('QuestSheet tiêu đề dài · ${s.key} · chữ x$k không tràn',
          (tester) async {
        tester.view.devicePixelRatio = 3.0;
        tester.view.physicalSize = s.value * 3.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              todayQuestsProvider.overrideWith((ref) async => const [
                    QuestView(
                        id: 'review_due',
                        target: 10,
                        progress: 10,
                        extra: null,
                        claimed: true),
                    QuestView(
                        id: 'new_lesson',
                        target: 1,
                        progress: 1,
                        extra: null,
                        claimed: true),
                    QuestView(
                        id: 'weak_skill',
                        target: 5,
                        progress: 0,
                        extra: 'so_sanh_so_thap_phan',
                        claimed: false),
                  ]),
              streakProvider.overrideWith((ref) async =>
                  const StreakState(current: 2, best: 3, month: '2026-12')),
            ],
            child: MaterialApp(
              builder: (context, c) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: TextScaler.linear(k)),
                child: c!,
              ),
              home: const Scaffold(
                body: Align(
                  alignment: Alignment.bottomCenter,
                  child: QuestSheet(),
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump();
        expect(tester.takeException(), isNull);
        // Thanh tiến trình của thẻ thứ 3 phải nằm trong thẻ của nó.
        final bars = find.byType(LinearProgressIndicator);
        expect(bars, findsNWidgets(3));
        final barRect = tester.getRect(bars.at(2));
        final cardRect = tester.getRect(
          find.ancestor(of: bars.at(2), matching: find.byType(Container)).first,
        );
        expect(barRect.bottom <= cardRect.bottom + 0.5, isTrue,
            reason: 'thanh tiến trình đè viền dưới thẻ');
        expect(barRect.top >= cardRect.top - 0.5, isTrue);
      });
    }
  }

  // Dấu hiệu đã học chồng góc node (sao vàng / tick xanh).
  layoutCases(
    'NodeDoneBadge sao vàng',
    () => const Center(
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          SizedBox(width: 72, height: 72),
          Positioned(right: -4, top: -4, child: NodeDoneBadge(practiced: true)),
        ],
      ),
    ),
  );
  layoutCases(
    'NodeDoneBadge tick xanh',
    () => const Center(
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          SizedBox(width: 72, height: 72),
          Positioned(
              right: -4, top: -4, child: NodeDoneBadge(practiced: false)),
        ],
      ),
    ),
  );

  // Bộ chọn bé trong góc phụ huynh: nhiều bé, tên dài.
  layoutCases(
    'ProfilePicker',
    () => Padding(
      padding: const EdgeInsets.all(16),
      child: ProfilePicker(
        profiles: const [
          ChildProfile(
              id: 1, name: 'Pi', grade: 5, gender: 'boy', createdAt: 0),
          ChildProfile(
              id: 2,
              name: 'Quýt Nguyễn Thị',
              grade: 3,
              gender: 'girl',
              createdAt: 0),
          ChildProfile(
              id: 3, name: 'Bé Ba', grade: 4, gender: 'girl', createdAt: 0),
        ],
        activeId: 1,
        viewId: 2,
        onPick: (_) {},
      ),
    ),
  );

  // Góc phụ huynh 3 tab (bố cục mới): mở PIN, đi qua cả 3 tab,
  // mở mục gập «Sao từng đảo» + «Cộng xu thử nghiệm», kiểm không tràn
  // ở mọi cỡ màn hình × cỡ chữ. Dùng FakeDb (DB thật treo trong
  // testWidgets vì sqflite_ffi chạy isolate riêng).
  group('Góc phụ huynh 3 tab', () {
    setUpAll(() {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
      AppDatabase.testDatabasePath = inMemoryDatabasePath;
    });

    /// Cuộn ListView tới khi [finder] xuất hiện trong cây rồi đưa nó
    /// về gần đầu khung nhìn. Dùng jumpTo (đồng bộ, không animation)
    /// thay cho scrollUntilVisible/drag: animation cuộn + pump trong
    /// test hay gây lỗi «Build scheduled during frame» (future của
    /// FutureBuilder hoàn tất giữa chừng một frame đang build) và
    /// scrollUntilVisible chỉ cuộn được một chiều (xuống).
    Future<void> scrollTo(WidgetTester tester, Finder finder) async {
      ScrollController controller() =>
          tester.widget<Scrollable>(find.byType(Scrollable).first).controller!;
      Future<void> jump(double pixels) async {
        final c = controller();
        c.jumpTo(pixels.clamp(0.0, c.position.maxScrollExtent));
        // pump có Duration để đồng hồ giả trôi: FutureBuilder của
        // bảng kỹ năng nạp skills.json qua rootBundle, cần thời gian
        // giả trôi mới hoàn tất (pump() không đối số thì không trôi).
        await tester.pump(const Duration(milliseconds: 100));
      }

      // Quét xuống từng bước cho tới khi mục được dựng.
      for (var i = 0; i < 40 && finder.evaluate().isEmpty; i++) {
        await jump(controller().position.pixels + 300);
      }
      // Chưa thấy thì quét ngược lên đầu.
      for (var i = 0; i < 40 && finder.evaluate().isEmpty; i++) {
        await jump(controller().position.pixels - 300);
      }
      expect(finder, findsOneWidget);
      // Đưa mục về gần đầu khung nhìn để tap chạm đúng chỗ.
      // getTopLeft trả tọa độ toàn màn hình: AppBar chiếm ~56px đầu
      // nên mục ở y < 80 coi như đã chui dưới AppBar, tap sẽ chạm
      // AppBar thay vì mục (từng làm tap tab «Kỹ năng» trượt).
      final top = tester.getTopLeft(finder).dy;
      if (top < 80 || top > 400) {
        await jump(controller().position.pixels + top - 100);
      }
    }

    /// Chờ nội dung ổn định trước khi cuộn: các FutureBuilder
    /// (tóm tắt, top kỹ năng, hộp ôn, bảng kỹ năng) hoàn tất lệch
    /// nhau từng pump, ảnh/font và animation ExpansionTile cũng cần
    /// thời gian giả trôi — cuộn khi nội dung còn cao dần thì mục
    /// tiêu trôi khỏi tầm quét. 15 pump x 100ms là đủ cho mọi lần
    /// nạp (đã kiểm chứng: 20 pump sau đổi tab thì bảng kỹ năng
    /// hiện ngay; dò «ổn định» theo maxScrollExtent hay thoát sớm
    /// trong khoảng lặng giữa hai lần hoàn tất lệch nhau).
    Future<void> settle(WidgetTester tester) async {
      for (var i = 0; i < 15; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    Future<void> pumpParent(
      WidgetTester tester, {
      required Size size,
      required double textScale,
    }) async {
      tester.view.devicePixelRatio = 3.0;
      tester.view.physicalSize = size * 3.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.runAsync(loadTestFonts);
      await tester.pumpWidget(
        ProviderScope(
          overrides: parentTestOverrides(ParentFakeDb()),
          child: MaterialApp(
            theme: ThemeData(fontFamily: 'Nunito'),
            builder: (context, c) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: TextScaler.linear(textScale)),
              child: c!,
            ),
            home: const ParentScreen(),
          ),
        ),
      );
      Future<void> frames({int n = 4}) async {
        for (var i = 0; i < n; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
      }

      await frames();
      await tester.enterText(find.byType(TextField).first, '1234');
      await tester.tap(find.text('Mở khóa'));
      await frames();
      FocusManager.instance.primaryFocus?.unfocus();
      await frames();
      await settle(tester);
      // ListView chỉ dựng widget gần tầm nhìn: cuộn tới mục rồi mới
      // kiểm tra (màn nhỏ/chữ to thì «Kỹ năng yếu nhất» nằm dưới nếp gấp).
      await scrollTo(tester, find.text('Kỹ năng yếu nhất'));
      expect(find.text('Kỹ năng yếu nhất'), findsOneWidget);
    }

    for (final s in _sizes.entries) {
      for (final k in _textScales) {
        testWidgets('Góc phụ huynh · ${s.key} · chữ x$k · 3 tab không tràn',
            (tester) async {
          await pumpParent(tester, size: s.value, textScale: k);
          // Tab Học tập: mở «Sao từng đảo».
          await scrollTo(tester, find.text('Sao từng đảo'));
          await tester.tap(find.text('Sao từng đảo'));
          await settle(tester);
          // Tab Kỹ năng.
          await scrollTo(tester, find.text('Kỹ năng'));
          await tester.tap(find.text('Kỹ năng'));
          await settle(tester);
          await scrollTo(
              tester, find.text('Độ chính xác theo kỹ năng (20 câu gần nhất)'));
          expect(find.text('Độ chính xác theo kỹ năng (20 câu gần nhất)'),
              findsOneWidget);
          // Tab Hồ sơ & Cài đặt: mở «Cộng xu thử nghiệm», xuống tới
          // vùng nguy hiểm.
          await scrollTo(tester, find.text('Hồ sơ & Cài đặt'));
          await tester.tap(find.text('Hồ sơ & Cài đặt'));
          await settle(tester);
          await scrollTo(tester, find.text('Thời gian đọc mẹo hay'));
          expect(find.text('Thời gian đọc mẹo hay'), findsOneWidget);
          expect(find.text('Tự động'), findsOneWidget);
          await scrollTo(tester, find.text('Cộng xu thử nghiệm'));
          await tester.tap(find.text('Cộng xu thử nghiệm'));
          await settle(tester);
          await scrollTo(tester, find.text('Vùng nguy hiểm'));
          expect(tester.takeException(), isNull);
        });
      }
    }
  });

  // Cửa hàng phương án C «cuộn gập sân khấu» (anh duyệt 08/12):
  // đầu trang có huy hiệu Noel + viên thuốc Ước mơ + chip; cuộn
  // xuống sân khấu gập hết, hàng chip dính trên cùng; không tràn
  // ở mọi cỡ màn × cỡ chữ.
  group('Cửa hàng cuộn gập sân khấu', () {
    for (final s in _sizes.entries) {
      for (final k in _textScales) {
        testWidgets('ShopScreen · ${s.key} · chữ x$k · đầu trang + cuộn gập',
            (tester) async {
          tester.view.devicePixelRatio = 3.0;
          tester.view.physicalSize = s.value * 3.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          // Font thật để đo chữ đúng cỡ như máy thật (font test
          // mặc định rộng bất thường làm header tràn giả).
          await tester.runAsync(loadTestFonts);
          await tester.pumpWidget(
            ProviderScope(
              overrides: shopTestOverrides(),
              child: MaterialApp(
                theme: ThemeData(
                  colorScheme: ColorScheme.fromSeed(
                    seedColor: const Color(0xFF00897B),
                    secondary: const Color(0xFFF57C00),
                  ),
                  useMaterial3: true,
                  fontFamily: 'Nunito',
                ),
                builder: (context, c) => MediaQuery(
                  data: MediaQuery.of(context)
                      .copyWith(textScaler: TextScaler.linear(k)),
                  child: c!,
                ),
                home: const ShopScreen(),
              ),
            ),
          );
          // FutureProvider + việc post-frame cần vài nhịp; sân
          // khấu có hoạt cảnh sóng lặp nên không pumpAndSettle.
          for (var i = 0; i < 6; i++) {
            await tester.pump(const Duration(milliseconds: 100));
          }
          expect(tester.takeException(), isNull);
          // Đầu trang: huy hiệu Noel + viên thuốc Ước mơ + chip.
          expect(find.text('Noel · đến 2/1'), findsOneWidget);
          expect(find.text('Ngầu lòi — còn 51 xu nữa!'), findsOneWidget);
          expect(find.text('Trang phục'), findsOneWidget);
          final badgeTop = tester.getTopLeft(find.byType(NoelEventBadge)).dy;
          expect(badgeTop, greaterThan(0));
          // Lưới trang phục dài hơn màn: gợi ý vuốt hiện ở đầu trang.
          final hintTop = tester.widget<AnimatedOpacity>(find.ancestor(
              of: find.text('Vuốt lên xem thêm'),
              matching: find.byType(AnimatedOpacity)));
          expect(hintTop.opacity, 1);
          // Cuộn xuống: sân khấu gập đi (huy hiệu trôi khỏi màn),
          // hàng chip dính lại ngay dưới header.
          await tester.drag(
              find.byType(CustomScrollView), const Offset(0, -600));
          for (var i = 0; i < 4; i++) {
            await tester.pump(const Duration(milliseconds: 100));
          }
          expect(tester.takeException(), isNull);
          // Sân khấu đã gập: huy hiệu + viên thuốc trôi khỏi màn
          // (finder mặc định không thấy widget ngoài viewport).
          expect(find.text('Noel · đến 2/1'), findsNothing);
          expect(find.text('Ngầu lòi — còn 51 xu nữa!'), findsNothing);
          // Hàng chip dính ngay dưới header, gợi ý vuốt đã ẩn.
          final chipTop = tester.getTopLeft(find.text('Trang phục')).dy;
          expect(chipTop, lessThan(140));
          expect(find.text('Trang phục'), findsOneWidget);
          final hint = tester.widget<AnimatedOpacity>(find.ancestor(
              of: find.text('Vuốt lên xem thêm'),
              matching: find.byType(AnimatedOpacity)));
          expect(hint.opacity, 0);
        });
      }
    }
  });
  // Chọn bé lúc vào app + popup Tip đồng hồ tổng + banner cập
  // nhật (anh yêu cầu 08/12 tối): không tràn ở mọi cỡ màn × chữ.
  group('Chọn bé + Tip + banner cập nhật', () {
    for (final s in _sizes.entries) {
      for (final k in _textScales) {
        testWidgets('ProfilePickerScreen · ${s.key} · chữ x$k không tràn',
            (tester) async {
          tester.view.devicePixelRatio = 3.0;
          tester.view.physicalSize = s.value * 3.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          await tester.runAsync(loadTestFonts);
          await tester.pumpWidget(
            ProviderScope(
              overrides: [
                avatarDefsProvider.overrideWith(
                  (ref) async => const [
                    AvatarDef(id: 'fox_girl', name: 'Cáo bé gái', price: 0),
                    AvatarDef(id: 'fox_boy', name: 'Cáo bé trai', price: 0),
                  ],
                ),
                profileAvatarIdsProvider.overrideWith((ref) async => const {}),
              ],
              child: MaterialApp(
                theme: ThemeData(fontFamily: 'Nunito'),
                builder: (context, c) => MediaQuery(
                  data: MediaQuery.of(context)
                      .copyWith(textScaler: TextScaler.linear(k)),
                  child: c!,
                ),
                home: const ProfilePickerScreen(
                  profiles: [
                    ChildProfile(
                      id: 1,
                      name: 'Nguyễn Trần Phương Anh',
                      grade: 3,
                      gender: genderGirl,
                      createdAt: 1,
                    ),
                    ChildProfile(
                      id: 2,
                      name: 'Nguyễn Trần Đức Anh',
                      grade: 5,
                      gender: genderBoy,
                      createdAt: 2,
                    ),
                  ],
                  lastUsedProfileId: 1,
                ),
              ),
            ),
          );
          for (var i = 0; i < 4; i++) {
            await tester.pump(const Duration(milliseconds: 100));
          }
          // Tiêu đề nằm trong ảnh header cắt từ mẫu 23/12.
          expect(find.byType(Image), findsWidgets);
          expect(tester.takeException(), isNull);
        });

        testWidgets('DailyTipDialog · ${s.key} · chữ x$k không tràn',
            (tester) async {
          tester.view.devicePixelRatio = 3.0;
          tester.view.physicalSize = s.value * 3.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          await tester.runAsync(loadTestFonts);
          await tester.pumpWidget(
            MaterialApp(
              theme: ThemeData(fontFamily: 'Nunito'),
              builder: (context, c) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: TextScaler.linear(k)),
                child: c!,
              ),
              home: const Scaffold(
                body: DailyTipDialog(
                  tips: [
                    DailyTip(
                      id: 't1',
                      grade: 5,
                      skill: 'doi_don_vi',
                      title: 'Đổi đơn vị đo độ dài thật nhanh',
                      body: 'Muốn đổi từ mét sang xăng-ti-mét, con nhân '
                          'với 100. Muốn đổi ngược lại, con chia cho 100. '
                          'Nhớ kiểm tra lại đơn vị ở đáp án nhé!',
                    ),
                    DailyTip(
                      id: 't2',
                      grade: 5,
                      skill: 'doi_don_vi',
                      title: 'Mẹo hai',
                      body: 'Nội dung mẹo hai.',
                    ),
                  ],
                  configuredReadSeconds: 20,
                ),
              ),
            ),
          );
          await tester.pump();
          expect(find.text('Đóng (20 giây)'), findsOneWidget);
          expect(tester.takeException(), isNull);
          // Hết giờ để timer không còn treo khi test kết thúc.
          await tester.pump(const Duration(seconds: 20));
          expect(find.text('Đóng'), findsOneWidget);
          expect(tester.takeException(), isNull);
        });

        testWidgets('DataUpdateNoticeBanner · ${s.key} · chữ x$k không tràn',
            (tester) async {
          tester.view.devicePixelRatio = 3.0;
          tester.view.physicalSize = s.value * 3.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          await tester.runAsync(loadTestFonts);
          final container = ProviderContainer();
          addTearDown(container.dispose);
          container.read(dataUpdateNoticeProvider.notifier).state =
              'Có bài học mới vừa được cập nhật! Con mở đảo để xem nhé.';
          await tester.pumpWidget(
            UncontrolledProviderScope(
              container: container,
              child: MaterialApp(
                theme: ThemeData(fontFamily: 'Nunito'),
                builder: (context, c) => MediaQuery(
                  data: MediaQuery.of(context)
                      .copyWith(textScaler: TextScaler.linear(k)),
                  child: c!,
                ),
                home: const Scaffold(
                  body: Padding(
                    padding: EdgeInsets.all(16),
                    child: DataUpdateNoticeBanner(),
                  ),
                ),
              ),
            ),
          );
          await tester.pump();
          expect(find.byType(DataUpdateNoticeBanner), findsOneWidget);
          expect(tester.takeException(), isNull);
        });
      }
    }
  });
}

void _noop() {}
