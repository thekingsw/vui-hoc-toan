// Test logic thuần hồ sơ bé (Đợt 4).
import 'package:flutter_test/flutter_test.dart';
import 'package:toan_lop_5/services/profile_logic.dart';

ChildProfile _p(int id, {String name = 'Bé', int grade = 5, String gender = 'boy'}) {
  return ChildProfile(
    id: id,
    name: name,
    grade: grade,
    gender: gender,
    createdAt: id * 1000,
  );
}

void main() {
  group('normalizeGrade / normalizeGender', () {
    test('lớp hợp lệ giữ nguyên, lớp lạ về 5', () {
      expect(normalizeGrade(3), 3);
      expect(normalizeGrade(4), 4);
      expect(normalizeGrade(5), 5);
      expect(normalizeGrade(2), 5);
      expect(normalizeGrade(6), 5);
      expect(normalizeGrade(null), 5);
    });

    test('giới tính girl giữ nguyên, còn lại về boy', () {
      expect(normalizeGender('girl'), genderGirl);
      expect(normalizeGender('boy'), genderBoy);
      expect(normalizeGender(null), genderBoy);
      expect(normalizeGender('khac'), genderBoy);
    });
  });

  group('tên hồ sơ', () {
    test('tên trống bị báo lỗi, tên hợp lệ qua', () {
      expect(validateProfileName(''), isNotNull);
      expect(validateProfileName('   '), isNotNull);
      expect(validateProfileName('Bé'), isNull);
      expect(validateProfileName('  Nguyễn Văn Bé  '), isNull);
    });

    test('tên quá dài bị báo lỗi', () {
      expect(validateProfileName('a' * 25), isNotNull);
      expect(validateProfileName('a' * 24), isNull);
    });

    test('sanitize cắt khoảng trắng, trống thì dùng mặc định', () {
      expect(sanitizeProfileName('  Bé  '), 'Bé');
      expect(sanitizeProfileName(''), defaultProfileName);
      expect(sanitizeProfileName('   '), defaultProfileName);
    });
  });

  group('xóa hồ sơ', () {
    test('chỉ còn 1 hồ sơ thì không xóa được', () {
      expect(canDeleteProfile(totalProfiles: 1), isFalse);
      expect(canDeleteProfile(totalProfiles: 2), isTrue);
      expect(canDeleteProfile(totalProfiles: 0), isFalse);
    });

    test('xóa hồ sơ không phải đang dùng thì giữ nguyên đang dùng', () {
      final profiles = [_p(1), _p(2), _p(3)];
      expect(
        activeProfileAfterDelete(profiles: profiles, deletedId: 2, activeId: 1),
        1,
      );
    });

    test('xóa hồ sơ đang dùng thì chuyển sang hồ sơ còn lại đầu tiên', () {
      final profiles = [_p(1), _p(2), _p(3)];
      expect(
        activeProfileAfterDelete(profiles: profiles, deletedId: 1, activeId: 1),
        2,
      );
      expect(
        activeProfileAfterDelete(profiles: profiles, deletedId: 3, activeId: 3),
        1,
      );
    });
  });

  group('resolveActiveProfileId', () {
    test('chưa có hồ sơ nào thì null', () {
      expect(resolveActiveProfileId(profiles: const [], savedId: 1), isNull);
      expect(resolveActiveProfileId(profiles: const [], savedId: null), isNull);
    });

    test('id đã lưu còn tồn tại thì giữ nguyên', () {
      expect(
        resolveActiveProfileId(profiles: [_p(1), _p(2)], savedId: 2),
        2,
      );
    });

    test('id đã lưu không còn thì lấy hồ sơ đầu tiên', () {
      expect(
        resolveActiveProfileId(profiles: [_p(3), _p(5)], savedId: 9),
        3,
      );
      expect(
        resolveActiveProfileId(profiles: [_p(3), _p(5)], savedId: null),
        3,
      );
    });
  });

  group('ChildProfile.fromMap', () {
    test('đọc đúng một dòng DB', () {
      final p = ChildProfile.fromMap({
        'id': 7,
        'name': 'Miu',
        'grade': 3,
        'gender': 'girl',
        'mascot': null,
        'created_at': 12345,
      });
      expect(p.id, 7);
      expect(p.name, 'Miu');
      expect(p.grade, 3);
      expect(p.isGirl, isTrue);
      expect(p.label, 'Miu · Lớp 3');
      expect(p.createdAt, 12345);
    });

    test('dữ liệu lạ được chuẩn hóa an toàn', () {
      final p = ChildProfile.fromMap({
        'id': 1,
        'name': '  ',
        'grade': 9,
        'gender': '???',
        'created_at': null,
      });
      expect(p.name, defaultProfileName);
      expect(p.grade, 5);
      expect(p.gender, genderBoy);
      expect(p.createdAt, 0);
    });
  });
}
