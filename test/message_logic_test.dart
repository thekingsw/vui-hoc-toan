import 'package:flutter_test/flutter_test.dart';
import 'package:toan_lop_5/services/message_logic.dart';

void main() {
  group('parseMessages', () {
    test('đọc file đúng định dạng', () {
      final msgs = parseMessages({
        'messages': [
          {'id': 'm1', 'text': 'Ba tự hào về con!', 'coins': 20, 'not_before': '2026-11-29'},
          {'id': 'm2', 'text': 'Cố lên con nhé.'},
        ],
      });
      expect(msgs.length, 2);
      expect(msgs[0].coins, 20);
      expect(msgs[0].notBefore, '2026-11-29');
      expect(msgs[1].coins, 0);
      expect(msgs[1].notBefore, isNull);
    });

    test('mục lỗi bị bỏ riêng lẻ', () {
      final msgs = parseMessages({
        'messages': [
          {'id': '', 'text': 'thiếu id'},
          {'id': 'x' * 65, 'text': 'id quá dài'},
          {'id': 'a', 'text': ''},
          {'id': 'b', 'text': 'x' * 201},
          {'id': 'c', 'text': 'hợp lệ'},
          'không phải map',
          {'id': 'c', 'text': 'trùng id'},
        ],
      });
      expect(msgs.length, 1);
      expect(msgs.first.id, 'c');
    });

    test('xu bị cắt về 0–50', () {
      final msgs = parseMessages({
        'messages': [
          {'id': 'a', 'text': 't', 'coins': 999},
          {'id': 'b', 'text': 't', 'coins': -5},
        ],
      });
      expect(msgs[0].coins, 50);
      expect(msgs[1].coins, 0);
    });

    test('not_before sai dạng thì coi như đã đến hạn', () {
      final msgs = parseMessages({
        'messages': [
          {'id': 'a', 'text': 't', 'not_before': '29/11/2026'},
          {'id': 'b', 'text': 't', 'not_before': '2026-13-01'},
        ],
      });
      expect(msgs[0].notBefore, isNull);
      expect(msgs[1].notBefore, isNull);
    });

    test('json lạ trả về rỗng', () {
      expect(parseMessages(null), isEmpty);
      expect(parseMessages({'messages': 'x'}), isEmpty);
      expect(parseMessages([1, 2]), isEmpty);
    });
  });

  group('pickNewMessages', () {
    BottleMessage m(String id, [String? nb]) =>
        BottleMessage(id: id, text: 't', coins: 0, notBefore: nb);

    test('không phát lại thư đã có', () {
      final out = pickNewMessages(
        parsed: [m('a'), m('b')],
        existingIds: {'a'},
        receivedToday: 0,
        today: '2026-11-29',
      );
      expect(out.map((e) => e.id), ['b']);
    });

    test('thư chưa đến not_before thì chờ', () {
      final out = pickNewMessages(
        parsed: [m('a', '2026-11-30'), m('b', '2026-11-29'), m('c')],
        existingIds: {},
        receivedToday: 0,
        today: '2026-11-29',
      );
      expect(out.map((e) => e.id), ['b', 'c']);
    });

    test('trần 3 thư mới/ngày', () {
      final out = pickNewMessages(
        parsed: [m('a'), m('b'), m('c'), m('d'), m('e')],
        existingIds: {},
        receivedToday: 1,
        today: '2026-11-29',
      );
      expect(out.length, 2);
      final none = pickNewMessages(
        parsed: [m('a')],
        existingIds: {},
        receivedToday: 3,
        today: '2026-11-29',
      );
      expect(none, isEmpty);
    });
  });
}
