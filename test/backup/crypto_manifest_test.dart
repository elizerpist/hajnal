import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/backup/application/backup_ports.dart';
import 'package:hajnal/features/backup/data/backup_archive.dart';
import 'package:sodium/sodium_sumo.dart';

void main() {
  late Directory root;
  final archive = SodiumBackupArchive();
  final key = Uint8List.fromList(List.generate(32, (i) => i));
  setUp(() async {
    root = await Directory.systemTemp.createTemp('hajnal-manifest-');
  });
  tearDown(() async {
    await root.delete(recursive: true);
  });

  Map<String, Object> manifest() => {
    'version': 1,
    'createdAt': '2026-12-17T00:00:00.000Z',
    'schemaVersion': 25,
    'counts': <String, int>{},
    'totalBytes': 2,
    'portable': false,
    'files': [
      {
        'path': 'hajnal.sqlite',
        'size': 2,
        'sha256':
            '7bdc25d1694ef984782a16f6f1710c1c6bc83ba7a131b515baf532bea021d011',
      },
    ],
  };

  Future<String> makePackage(
    Map<String, Object> data, {
    int? declaredSize,
    bool mismatchHeader = false,
    List<int> content = const [100, 98],
  }) async {
    final header = Uint8List(48)..setRange(0, 8, ascii.encode('HAJNALB1'));
    final view = ByteData.sublistView(header)
      ..setUint16(8, 1)
      ..setUint32(24, 65536);
    view.setUint8(10, 2);
    final inner = Uint8List.fromList(header);
    if (mismatchHeader) inner[28] ^= 1;
    final json = utf8.encode(jsonEncode(data));
    final length = ByteData(4)..setUint32(0, declaredSize ?? json.length);
    final sodium = await SodiumSumoInit.init();
    final secret = SecureKey.fromList(sodium, key);
    final file = File('${root.path}/bad.hajnalbak');
    final writer = await file.open(mode: FileMode.write);
    try {
      await writer.writeFrom(header);
      await for (final bytes in sodium.crypto.secretStream.pushChunked(
        messageStream: Stream.fromIterable([
          inner,
          length.buffer.asUint8List(),
          json,
          content,
        ]),
        key: secret,
        chunkSize: 65536,
      )) {
        await writer.writeFrom(bytes);
      }
    } finally {
      await writer.close();
      secret.dispose();
    }
    return file.path;
  }

  Future<void> rejects(
    Map<String, Object> data, {
    int? declaredSize,
    bool mismatchHeader = false,
    List<int> content = const [100, 98],
  }) async {
    final path = await makePackage(
      data,
      declaredSize: declaredSize,
      mismatchHeader: mismatchHeader,
      content: content,
    );
    await expectLater(
      archive.decrypt(path, '${root.path}/target', key: key),
      throwsA(isA<BackupProblem>()),
    );
    expect(await Directory('${root.path}/target').exists(), isFalse);
    expect(
      (await root.list().toList()).where((e) => e.path.contains('.backup-')),
      isEmpty,
    );
  }

  test('synthetic package builder has a valid authenticated control', () async {
    final path = await makePackage(manifest());
    final result = await archive.decrypt(path, '${root.path}/target', key: key);
    expect(
      await File('${result.directory}/hajnal.sqlite').readAsString(),
      'db',
    );
  });

  test(
    'authenticated malicious manifest is bounded and fails before extraction publication',
    () async {
      await rejects(manifest(), declaredSize: 2 * 1024 * 1024 + 1);
      await rejects(manifest(), mismatchHeader: true);
      for (final path in [
        '../escape',
        '/absolute',
        'voice/../../escape',
        'hajnal.sqlite\n',
        'unknown',
      ]) {
        final data = manifest();
        (data['files'] as List)[0]['path'] = path;
        await rejects(data);
      }
      final duplicate = manifest();
      (duplicate['files'] as List).add((duplicate['files'] as List).first);
      await rejects(duplicate);
      final count = manifest()
        ..['files'] = List.filled(10001, (manifest()['files'] as List).first);
      await rejects(count);
      final oversize = manifest();
      (oversize['files'] as List)[0]['size'] = 1024 * 1024 * 1024 + 1;
      await rejects(oversize);
      final total = manifest()..['totalBytes'] = 4 * 1024 * 1024 * 1024 + 1;
      await rejects(total);
      await rejects(manifest(), content: [100]);
      await rejects(manifest(), content: [100, 98, 1]);
      await rejects(manifest(), content: [0, 0]);
      final mode = manifest()..['portable'] = true;
      await rejects(mode);
      final unknown = manifest()..['version'] = 99;
      await rejects(unknown);
    },
  );

  test('fixed independently generated libsodium C V1 vector decrypts', () async {
    // Synthetic db bytes "db", key 00..1f, salt 00..0f; C libsodium reference.
    const vector =
        'SEFKTkFMQjEAAQIAAAAAAAAAAAAAAAAAAAEAAAABAgMEBQYHCAkKCwwNDg8AAAAAFv17ssH2L/tMcuiKMmCIxlhNRFdGGfGjJb4I9rLnRIR61JPs/o586JwbUieGOhcJEdqnVkZzSlvZiuICz2Dk2R0jNKMofNAKa8NvFG1cxZ4yJ2duhi87lnRbbvYZI5+w0OLPpGgMoLJk3e7RuM9JxEBKOWfI4PR/fYMJL4acpTcjBMSM4zmMYKD2s/WK1CGpCtU4Yar2eQW5TyrRwI00ZXzSF4U0VEagO7Ob7toamrtMSXP7DJYVaYGYdzHhRCnyMYGhyIHX70+lzyvhx4Q4gX9Xzx10m45P9jRes7jR6McZj5BLJEuDtBydZxXiP+IX/YojwvilWCmDVhtXie3SiyrLK29sKge3KtdWi2idT3YDdqwSB4vNkThqed1RaJWghTL2ltOJ5QzetqkORZGxPv918sDx6mQD+Y1ylrJ/HVq3LluyeOD1KINc';
    final source = await File(
      '${root.path}/reference.hajnalbak',
    ).writeAsBytes(base64.decode(vector));
    final result = await archive.decrypt(
      source.path,
      '${root.path}/target',
      key: key,
    );
    expect(
      await File('${result.directory}/hajnal.sqlite').readAsString(),
      'db',
    );
    expect(result.summary.schemaVersion, 25);
    expect(result.summary.portable, isFalse);
    final sodium = await SodiumSumoInit.init();
    final secret = SecureKey.fromList(sodium, key);
    try {
      final wire = base64.decode(vector).sublist(48);
      final fragments = <List<int>>[];
      for (var start = 0; start < wire.length; start += 7) {
        fragments.add(
          wire.sublist(
            start,
            start + 7 < wire.length ? start + 7 : wire.length,
          ),
        );
      }
      final plain = BytesBuilder();
      await for (final part in Stream.fromIterable(fragments).transform(
        sodium.crypto.secretStream.createPullChunked(
          key: secret,
          chunkSize: 65536,
          requireFinalized: true,
        ),
      )) {
        plain.add(part);
      }
      final bytes = plain.takeBytes();
      expect(ascii.decode(bytes.sublist(0, 8)), 'HAJNALB1');
      expect(utf8.decode(bytes.sublist(bytes.length - 2)), 'db');
    } finally {
      secret.dispose();
    }
  });

  test('Argon2id13 fixed independent native vector preserves zeroes', () async {
    final sodium = await SodiumSumoInit.init();
    final password = Int8List.fromList(utf8.encode('00123456'));
    final secret = sodium.crypto.pwhash(
      outLen: 32,
      password: password,
      salt: Uint8List.fromList(List.generate(16, (i) => i)),
      opsLimit: 3,
      memLimit: 64 * 1024 * 1024,
      alg: CryptoPwhashAlgorithm.argon2id13,
    );
    try {
      expect(
        secret.runUnlockedSync(
          (bytes) =>
              bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join(),
        ),
        '90e58d8a5fc79c7e58075a6f444fa7f107c51bcc28dba549d3ab2c640139607b',
      );
    } finally {
      password.fillRange(0, password.length, 0);
      secret.dispose();
    }
  });
}
