import '../models/question.dart';

/// Bộ 15 câu GIẢ để anh test luồng Đảo Kho Báu v3 (27/12/2026).
/// Đề thi thật soạn sau khi xong bài luyện tập. Câu giả ghi rõ
/// [TEST], id tiền tố treasure-test- để không lẫn dữ liệu thật;
/// màn thi TEST không ghi log/xu/thành tích vào DB.
List<Question> treasureTestQuestions() {
  Question mcq(int n, String prompt, List<String> options, String answer) =>
      Question(
        id: 'treasure-test-${n.toString().padLeft(2, '0')}',
        lessonId: 'treasure-test',
        type: QuestionType.mcq,
        difficulty: 1 + (n % 3),
        prompt: '[TEST] $prompt',
        options: options,
        answerRaw: answer,
        explanation: 'Câu giả để test luồng thi, không tính thành tích.',
      );
  return [
    mcq(1, '7 + 5 = ?', ['10', '12', '13', '14'], '12'),
    mcq(2, '9 × 3 = ?', ['24', '27', '29', '32'], '27'),
    mcq(3, '45 : 5 = ?', ['7', '8', '9', '10'], '9'),
    mcq(4, 'Số nào lớn nhất?', ['98', '89', '100', '99'], '100'),
    mcq(5, '1 giờ = ? phút', ['30', '45', '60', '90'], '60'),
    mcq(6, '15 − 8 = ?', ['6', '7', '8', '9'], '7'),
    mcq(7, 'Hình vuông có mấy cạnh?', ['3', '4', '5', '6'], '4'),
    mcq(8, '6 × 6 = ?', ['30', '32', '36', '42'], '36'),
    mcq(9, '100 − 35 = ?', ['55', '60', '65', '75'], '65'),
    mcq(10, 'Số chẵn là số nào?', ['7', '9', '12', '15'], '12'),
    mcq(11, '8 + 8 + 8 = ?', ['16', '24', '32', '18'], '24'),
    mcq(12, '1 m = ? cm', ['10', '50', '100', '1000'], '100'),
    mcq(13, '72 : 8 = ?', ['8', '9', '10', '7'], '9'),
    mcq(14, 'Số liền sau 999 là?', ['998', '1000', '1001', '990'], '1000'),
    mcq(15, '5 × 4 + 2 = ?', ['20', '22', '30', '42'], '22'),
  ];
}
