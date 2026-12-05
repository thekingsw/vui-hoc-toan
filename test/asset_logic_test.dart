import 'package:flutter_test/flutter_test.dart';
import 'package:toan_lop_5/services/asset_logic.dart';

void main() {
  group('parseAssetPackManifest', () {
    test('đọc đúng manifest chuẩn', () {
      final m = parseAssetPackManifest({
        'version': 3,
        'total_size': 300,
        'files': [
          {'path': 'assets/images/a.webp', 'sha256': 'aa', 'size': 100},
          {'path': 'assets/sounds/music.ogg', 'sha256': 'bb', 'size': 200},
        ],
      });
      expect(m, isNotNull);
      expect(m!.version, 3);
      expect(m.files.length, 2);
      expect(m.files.first.path, 'assets/images/a.webp');
      expect(m.totalSize, 300);
    });

    test('thiếu total_size thì tự cộng', () {
      final m = parseAssetPackManifest({
        'version': 1,
        'files': [
          {'path': 'a', 'sha256': 'x', 'size': 5},
          {'path': 'b', 'sha256': 'y', 'size': 7},
        ],
      });
      expect(m!.totalSize, 12);
    });

    test('cấu trúc lạ → null', () {
      expect(parseAssetPackManifest(null), isNull);
      expect(parseAssetPackManifest('x'), isNull);
      expect(parseAssetPackManifest({'files': []}), isNull);
      expect(parseAssetPackManifest({'version': 1, 'files': []}), isNull);
      expect(
          parseAssetPackManifest({
            'version': 1,
            'files': [
              {'path': '', 'sha256': 'x'}
            ]
          }),
          isNull);
    });
  });

  group('planAssetDownloads', () {
    final remote = parseAssetPackManifest({
      'version': 2,
      'files': [
        {'path': 'a.webp', 'sha256': 's1', 'size': 10},
        {'path': 'b.webp', 'sha256': 's2', 'size': 20},
        {'path': 'c.webp', 'sha256': 's3', 'size': 30},
      ],
    })!;

    test('chưa có file nào → tải hết', () {
      expect(planAssetDownloads(remote, {}).length, 3);
    });

    test('file khớp sha thì bỏ qua, lệch/thiếu thì tải', () {
      final todo = planAssetDownloads(remote, {'a.webp': 's1', 'b.webp': 'cu'});
      expect(todo.map((f) => f.path), ['b.webp', 'c.webp']);
    });

    test('đủ hết → không tải gì', () {
      expect(
          planAssetDownloads(
              remote, {'a.webp': 's1', 'b.webp': 's2', 'c.webp': 's3'}),
          isEmpty);
    });
  });

  group('assetDownloadProgress', () {
    test('tính theo dung lượng, kẹp 0..1', () {
      expect(assetDownloadProgress(0, 100), 0);
      expect(assetDownloadProgress(50, 100), 0.5);
      expect(assetDownloadProgress(150, 100), 1);
      expect(assetDownloadProgress(10, 0), 1);
    });
  });

  group('assetPackReady / assetDownloadNeeded', () {
    test('ready khi có version + đủ file', () {
      expect(
          assetPackReady(
              localVersion: 1,
              expectedPaths: {'a', 'b'},
              presentPaths: {'a', 'b', 'c'}),
          isTrue);
      expect(
          assetPackReady(
              localVersion: 0, expectedPaths: {'a'}, presentPaths: {'a'}),
          isFalse);
      expect(
          assetPackReady(
              localVersion: 1, expectedPaths: {'a', 'b'}, presentPaths: {'a'}),
          isFalse);
    });

    test('cần tải khi chưa ready hoặc server mới hơn', () {
      expect(
          assetDownloadNeeded(
              localReady: false, localVersion: 0, remoteVersion: null),
          isTrue);
      expect(
          assetDownloadNeeded(
              localReady: true, localVersion: 1, remoteVersion: 2),
          isTrue);
      expect(
          assetDownloadNeeded(
              localReady: true, localVersion: 2, remoteVersion: 2),
          isFalse);
      // Mất mạng (không biết version server) + đã có gói cũ → không chặn.
      expect(
          assetDownloadNeeded(
              localReady: true, localVersion: 1, remoteVersion: null),
          isFalse);
    });
  });

  group('assetLocalPath', () {
    test('ghép đường dẫn đúng', () {
      expect(assetLocalPath('/data/asset_pack', 'assets/images/a.webp'),
          '/data/asset_pack/assets/images/a.webp');
      expect(assetLocalPath('/data/asset_pack/', 'a.webp'),
          '/data/asset_pack/a.webp');
    });

    test('đường dẫn không an toàn → null', () {
      expect(assetLocalPath('/x', ''), isNull);
      expect(assetLocalPath('/x', '/abs.webp'), isNull);
      expect(assetLocalPath('/x', '../thoat.webp'), isNull);
    });
  });

  group('formatAssetSize', () {
    test('định dạng B/KB/MB', () {
      expect(formatAssetSize(512), '512 B');
      expect(formatAssetSize(2048), '2 KB');
      expect(formatAssetSize(3 * 1048576 + 524288), '3,5 MB');
    });
  });
}
