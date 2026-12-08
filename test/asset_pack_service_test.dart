// Test AssetPackService cho sửa lỗi mở app chậm (2.0.3):
// - Gói local đủ dùng + server treo/lỗi → prepareForSplash vẫn trả
//   true ngay (splash vào Home không chờ mạng), kiểm tra bản mới
//   chạy nền và im lặng khi lỗi.
// - fetchRemoteManifest có timeout, server không trả lời thì trả
//   null thay vì treo tới timeout TCP.
// - Chưa có gói dùng được → prepareForSplash false (ở lại màn tải),
//   ensureAssets lỗi mạng thì ready=false.
// - Có gói mới + mạng tốt → updateInBackground tải nền, cập nhật
//   version + cache; cùng version thì không tải file nào.
// Client giả (MockClient), không mạng thật, không đường dẫn cứng.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:path/path.dart' as p;
import 'package:toan_lop_5/services/asset_pack_service.dart';
import 'package:toan_lop_5/services/database_service.dart';

class _FakeDb implements AppDatabase {
  _FakeDb(this.version);

  int version;

  @override
  Future<int> assetPackVersion() async => version;

  @override
  Future<void> saveAssetPackVersion(int v) async => version = v;

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      super.noSuchMethod(invocation);
}

String _sha(List<int> bytes) => sha256.convert(bytes).toString();

Map<String, dynamic> _manifestJson(int version, Map<String, List<int>> files) {
  return {
    'version': version,
    'files': [
      for (final e in files.entries)
        {'path': e.key, 'sha256': _sha(e.value), 'size': e.value.length},
    ],
    'total_size': files.values.fold<int>(0, (s, b) => s + b.length),
  };
}

/// Ghi gói asset local (manifest + file) vào [base]/asset_pack như
/// ensureAssets đã tải xong trước đó.
Future<void> _writeLocalPack(
  Directory base,
  int version,
  Map<String, List<int>> files,
) async {
  final root = Directory(p.join(base.path, 'asset_pack'));
  await root.create(recursive: true);
  await File(p.join(root.path, 'assets_manifest.json'))
      .writeAsString(jsonEncode(_manifestJson(version, files)));
  for (final e in files.entries) {
    final f = File(p.join(root.path, e.key));
    await f.parent.create(recursive: true);
    await f.writeAsBytes(e.value);
  }
}

void main() {
  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('asset_pack_svc_test');
  });

  tearDown(() async {
    AssetPackCache.debugClear();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  const fileA = 'assets/images/a.webp';
  const fileB = 'assets/images/b.webp';

  test('fetchRemoteManifest: server treo thì timeout trả null', () async {
    final service = AssetPackService(
      _FakeDb(1),
      rootOverride: tempDir,
      client: MockClient((_) => Completer<http.Response>().future),
      manifestTimeout: const Duration(milliseconds: 200),
    );
    final sw = Stopwatch()..start();
    final remote = await service.fetchRemoteManifest();
    sw.stop();
    expect(remote, isNull);
    expect(sw.elapsed, lessThan(const Duration(seconds: 2)));
  });

  test('fetchRemoteManifest: lỗi mạng trả null', () async {
    final service = AssetPackService(
      _FakeDb(1),
      rootOverride: tempDir,
      client: MockClient((_) async => throw const SocketException('offline')),
    );
    expect(await service.fetchRemoteManifest(), isNull);
  });

  test(
      'prepareForSplash: gói local đủ dùng + server treo vẫn vào Home '
      'ngay, kiểm tra bản mới chạy nền', () async {
    await _writeLocalPack(tempDir, 4, {fileA: [1, 2, 3]});
    final db = _FakeDb(4);
    final hanging = Completer<http.Response>();
    var calls = 0;
    final service = AssetPackService(
      db,
      rootOverride: tempDir,
      client: MockClient((_) {
        calls++;
        return hanging.future;
      }),
      // Timeout dài: nếu splash chờ manifest thì test này treo 5 giây.
      manifestTimeout: const Duration(seconds: 5),
    );

    final ready = await service
        .prepareForSplash()
        .timeout(const Duration(seconds: 2));
    expect(ready, isTrue);
    // Cache file local đã nạp để Home vẽ được ngay.
    expect(AssetPackCache.fileFor(fileA), isNotNull);

    // Việc kiểm tra bản mới đã bắt đầu ở nền nhưng chưa xong —
    // prepareForSplash không chờ nó.
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(calls, greaterThanOrEqualTo(1));
    expect(hanging.isCompleted, isFalse);

    // Server trả lỗi: nền im lặng, giữ nguyên gói cũ.
    hanging.complete(http.Response('loi', 500));
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(db.version, 4);
  });

  test('prepareForSplash: chưa có gói thì false, không gọi mạng', () async {
    var calls = 0;
    final service = AssetPackService(
      _FakeDb(0),
      rootOverride: tempDir,
      client: MockClient((_) async {
        calls++;
        return http.Response('{}', 200);
      }),
    );
    expect(await service.prepareForSplash(), isFalse);
    expect(calls, 0);
  });

  test('chưa có gói + tải lỗi: ensureAssets ready=false (ở lại màn tải)',
      () async {
    final service = AssetPackService(
      _FakeDb(0),
      rootOverride: tempDir,
      client: MockClient((_) async => throw const SocketException('offline')),
    );
    final result = await service.ensureAssets();
    expect(result.ready, isFalse);
    expect(result.errors, isNotEmpty);
  });

  test('localReady: thiếu file thì false, đủ file thì true', () async {
    await _writeLocalPack(tempDir, 4, {fileA: [1], fileB: [2]});
    final service = AssetPackService(_FakeDb(4), rootOverride: tempDir);
    expect(await service.localReady(), isTrue);

    await File(p.join(tempDir.path, 'asset_pack', fileB)).delete();
    expect(await service.localReady(), isFalse);
  });

  test('updateInBackground: có gói mới thì tải nền + cập nhật version/cache',
      () async {
    await _writeLocalPack(tempDir, 4, {fileA: [1, 1, 1]});
    final db = _FakeDb(4);
    final remoteFiles = <String, List<int>>{
      fileA: [9, 9, 9],
      fileB: [7, 7],
    };
    final service = AssetPackService(
      db,
      rootOverride: tempDir,
      client: MockClient((request) async {
        final path = request.url.path;
        if (path.endsWith('assets_manifest.json')) {
          return http.Response(
              jsonEncode(_manifestJson(5, remoteFiles)), 200);
        }
        for (final e in remoteFiles.entries) {
          if (path.endsWith(e.key)) return http.Response.bytes(e.value, 200);
        }
        return http.Response('not found', 404);
      }),
    );

    await service.updateInBackground();

    expect(db.version, 5);
    final aOnDisk =
        await File(p.join(tempDir.path, 'asset_pack', fileA)).readAsBytes();
    expect(aOnDisk, [9, 9, 9]);
    expect(AssetPackCache.fileFor(fileB), isNotNull);
    expect(await service.localReady(), isTrue);
  });

  test('updateInBackground: cùng version thì không tải file nào', () async {
    await _writeLocalPack(tempDir, 4, {fileA: [1]});
    final db = _FakeDb(4);
    var fileCalls = 0;
    final service = AssetPackService(
      db,
      rootOverride: tempDir,
      client: MockClient((request) async {
        if (request.url.path.endsWith('assets_manifest.json')) {
          return http.Response(
              jsonEncode(_manifestJson(4, {fileA: [1]})), 200);
        }
        fileCalls++;
        return http.Response.bytes([1], 200);
      }),
    );

    await service.updateInBackground();

    expect(fileCalls, 0);
    expect(db.version, 4);
  });
}
