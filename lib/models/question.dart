// Models cho dữ liệu câu hỏi — bám schema mục 6 của SPEC.
// Loader bỏ qua mọi trường lạ (calc, verified, source...).

enum QuestionType {
  mcq,
  fillNumber,
  trueFalse,
  trueFalse3,
  match,
  order,
  dragUnit,
  columnCalc
}

QuestionType? parseQuestionType(String raw) {
  switch (raw) {
    case 'mcq':
      return QuestionType.mcq;
    case 'fill_number':
      return QuestionType.fillNumber;
    case 'true_false':
      return QuestionType.trueFalse;
    case 'true_false_3':
      return QuestionType.trueFalse3;
    case 'match':
      return QuestionType.match;
    case 'order':
      return QuestionType.order;
    case 'drag_unit':
      return QuestionType.dragUnit;
    case 'column_calc':
      return QuestionType.columnCalc;
    default:
      return null;
  }
}

/// Các loại câu app hỗ trợ (Đợt C mở thêm match/order/drag_unit/column_calc;
/// đợt mới 13/12/2026 mở thêm true_false_3 — Đ/S 3 ý, đúng cả 3 mới điểm).
const Set<QuestionType> mvpQuestionTypes = {
  QuestionType.mcq,
  QuestionType.fillNumber,
  QuestionType.trueFalse,
  QuestionType.trueFalse3,
  QuestionType.match,
  QuestionType.order,
  QuestionType.dragUnit,
  QuestionType.columnCalc,
};

/// Tên cấp độ khó thang 5 cấp (đợt mới 13/12/2026).
/// Câu cũ chỉ có cấp 1–3, câu mới gắn 1–5.
String difficultyLabel(int difficulty) {
  switch (difficulty) {
    case 1:
      return 'Nhận biết';
    case 2:
      return 'Thông hiểu';
    case 3:
      return 'Vận dụng';
    case 4:
      return 'Vận dụng cao';
    case 5:
      return 'Thử thách';
    default:
      return 'Cấp $difficulty';
  }
}

class Question {
  Question({
    required this.id,
    required this.lessonId,
    required this.type,
    required this.difficulty,
    required this.prompt,
    this.options,
    required this.answerRaw,
    this.statements,
    this.pairs,
    this.items,
    this.bank,
    this.column,
    this.unit,
    this.hint,
    this.explanation,
    this.calc,
    this.reserveOf,
    this.variantMode = 'auto',
    this.reserveId,
    this.tags = const [],
    this.figure,
  });

  final String id;
  final String lessonId;
  final QuestionType type;
  final int difficulty;
  final String prompt;
  final List<String>? options;

  /// mcq / fill_number / true_false: String. order / drag_unit: List<String>.
  /// true_false_3: List<bool> 3 phần tử (true = Đúng).
  /// match: không có answer, dùng [pairs].
  final dynamic answerRaw;

  /// true_false_3: đúng 3 ý để bé điền Đ/S từng ý.
  final List<String>? statements;

  /// match (giai đoạn 2): các cặp [trái, phải].
  final List<List<String>>? pairs;

  /// order (giai đoạn 2): các mục để sắp xếp.
  final List<String>? items;

  /// drag_unit (giai đoạn 2): ngân hàng đơn vị.
  final List<String>? bank;

  /// column_calc (Đợt C): phép tính đặt cột dọc {a, op, b}.
  final Map<String, dynamic>? column;

  final String? unit;
  final String? hint;
  final String? explanation;

  /// Biểu thức kiểm chứng (vd "Fraction(3,4)+Fraction(1,2)") — app dùng
  /// để sinh câu biến thể khi ôn lại, bé không nhìn thấy.
  final String? calc;
  final String? reserveOf;
  final String variantMode;

  /// ID nội dung dự phòng đã hiển thị. [id] vẫn là ID dùng để tính tiến độ.
  final String? reserveId;

  Question asReserveFor(Question original) => Question(
        id: original.id,
        lessonId: original.lessonId,
        type: type,
        difficulty: original.difficulty,
        prompt: prompt,
        options: options,
        answerRaw: answerRaw,
        statements: statements,
        pairs: pairs,
        items: items,
        bank: bank,
        column: column,
        unit: unit,
        hint: hint,
        explanation: explanation,
        calc: calc,
        tags: original.tags,
        figure: figure,
        reserveId: id,
      );
  final List<String> tags;

  /// Object figure (vd. {"kind": "trapezoid", "a": 24, ...}). GĐ1 chưa vẽ.
  final Map<String, dynamic>? figure;

  String? get answerText => answerRaw is String ? answerRaw as String : null;
  List<String>? get answerList =>
      answerRaw is List ? List<String>.from(answerRaw as List) : null;

  /// true_false_3: đáp án 3 ý dạng bool; null nếu dữ liệu không hợp lệ.
  List<bool>? get answerBools {
    final raw = answerRaw;
    if (raw is! List || raw.length != 3) return null;
    final out = <bool>[];
    for (final e in raw) {
      if (e is! bool) return null;
      out.add(e);
    }
    return out;
  }

  /// Đáp án đúng dạng chữ để hiện cho bé xem lại (chốt sai / màn kết quả).
  /// true_false_3 hiện theo từng ý, các loại còn lại như cũ.
  String get answerDisplay {
    if (type == QuestionType.trueFalse3) {
      final bools = answerBools;
      if (bools == null) return '';
      return [
        for (var i = 0; i < bools.length; i++)
          'Ý ${i + 1}: ${bools[i] ? 'Đúng' : 'Sai'}',
      ].join(', ');
    }
    return answerText ?? '';
  }

  factory Question.fromJson(Map<String, dynamic> json) {
    final type = parseQuestionType(json['type'] as String? ?? '');
    if (type == null) {
      throw FormatException('type không hợp lệ: ${json['type']}');
    }
    List<List<String>>? pairs;
    if (json['pairs'] is List) {
      pairs = (json['pairs'] as List)
          .map((p) => List<String>.from((p as List).map((e) => '$e')))
          .toList();
    }
    return Question(
      id: json['id'] as String? ?? '',
      lessonId: json['lesson_id'] as String? ?? '',
      type: type,
      difficulty: (json['difficulty'] as num?)?.toInt() ?? 0,
      prompt: json['prompt'] as String? ?? '',
      options: json['options'] is List
          ? List<String>.from((json['options'] as List).map((e) => '$e'))
          : null,
      answerRaw: json['answer'],
      statements: json['statements'] is List
          ? List<String>.from((json['statements'] as List).map((e) => '$e'))
          : null,
      pairs: pairs,
      items: json['items'] is List
          ? List<String>.from((json['items'] as List).map((e) => '$e'))
          : null,
      bank: json['bank'] is List
          ? List<String>.from((json['bank'] as List).map((e) => '$e'))
          : null,
      column: json['column'] is Map
          ? Map<String, dynamic>.from(json['column'] as Map)
          : null,
      unit: json['unit'] as String?,
      hint: json['hint'] as String?,
      explanation: json['explanation'] as String?,
      calc: json['calc'] as String?,
      reserveOf: json['reserve_of'] as String?,
      variantMode: json['variant_mode'] as String? ?? 'auto',
      tags: json['tags'] is List
          ? List<String>.from((json['tags'] as List).map((e) => '$e'))
          : const [],
      figure: json['figure'] is Map
          ? Map<String, dynamic>.from(json['figure'] as Map)
          : null,
    );
  }
}

class LessonCard {
  LessonCard({required this.heading, required this.body, this.example, this.figure});

  final String heading;
  final String body;
  final String? example;

  /// Object figure minh họa (vd {"kind": "triangle", "base": 8, "height": 5}).
  final Map<String, dynamic>? figure;

  factory LessonCard.fromJson(Map<String, dynamic> json) => LessonCard(
        heading: json['heading'] as String? ?? '',
        body: json['body'] as String? ?? '',
        example: json['example'] as String?,
        figure: json['figure'] is Map
            ? Map<String, dynamic>.from(json['figure'] as Map)
            : null,
      );
}

class Lesson {
  Lesson({
    required this.lessonId,
    required this.kind,
    required this.title,
    this.cards = const [],
  });

  final String lessonId;

  /// 'lesson' hoặc 'boss'. Boss không có cards.
  final String kind;
  final String title;
  final List<LessonCard> cards;

  bool get isBoss => kind == 'boss';

  factory Lesson.fromJson(Map<String, dynamic> json) => Lesson(
        lessonId: json['lesson_id'] as String? ?? '',
        kind: json['kind'] as String? ?? 'lesson',
        title: json['title'] as String? ?? '',
        cards: json['cards'] is List
            ? (json['cards'] as List)
                .map((c) =>
                    LessonCard.fromJson(Map<String, dynamic>.from(c as Map)))
                .toList()
            : const [],
      );
}

class IslandData {
  IslandData({
    required this.islandId,
    required this.title,
    required this.order,
    required this.lessons,
    required List<Question> questions,
    this.grade = 5,
  })  : questions = questions.where((q) => q.reserveOf == null).toList(),
        reserveQuestions = questions.where((q) => q.reserveOf != null).toList();

  final String islandId;
  final String title;
  final int order;

  /// Lớp của đảo (Đợt 4 bước 2); dữ liệu cũ không có trường này → 5.
  final int grade;
  final List<Lesson> lessons;
  final List<Question> questions;
  final List<Question> reserveQuestions;

  List<Lesson> get lessonsOnly => lessons.where((l) => !l.isBoss).toList();
  Lesson? get bossLesson {
    for (final l in lessons) {
      if (l.isBoss) return l;
    }
    return null;
  }

  List<Question> questionsForLesson(String lessonId) =>
      questions.where((q) => q.lessonId == lessonId).toList();

  List<Question> get bossQuestions {
    final boss = bossLesson;
    if (boss == null) return const [];
    return questionsForLesson(boss.lessonId);
  }

  factory IslandData.fromJson(Map<String, dynamic> json) => IslandData(
        islandId: json['island_id'] as String? ?? '',
        title: json['title'] as String? ?? '',
        order: (json['order'] as num?)?.toInt() ?? 0,
        grade: json['grade'] is num ? (json['grade'] as num).toInt() : 5,
        lessons: json['lessons'] is List
            ? (json['lessons'] as List)
                .map((l) =>
                    Lesson.fromJson(Map<String, dynamic>.from(l as Map)))
                .toList()
            : const [],
        questions: json['questions'] is List
            ? (json['questions'] as List)
                .map((q) =>
                    Question.fromJson(Map<String, dynamic>.from(q as Map)))
                .toList()
            : const [],
      );
}
