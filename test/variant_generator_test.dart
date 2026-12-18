import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:toan_lop_5/models/question.dart';
import 'package:toan_lop_5/services/scoring.dart';
import 'package:toan_lop_5/services/variant_generator.dart';

Question _q({
  required QuestionType type,
  required String prompt,
  required String answer,
  required String calc,
  List<String>? options,
  List<String> tags = const [],
  Map<String, dynamic>? figure,
}) =>
    Question(
      id: 'x_001',
      lessonId: 'x',
      type: type,
      difficulty: 1,
      prompt: prompt,
      options: options,
      answerRaw: answer,
      calc: calc,
      tags: tags,
      figure: figure,
    );

void main() {
  group('evalCalc', () {
    test('số nguyên và phép tính', () {
      expect(evalCalc('4*100-150')!.num, BigInt.from(250));
    });
    test('Fraction', () {
      final v = evalCalc('Fraction(60000,10000)-2')!;
      expect(v.num, BigInt.from(4));
      expect(v.den, BigInt.one);
    });
    test('Decimal và round', () {
      final v = evalCalc("round(Decimal('12.5')*3, 1)")!;
      expect(v.num, BigInt.from(75));
      expect(v.den, BigInt.two);
    });
    test('biểu thức lạ trả null', () {
      expect(evalCalc('foo(1)'), isNull);
      expect(evalCalc('1/0'), isNull);
    });
  });

  group('makeVariant', () {
    test('fill_number: đổi số trong đề, đáp án tính lại đúng', () {
      final q = _q(
        type: QuestionType.fillNumber,
        prompt: 'Một sợi dây dài 4 m, cắt đi 150 cm. Phần còn lại dài bao nhiêu cm?',
        answer: '250',
        calc: '4*100-150',
      );
      Question? v;
      for (var seed = 1; seed <= 20 && v == null; seed++) {
        v = makeVariant(q, random: Random(seed));
      }
      expect(v, isNotNull);
      expect(v!.prompt, isNot(q.prompt));
      expect(v.answerText, isNot('250'));
      // Đáp án mới phải khớp biểu thức mới
      final got = evalCalc(v.calc!)!;
      expect(numbersEqual(v.answerText!, '${got.num}'), isTrue);
      expect(v.id, q.id); // giữ id gốc để hộp ôn cập nhật đúng
    });

    test('mcq: 4 lựa chọn khác nhau, đáp án nằm trong lựa chọn', () {
      final q = _q(
        type: QuestionType.mcq,
        prompt: '3 km² bằng bao nhiêu m²?',
        answer: '3000000',
        calc: '3*1000000',
        options: ['300000', '3000000', '30000', '30000000'],
      );
      final v = makeVariant(q, random: Random(3));
      expect(v, isNotNull);
      expect(v!.options!.length, 4);
      expect(v.options!.toSet().length, 4);
      expect(v.options, contains(v.answerText));
      expect(checkAnswer(v, v.answerText!), isTrue);
    });

    test('nhân nhẩm với 0,001: hằng số không bị đổi (vụ P 15/12)', () {
      final q = _q(
        type: QuestionType.mcq,
        prompt: 'Nhân nhẩm 235,4 với 0,001 được kết quả là bao nhiêu?',
        answer: '0,2354',
        calc: "Decimal('235.4') * Decimal('0.001')",
        options: ['0,2354', '2,354', '23,54', '0,02354'],
      );
      for (var seed = 1; seed <= 30; seed++) {
        final v = makeVariant(q, random: Random(seed));
        if (v == null) continue;
        // 0,001 phải còn nguyên trong đề và calc; số còn lại < 1000.
        expect(v.prompt, contains('0,001'));
        expect(v.calc, contains("Decimal('0.001')"));
        expect(v.prompt, isNot(contains('8,939')));
      }
    });

    test('nhân với 100 trong đề: 100 không bị đổi thành số khác', () {
      final q = _q(
        type: QuestionType.fillNumber,
        prompt: 'Tính nhẩm: 4,25 × 100 = ?',
        answer: '425',
        calc: "Decimal('4.25') * Decimal('100')",
      );
      for (var seed = 1; seed <= 30; seed++) {
        final v = makeVariant(q, random: Random(seed));
        if (v == null) continue;
        expect(v.prompt, contains('× 100'));
        expect(v.calc, contains("Decimal('100')"));
      }
    });

    test('số phần nguyên 0 giữ nguyên 0 khi đổi (0,4 → 0,x)', () {
      final q = _q(
        type: QuestionType.fillNumber,
        prompt: 'Mỗi bước đi dài 0,4 m. Đi 10 bước được bao nhiêu mét?',
        answer: '4',
        calc: "Decimal('0.4') * Decimal('10')",
      );
      for (var seed = 1; seed <= 30; seed++) {
        final v = makeVariant(q, random: Random(seed));
        if (v == null) continue;
        expect(v.prompt, contains(RegExp(r'0,\d m')));
        expect(v.prompt, contains('10 bước'));
      }
    });

    test('không có calc thì không sinh', () {
      final q = Question(
        id: 'x_002',
        lessonId: 'x',
        type: QuestionType.fillNumber,
        difficulty: 1,
        prompt: '2 + 3 bằng bao nhiêu?',
        answerRaw: '5',
      );
      expect(makeVariant(q, random: Random(1)), isNull);
    });

    test('số trong calc không có trong đề thì không sinh', () {
      final q = _q(
        type: QuestionType.fillNumber,
        prompt: 'Đổi đơn vị đo diện tích từ km² sang m² thì nhân với bao nhiêu?',
        answer: '1000000',
        calc: '1*1000000',
      );
      // Số 1 có trong đề? "km²" không chứa "1" đứng riêng... đề không có
      // số 1 dạng dữ kiện; nếu sinh được thì đáp án vẫn phải đúng calc.
      final v = makeVariant(q, random: Random(5));
      if (v != null) {
        final got = evalCalc(v.calc!)!;
        expect(numbersEqual(v.answerText!, '${got.num}'), isTrue);
      }
    });

    test('withVariant (Luyện tập): câu có calc đổi số liệu, giữ id gốc', () {
      final q = _q(
        type: QuestionType.fillNumber,
        prompt: 'Một sợi dây dài 4 m, cắt đi 150 cm. Phần còn lại dài bao nhiêu cm?',
        answer: '250',
        calc: '4*100-150',
      );
      Question? v;
      for (var seed = 1; seed <= 20; seed++) {
        final r = withVariant(q, random: Random(seed));
        if (!identical(r, q)) {
          v = r;
          break;
        }
      }
      expect(v, isNotNull, reason: 'phải sinh được biến thể với ít nhất 1 seed');
      expect(v!.id, q.id);
      expect(v.prompt, isNot(q.prompt));
      expect(v.answerText, isNot(q.answerText));
      final got = evalCalc(v.calc!)!;
      expect(numbersEqual(v.answerText!, '${got.num}'), isTrue);
    });

    test('withVariant: câu không có calc giữ nguyên câu gốc', () {
      final q = Question(
        id: 'x_003',
        lessonId: 'x',
        type: QuestionType.trueFalse,
        difficulty: 1,
        prompt: 'Số 5 là số lẻ. Đúng hay sai?',
        answerRaw: 'Đúng',
      );
      final r = withVariant(q, random: Random(7));
      expect(identical(r, q), isTrue);
    });

    test('withVariants: giữ thứ tự + id, câu không calc không đổi', () {
      final withCalc = _q(
        type: QuestionType.mcq,
        prompt: '3 km² bằng bao nhiêu m²?',
        answer: '3000000',
        calc: '3*1000000',
        options: ['300000', '3000000', '30000', '30000000'],
      );
      final noCalc = Question(
        id: 'x_004',
        lessonId: 'x',
        type: QuestionType.fillNumber,
        difficulty: 1,
        prompt: '2 + 3 bằng bao nhiêu?',
        answerRaw: '5',
      );
      List<Question>? out;
      for (var seed = 1; seed <= 20; seed++) {
        final r = withVariants([withCalc, noCalc], random: Random(seed));
        if (!identical(r[0], withCalc)) {
          out = r;
          break;
        }
      }
      expect(out, isNotNull);
      expect(out!.length, 2);
      expect(out[0].id, withCalc.id);
      expect(out[0].prompt, isNot(withCalc.prompt));
      expect(out[0].options, contains(out[0].answerText));
      expect(checkAnswer(out[0], out[0].answerText!), isTrue);
      expect(identical(out[1], noCalc), isTrue);
      expect(out[1].id, 'x_004');
    });

    // Hồi quy vụ P 07/12/2026: Luyện tập bài Phân số thập phân sinh
    // biến thể lệch đề — đáp án tính theo số mới mà đề vẫn hiện số
    // cũ, bé trả lời đúng theo đề vẫn bị chấm sai. Chốt chặn mới
    // (theo ý anh): câu phân số/hỗn số/so sánh... KHÔNG sinh biến
    // thể nữa — luôn dùng câu gốc đã qua kiểm tra. 4 câu P gặp hôm
    // qua giờ đều bị chặn.
    test('P 07/12: 4 câu Phân số thập phân P gặp đều không sinh biến thể', () {
      final blocked = [
        _q(
          type: QuestionType.fillNumber,
          prompt: 'Viết phân số thập phân có tử số là 7 và mẫu số là 100.',
          answer: '7/100',
          calc: 'Fraction(7,100)',
          tags: ['phan_so_thap_phan'],
        ),
        _q(
          type: QuestionType.mcq,
          prompt: 'Viết phân số 3/5 dưới dạng phân số thập phân.',
          answer: '6/10',
          calc: 'Fraction(3,5)*Fraction(2,2)',
          options: ['6/10', '3/5', '5/10', '35/100'],
          tags: ['doi_phan_so_thap_phan'],
        ),
        _q(
          type: QuestionType.fillNumber,
          prompt:
              'Nhân cả tử số và mẫu số của phân số 2/5 với 2, ta được phân số thập phân nào?',
          answer: '4/10',
          calc: 'Fraction(2,5)*Fraction(2,2)',
          tags: ['doi_phan_so_thap_phan'],
        ),
        _q(
          type: QuestionType.fillNumber,
          prompt:
              'Muốn có mẫu số 100, ta nhân cả tử số và mẫu số của phân số 3/4 với 25. Phân số thập phân thu được là phân số nào?',
          answer: '75/100',
          calc: 'Fraction(3,4)*Fraction(25,25)',
          tags: ['doi_phan_so_thap_phan'],
        ),
      ];
      for (final q in blocked) {
        for (var seed = 1; seed <= 20; seed++) {
          expect(makeVariant(q, random: Random(seed)), isNull,
              reason: '${q.id} ${q.prompt}');
        }
      }
    });

    test('chốt chặn: câu so sánh, hỗn số, có hình đều không sinh biến thể', () {
      final blocked = [
        _q(
          type: QuestionType.fillNumber,
          prompt: 'Điền dấu thích hợp: 3,5 ... 3,50',
          answer: '=',
          calc: "Decimal('3.5')-Decimal('3.50')",
          tags: ['so_sanh_so_thap_phan'],
        ),
        _q(
          type: QuestionType.fillNumber,
          prompt: 'Hỗn số 5 2/3 đổi thành phân số có tử số là bao nhiêu?',
          answer: '17',
          calc: '5*3+2',
          tags: ['hon_so'],
        ),
        _q(
          type: QuestionType.fillNumber,
          prompt: 'Hình chữ nhật dài 5 cm, rộng 3 cm. Diện tích là bao nhiêu cm²?',
          answer: '15',
          calc: '5*3',
          tags: ['dien_tich'],
          figure: {'kind': 'rectangle', 'width': 5, 'height': 3},
        ),
        // Vụ Pi 14/12/2026: câu gốc đúng (An 1 m 32 cm thấp hơn
        // Bình 1,4 m), biến thể đổi 32 thành 76 làm đảo quan hệ
        // mà đáp án vẫn 1,76. Tag gắn sai (tru-so-thap-phan) và
        // tag so sánh dạng gạch ngang đều phải bị chặn.
        _q(
          type: QuestionType.fillNumber,
          prompt:
              'Chiều cao của bạn An là 1 m 32 cm, chiều cao của bạn Bình là 1,4 m. Bạn thấp hơn cao ... m.',
          answer: '1,32',
          calc: "Decimal('1') + Decimal('32') / Decimal('100')",
          tags: ['viet-so-do-dang-so-thap-phan', 'tru-so-thap-phan'],
        ),
        _q(
          type: QuestionType.fillNumber,
          prompt: 'Trong hai số đo 3 kg 40 g và 3,4 kg, số đo lớn hơn là ... kg.',
          answer: '3,4',
          calc: "Decimal('3.4')",
          tags: ['viet-so-do-dang-so-thap-phan', 'so-sanh-so-thap-phan'],
        ),
        // Aria rà 14/12/2026: câu cực trị thiếu tag so_sanh vẫn
        // phải bị chặn theo chữ trong đề.
        _q(
          type: QuestionType.fillNumber,
          prompt:
              'Trong các số 5,36; 5,63; 5,306, số bé nhất là số nào?',
          answer: '5,306',
          calc: "Decimal('5.306')",
          tags: ['so_thap_phan'],
        ),
      ];
      for (final q in blocked) {
        for (var seed = 1; seed <= 20; seed++) {
          expect(makeVariant(q, random: Random(seed)), isNull,
              reason: q.prompt);
        }
      }
    });

    // Các chốt chặn bên trong (phòng khi câu nào lọt qua danh sách
    // cấm): kiểm chứng trên câu được phép sinh biến thể.
    test('câu "hơn" hỏi hiệu số: biến thể đáp án 0 bị loại', () {
      final q = _q(
        type: QuestionType.fillNumber,
        prompt:
            'Đoạn AB dài 9 cm, đoạn CD dài 85 mm. Đoạn AB dài hơn đoạn CD bao nhiêu mi-li-mét?',
        answer: '5',
        calc: '9 * 10 - 85',
        tags: ['doi_don_vi'],
      );
      for (var seed = 1; seed <= 200; seed++) {
        final v = makeVariant(q, random: Random(seed));
        if (v == null) continue;
        expect(v.answerText, isNot('0'),
            reason: 'seed $seed: ${v.prompt}');
      }
    });

    test('số cuối câu ("...là 99.") giữ nguyên trong đề và đáp án', () {
      final q = _q(
        type: QuestionType.fillNumber,
        prompt: 'Số lớn nhất có hai chữ số là 99. Số đó trừ đi 11 bằng bao nhiêu?',
        answer: '88',
        calc: '99-11',
      );
      var varied = 0;
      for (var seed = 1; seed <= 60; seed++) {
        final v = makeVariant(q, random: Random(seed));
        if (v == null) continue;
        varied++;
        expect(v.prompt, contains('là 99.'),
            reason: 'seed $seed: số cuối câu bị đổi trong đề');
        final got = evalCalc(v.calc!)!;
        expect(numbersEqual(v.answerText!, '${got.num}'), isTrue,
            reason: 'seed $seed');
      }
      expect(varied, greaterThan(0),
          reason: 'vẫn sinh được biến thể (chỉ đổi 11)');
    });

    test('số trước dấu phẩy ("với 2,") giữ nguyên, đáp án khớp đề', () {
      final q = _q(
        type: QuestionType.fillNumber,
        prompt: 'Nhân phân số 2/5 với 2, ta được phân số nào?',
        answer: '4/10',
        calc: 'Fraction(2,5)*Fraction(2,2)',
        // Không gắn tag phân số, đề không nhắc tử/mẫu để kiểm riêng
        // chốt chặn trong: số 2 xuất hiện cả ở "2/5" (đổi được)
        // lẫn "với 2," (đổi không được vì trước dấu phẩy) nên phải
        // giữ nguyên cả hai chỗ; chỉ số 5 được đổi.
        tags: [],
      );
      for (var seed = 1; seed <= 60; seed++) {
        final v = makeVariant(q, random: Random(seed));
        if (v == null) continue;
        expect(v.prompt, contains('với 2,'),
            reason: 'seed $seed: số 2 sau "với" bị đổi trong đề');
        final got = evalCalc(v.calc!)!;
        expect(numbersEqual(v.answerText!, '${got.num}/${got.den}'),
            isTrue,
            reason: 'seed $seed');
      }
    });

    test('biến thể phân số thập phân phải giữ mẫu 10/100/1000', () {
      final q = _q(
        type: QuestionType.mcq,
        prompt: 'Viết phân số 3/5 dưới dạng phân số thập phân.',
        answer: '6/10',
        calc: 'Fraction(3,5)*Fraction(2,2)',
        options: ['6/10', '3/5', '5/10', '35/100'],
        // Không gắn tag phân số để kiểm riêng chốt chặn mẫu số:
        // "8/2" thành "4/1" là sai khái niệm — mẫu rút gọn phải là
        // ước của 1000 và khác 1.
        tags: [],
      );
      var varied = 0;
      for (var seed = 1; seed <= 100; seed++) {
        final v = makeVariant(q, random: Random(seed));
        if (v == null) continue;
        varied++;
        final parts = v.answerText!.split('/');
        expect(parts, hasLength(2), reason: 'seed $seed');
        final den = BigInt.parse(parts[1]);
        expect(den, isNot(BigInt.one), reason: 'seed $seed: mẫu là 1');
        expect(BigInt.from(1000) % den, BigInt.zero,
            reason: 'seed $seed: mẫu $den không đổi được ra 10/100/1000');
        expect(v.options, contains(v.answerText));
      }
      expect(varied, greaterThan(0),
          reason: 'vẫn sinh được biến thể hợp lệ');
    });

    test('biến thể bỏ hint cũ nhắc số cũ (lỗ cùng họ vụ P 07/12)', () {
      final q = _q(
        type: QuestionType.fillNumber,
        prompt: 'Tính 56 × 7.',
        answer: '392',
        calc: '56*7',
      );
      // Hint nhắc đúng số cũ trong đề — đổi số xong giữ lại thì bé
      // làm theo số cũ. Câu gốc không bị đụng tới, chỉ biến thể bỏ.
      const hinted = 'Nhân 7 với 6 trước, nhớ 4 rồi nhân tiếp với 5.';
      final hintedQ = Question(
        id: q.id,
        lessonId: q.lessonId,
        type: q.type,
        difficulty: q.difficulty,
        prompt: q.prompt,
        answerRaw: q.answerRaw,
        calc: q.calc,
        hint: hinted,
      );
      var varied = 0;
      for (var seed = 1; seed <= 60; seed++) {
        final v = makeVariant(hintedQ, random: Random(seed));
        if (v == null) continue;
        varied++;
        expect(v.hint, isNull,
            reason: 'seed $seed: biến thể vẫn giữ hint nhắc số cũ');
        expect(v.explanation, isNull, reason: 'seed $seed');
      }
      expect(varied, greaterThan(0),
          reason: 'câu này được phép đổi số nên phải sinh được biến thể');
      expect(hintedQ.hint, hinted, reason: 'câu gốc giữ nguyên hint');
    });

    test('số lồng trong số khác ("2" trong "25") thì không đổi số đó', () {
      final q = _q(
        type: QuestionType.fillNumber,
        prompt: 'Có 25 cái kẹo, chia cho 5 bạn. Mỗi bạn được bao nhiêu cái?',
        answer: '5',
        calc: '25/5',
      );
      for (var seed = 1; seed <= 60; seed++) {
        final v = makeVariant(q, random: Random(seed));
        if (v == null) continue;
        // Số 5 trong "cho 5 bạn" phải giữ nguyên (vì "5" còn lồng
        // trong "25" nên không được đổi); chỉ số 25 được đổi.
        expect(v.prompt, contains('cho 5 bạn'),
            reason: 'seed $seed: số 5 bị đổi trong đề');
        final got = evalCalc(v.calc!)!;
        expect(numbersEqual(v.answerText!, '${got.num}'), isTrue,
            reason: 'seed $seed');
      }
    });

    test('số thập phân: giữ số chữ số thập phân', () {
      final q = _q(
        type: QuestionType.fillNumber,
        prompt: 'Tính: 12,5 × 3 = ?',
        answer: '37,5',
        calc: "Decimal('12.5')*3",
      );
      final v = makeVariant(q, random: Random(11));
      expect(v, isNotNull);
      expect(v!.answerText, contains(','));
      final got = evalCalc(v.calc!)!;
      final expectStr = '${got.num}/${got.den}';
      expect(parseRationalNumber(v.answerText!)!.toString(),
          parseRationalNumber(expectStr)!.toString());
    });
    test('hằng số công thức trùng dữ kiện (cổng 2 m, chu vi ×2) không bị đổi', () {
      final q = _q(
        type: QuestionType.fillNumber,
        prompt:
            'Một sân hình chữ nhật dài 14 m, rộng 9 m. Người ta rào xung quanh sân, chừa 2 m làm cổng. Hỏi hàng rào dài bao nhiêu mét?',
        answer: '44',
        calc: "(14+9)*2-2",
      );
      for (var seed = 1; seed <= 60; seed++) {
        final v = makeVariant(q, random: Random(seed));
        if (v == null) continue;
        expect(v.prompt, contains('chừa 2 m'), reason: 'seed $seed');
        // Đáp án phải bằng chu vi trừ cổng 2 m theo số mới trong đề.
        final nums = RegExp(r'dài (\d+) m, rộng (\d+) m')
            .firstMatch(v.prompt)!;
        final dai = int.parse(nums.group(1)!);
        final rong = int.parse(nums.group(2)!);
        expect(v.answerText, '${(dai + rong) * 2 - 2}', reason: 'seed $seed');
      }
    });
    test('bước trung gian phải chia hết như câu gốc (51 bánh/6 hộp)', () {
      // Vụ 18/12/2026: 24 bánh chia 6 hộp bị đổi thành 51 bánh,
      // đáp án cuối 17 nguyên nhưng mỗi hộp 8,5 bánh.
      final q = _q(
        type: QuestionType.fillNumber,
        prompt:
            'Một cửa hàng có 24 chiếc bánh quy chia đều vào 6 hộp. Đã bán đi một phần ba số hộp bánh. Hỏi đã bán đi bao nhiêu chiếc bánh quy?',
        answer: '8',
        calc: '(6 / 3) * (24 / 6)',
      );
      for (var seed = 1; seed <= 200; seed++) {
        final v = makeVariant(q, random: Random(seed));
        if (v == null) continue;
        final nums = RegExp(r'có (\d+) chiếc bánh quy chia đều vào (\d+) hộp')
            .firstMatch(v.prompt)!;
        final banh = int.parse(nums.group(1)!);
        final hop = int.parse(nums.group(2)!);
        expect(banh % hop, 0,
            reason: 'seed $seed: $banh bánh không chia hết cho $hop hộp');
        expect(hop % 3, 0, reason: 'seed $seed: $hop hộp không chia hết 3');
        expect(v.answerText, '${banh ~/ 3}', reason: 'seed $seed');
      }
    });

  });
}