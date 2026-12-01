import 'dart:convert';

import 'package:flutter/services.dart';

import 'badge_logic.dart';
import 'database_service.dart';
import 'quest_logic.dart' show todayString;
import 'skill_logic.dart';

/// Thông tin hiển thị một kỹ năng (assets/config/skills.json).
class SkillInfo {
  const SkillInfo({
    required this.id,
    required this.name,
    required this.icon,
    required this.badgeName,
    required this.desc,
  });

  final String id;
  final String name;
  final String icon;
  final String badgeName;
  final String desc;
}

/// Một huy hiệu vừa được cấp (để hiện sau màn kết quả).
class BadgeAward {
  const BadgeAward({
    required this.badgeId,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.coins,
    this.tier = 0,
  });

  final String badgeId;

  /// Tên vui của huy hiệu, vd «Thợ săn phân số».
  final String title;

  /// Vd «Bậc Bạc · Phân số» hoặc mô tả hành trình.
  final String subtitle;
  final String icon;
  final int coins;

  /// 1/2/3 cho huy hiệu kỹ năng, 0 cho huy hiệu hành trình.
  final int tier;
}

/// Cấp huy hiệu (SPEC F4): kiểm tra mọi loại, cấp idempotent,
/// xu qua claimReward('badge:$id'). Trả về huy hiệu MỚI cấp.
class BadgeService {
  BadgeService(this._db);

  final AppDatabase _db;

  Map<String, SkillInfo>? _skills;
  Map<String, dynamic>? _badgeDefs;

  Future<Map<String, SkillInfo>> skills() async {
    if (_skills != null) return _skills!;
    final raw = await rootBundle.loadString('assets/config/skills.json');
    final json = jsonDecode(raw) as Map<String, dynamic>;
    final map = <String, SkillInfo>{};
    final skillsRaw = json['skills'] as Map<String, dynamic>? ?? {};
    for (final e in skillsRaw.entries) {
      final v = Map<String, dynamic>.from(e.value as Map);
      map[e.key] = SkillInfo(
        id: e.key,
        name: v['name'] as String? ?? prettySkillName(e.key),
        icon: v['icon'] as String? ?? 'star',
        badgeName: v['badge'] as String? ?? prettySkillName(e.key),
        desc: v['desc'] as String? ?? '',
      );
    }
    return _skills = map;
  }

  Future<SkillInfo> skillInfo(String skillId) async {
    final all = await skills();
    return all[skillId] ??
        SkillInfo(
          id: skillId,
          name: prettySkillName(skillId),
          icon: 'star',
          badgeName: prettySkillName(skillId),
          desc: '',
        );
  }

  Future<Map<String, dynamic>> _defs() async {
    if (_badgeDefs != null) return _badgeDefs!;
    final raw = await rootBundle.loadString('assets/config/badges.json');
    return _badgeDefs = jsonDecode(raw) as Map<String, dynamic>;
  }

  /// Định nghĩa huy hiệu hành trình (cho màn Bộ sưu tập).
  Future<Map<String, dynamic>> journeyDefs() async {
    final defs = await _defs();
    return Map<String, dynamic>.from(defs['journey'] as Map? ?? {});
  }

  Future<List<BadgeAward>> checkAndAward() async {
    final defs = await _defs();
    final tierCoins =
        Map<String, dynamic>.from(defs['skill_tiers'] as Map? ?? {});
    final journey =
        Map<String, dynamic>.from(defs['journey'] as Map? ?? {});
    final awards = <BadgeAward>[];

    Future<void> grant(BadgeAward a) async {
      if (await _db.awardBadge(a.badgeId)) {
        if (a.coins > 0) {
          await _db.claimReward('badge:${a.badgeId}', a.coins);
        }
        awards.add(a);
      }
    }

    // 1) Huy hiệu theo kỹ năng (3 bậc trên cửa sổ 20 câu).
    final windows = await _db.skillWindows();
    for (final e in windows.entries) {
      final days = e.value
          .map((x) => todayString(
              DateTime.fromMillisecondsSinceEpoch(x.$1)))
          .toSet()
          .length;
      final tier = evaluateSkillTier(
          e.value.map((x) => x.$2).toList(), days);
      if (tier == 0) continue;
      final info = await skillInfo(e.key);
      for (var t = 1; t <= tier; t++) {
        await grant(BadgeAward(
          badgeId: 'skill:${e.key}:$t',
          title: info.badgeName,
          subtitle: 'Bậc ${['', 'Đồng', 'Bạc', 'Vàng'][t]} · ${info.name}',
          icon: info.icon,
          coins: (tierCoins['$t'] as num?)?.toInt() ?? 0,
          tier: t,
        ));
      }
    }

    // 2) Vượt qua chính mình.
    final history = await _db.answerHistory();
    final comeback = detectComeback(history
        .map((r) => AnswerEvent(
              r['question_id'] as String,
              ((r['correct'] as int?) ?? 0) == 1,
              todayString(DateTime.fromMillisecondsSinceEpoch(
                  (r['answered_at'] as int?) ?? 0)),
            ))
        .toList());
    await _grantJourney(grant, journey, 'comeback', comeback);

    // 3) Tốt nghiệp hộp ôn.
    await _grantJourney(
        grant, journey, 'graduated', await _db.badgeCounter('graduated'));

    // 4) Chuỗi ngày (theo kỷ lục để không mất khi đứt chuỗi).
    final streakRow = await _db.streakRow();
    final best = (streakRow?['best'] as int?) ?? 0;
    await _grantJourney(grant, journey, 'streak', best);

    // 5) Ba sao một đảo.
    final starsDef =
        Map<String, dynamic>.from(journey['stars'] as Map? ?? {});
    final progress = await _db.allIslandProgress();
    for (final p in progress.values) {
      if (p.bestStars >= 3) {
        await grant(BadgeAward(
          badgeId: 'stars:${p.islandId}',
          title: starsDef['name'] as String? ?? 'Sao biển',
          subtitle: starsDef['desc'] as String? ?? '',
          icon: starsDef['icon'] as String? ?? 'star',
          coins: (starsDef['coins'] as num?)?.toInt() ?? 0,
        ));
      }
    }

    // 6) Người tiết kiệm: đã mua được món ước mơ (counter 'wish_achieved').
    await _grantSingle(grant, journey, 'saver',
        await _db.badgeCounter('wish_achieved') > 0);

    // 7) Thợ xây đảo: có công trình cấp ≥ 1 trên đảo của tớ.
    final levels = await _db.islandBuildLevels();
    await _grantSingle(
        grant, journey, 'builder', levels.values.any((l) => l >= 1));

    return awards;
  }

  /// Huy hiệu hành trình một mốc (không có milestones): cấp 1 lần khi
  /// điều kiện [done] đúng.
  Future<void> _grantSingle(
    Future<void> Function(BadgeAward) grant,
    Map<String, dynamic> journey,
    String key,
    bool done,
  ) async {
    if (!done) return;
    final def = Map<String, dynamic>.from(journey[key] as Map? ?? {});
    await grant(BadgeAward(
      badgeId: '$key:1',
      title: def['name'] as String? ?? key,
      subtitle: def['desc'] as String? ?? '',
      icon: def['icon'] as String? ?? 'star',
      coins: (def['coins'] as num?)?.toInt() ?? 0,
    ));
  }

  Future<void> _grantJourney(
    Future<void> Function(BadgeAward) grant,
    Map<String, dynamic> journey,
    String key,
    int count,
  ) async {
    final def = Map<String, dynamic>.from(journey[key] as Map? ?? {});
    final milestones =
        (def['milestones'] as List? ?? []).map((e) => (e as num).toInt()).toList();
    final coins =
        (def['coins'] as List? ?? []).map((e) => (e as num).toInt()).toList();
    for (var i = 0; i < milestones.length; i++) {
      if (count < milestones[i]) continue;
      await grant(BadgeAward(
        badgeId: '$key:${milestones[i]}',
        title: def['name'] as String? ?? key,
        subtitle: def['desc'] as String? ?? '',
        icon: def['icon'] as String? ?? 'star',
        coins: i < coins.length ? coins[i] : 0,
      ));
    }
  }
}
