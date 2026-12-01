// Hồ sơ bé (Đợt 4 — SPEC_profile_phan_lop.md mục 2.1, 2.2).
// Logic thuần: model + kiểm tra hợp lệ, không đụng DB/giao diện.

/// Giới tính lưu trong DB: 'boy' (bé trai) / 'girl' (bé gái).
/// Dùng cho lọc trang phục ở bước 3; bước 1 chỉ lưu + chọn lúc tạo.
const String genderBoy = 'boy';
const String genderGirl = 'girl';

/// Các lớp chọn được khi tạo hồ sơ.
const List<int> profileGrades = [3, 4, 5];

/// Hồ sơ mặc định khi nâng cấp DB cũ (dữ liệu của bé lớn):
/// tên «Bé», lớp 5, bé trai — phụ huynh sửa lại trong Góc phụ huynh.
const String defaultProfileName = 'Bé';
const int defaultProfileGrade = 5;
const String defaultProfileGender = genderBoy;

/// Một hồ sơ bé.
class ChildProfile {
  const ChildProfile({
    required this.id,
    required this.name,
    required this.grade,
    required this.gender,
    this.mascot,
    required this.createdAt,
  });

  final int id;
  final String name;

  /// Lớp học: 3, 4 hoặc 5.
  final int grade;

  /// [genderBoy] hoặc [genderGirl].
  final String gender;

  /// Linh vật (để dành; app hiện chưa có cơ chế chọn linh vật riêng
  /// nên thường null — trang phục đang mặc nằm ở owned_items).
  final String? mascot;

  /// Thời điểm tạo (millisecondsSinceEpoch).
  final int createdAt;

  bool get isGirl => gender == genderGirl;

  /// Nhãn hiển thị ngắn: «Bé · Lớp 5».
  String get label => '$name · Lớp $grade';

  ChildProfile copyWith({String? name, int? grade, String? gender}) {
    return ChildProfile(
      id: id,
      name: name ?? this.name,
      grade: grade ?? this.grade,
      gender: gender ?? this.gender,
      mascot: mascot,
      createdAt: createdAt,
    );
  }

  Map<String, Object?> toMap() => {
        'id': id,
        'name': name,
        'grade': grade,
        'gender': gender,
        'mascot': mascot,
        'created_at': createdAt,
      };

  static ChildProfile fromMap(Map<String, Object?> row) {
    return ChildProfile(
      id: (row['id'] as int?) ?? 0,
      name: (row['name'] as String?)?.trim().isNotEmpty == true
          ? (row['name'] as String).trim()
          : defaultProfileName,
      grade: normalizeGrade(row['grade'] as int?),
      gender: normalizeGender(row['gender'] as String?),
      mascot: row['mascot'] as String?,
      createdAt: (row['created_at'] as int?) ?? 0,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is ChildProfile &&
      other.id == id &&
      other.name == name &&
      other.grade == grade &&
      other.gender == gender &&
      other.mascot == mascot &&
      other.createdAt == createdAt;

  @override
  int get hashCode =>
      Object.hash(id, name, grade, gender, mascot, createdAt);
}

/// Chuẩn hóa lớp về 3/4/5; giá trị lạ → lớp 5 (mặc định dữ liệu hiện có).
int normalizeGrade(int? grade) =>
    profileGrades.contains(grade) ? grade! : defaultProfileGrade;

/// Chuẩn hóa giới tính về boy/girl; giá trị lạ → boy.
String normalizeGender(String? gender) =>
    gender == genderGirl ? genderGirl : genderBoy;

/// Kiểm tra tên hồ sơ: không trống, tối đa 24 ký tự sau khi cắt
/// khoảng trắng. Trả về thông báo lỗi hoặc null nếu hợp lệ.
String? validateProfileName(String name) {
  final trimmed = name.trim();
  if (trimmed.isEmpty) return 'Hãy nhập tên của bé nhé.';
  if (trimmed.length > 24) return 'Tên hơi dài, tối đa 24 chữ nhé.';
  return null;
}

/// Tên lưu vào DB: cắt khoảng trắng thừa, trống thì dùng tên mặc định.
String sanitizeProfileName(String name) {
  final trimmed = name.trim();
  return trimmed.isEmpty ? defaultProfileName : trimmed;
}

/// Có xóa được hồ sơ không: luôn phải còn ít nhất 1 hồ sơ.
bool canDeleteProfile({required int totalProfiles}) => totalProfiles > 1;

/// Chọn hồ sơ đang dùng sau khi xóa hồ sơ [deletedId]:
/// - Xóa hồ sơ không phải đang dùng → giữ nguyên hồ sơ đang dùng.
/// - Xóa hồ sơ đang dùng → chuyển sang hồ sơ còn lại đầu tiên
///   (theo thứ tự tạo); không còn hồ sơ nào → null (không xảy ra
///   vì [canDeleteProfile] chặn xóa hồ sơ cuối cùng).
int? activeProfileAfterDelete({
  required List<ChildProfile> profiles,
  required int deletedId,
  required int activeId,
}) {
  if (deletedId != activeId) return activeId;
  for (final p in profiles) {
    if (p.id != deletedId) return p.id;
  }
  return null;
}

/// Hồ sơ đang dùng hợp lệ: nếu [savedId] không còn tồn tại thì lấy
/// hồ sơ đầu tiên; chưa có hồ sơ nào → null (cần tạo hồ sơ lần đầu).
int? resolveActiveProfileId({
  required List<ChildProfile> profiles,
  required int? savedId,
}) {
  if (profiles.isEmpty) return null;
  for (final p in profiles) {
    if (p.id == savedId) return savedId;
  }
  return profiles.first.id;
}
