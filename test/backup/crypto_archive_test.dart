import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/backup/application/backup_ports.dart';
import 'package:hajnal/features/backup/data/backup_archive.dart';

void main() {
  late Directory root;
  late BackupSnapshot snapshot;
  final archive = SodiumBackupArchive();
  final key = Uint8List.fromList(List.generate(32, (i) => i));
  const voice = 'voice/0123456789abcdef0123456789abcdef.m4a';

  setUp(() async {
    root = await Directory.systemTemp.createTemp('hajnal-crypto-test-');
    final input = await Directory('${root.path}/input').create();
    await File(
      '${input.path}/hajnal.sqlite',
    ).writeAsBytes(utf8.encode('synthetic db'));
    await Directory('${input.path}/voice').create();
    await File(
      '${input.path}/$voice',
    ).writeAsBytes(List.generate(200003, (i) => i % 251));
    snapshot = BackupSnapshot(
      directory: input.path,
      files: ['hajnal.sqlite', voice],
      summary: BackupSummary(
        createdAt: DateTime.utc(2026, 12, 17),
        schemaVersion: 25,
        counts: {'voice_memos': 1},
        totalBytes: 200015,
        portable: false,
      ),
    );
  });
  tearDown(() async {
    await root.delete(recursive: true);
  });

  Future<String> encrypted({String? pin}) async {
    final path = '${root.path}/complete.hajnalbak';
    final source = pin == null
        ? snapshot
        : BackupSnapshot(
            directory: snapshot.directory,
            files: snapshot.files,
            summary: BackupSummary(
              createdAt: snapshot.summary.createdAt,
              schemaVersion: snapshot.summary.schemaVersion,
              counts: snapshot.summary.counts,
              totalBytes: snapshot.summary.totalBytes,
              portable: true,
            ),
          );
    await archive.encrypt(
      source,
      path,
      pin: pin,
      key: pin == null ? key : null,
    );
    return path;
  }

  Future<void> rejects(String path, {String? pin}) async {
    final target = '${root.path}/rejected';
    await expectLater(
      archive.decrypt(path, target, pin: pin, key: pin == null ? key : null),
      throwsA(isA<BackupProblem>()),
    );
    expect(await Directory(target).exists(), isFalse);
    expect(
      (await root.list().toList()).where((e) => e.path.contains('.backup-')),
      isEmpty,
    );
  }

  test(
    'large multi-chunk roundtrip preserves encrypted names and metadata',
    () async {
      final path = await encrypted();
      final cipher = await File(path).readAsBytes();
      expect(latin1.decode(cipher).contains(voice), isFalse);
      expect(latin1.decode(cipher).contains('voice_memos'), isFalse);
      final restored = await archive.decrypt(
        path,
        '${root.path}/restored',
        key: key,
      );
      expect(restored.files, snapshot.files);
      expect(restored.summary.createdAt, snapshot.summary.createdAt);
      expect(restored.summary.counts, snapshot.summary.counts);
      for (final name in snapshot.files) {
        expect(
          await File('${restored.directory}/$name').readAsBytes(),
          await File('${snapshot.directory}/$name').readAsBytes(),
        );
      }
    },
  );

  test(
    'PIN preserves leading zero and refuses wrong PIN or device mode',
    () async {
      final path = await encrypted(pin: '00123456');
      await rejects(path, pin: '123456');
      await rejects(path);
      final restored = await archive.decrypt(
        path,
        '${root.path}/restored',
        pin: '00123456',
      );
      expect(restored.files.length, 2);
    },
  );

  test(
    'cipher tamper, truncation, missing final block, reordering and trailing bytes fail closed',
    () async {
      final path = await encrypted();
      final cipher = await File(path).readAsBytes();
      final variants = <List<int>>[
        Uint8List.fromList(cipher)..[100] ^= 1,
        cipher.sublist(0, cipher.length - 1),
        cipher.sublist(0, 48 + 24 + 65536 + 17),
        [...cipher, 0],
        [
          ...cipher.sublist(0, 72),
          ...cipher.sublist(72 + 65553, 72 + 2 * 65553),
          ...cipher.sublist(72, 72 + 65553),
          ...cipher.sublist(72 + 2 * 65553),
        ],
      ];
      for (var i = 0; i < variants.length; i++) {
        final bad = await File('${root.path}/bad-$i').writeAsBytes(variants[i]);
        await rejects(bad.path);
      }
    },
  );

  test(
    'version and expensive KDF profile rejected before processing',
    () async {
      final path = await encrypted();
      final cipher = await File(path).readAsBytes();
      for (final offset in [9, 12, 16, 20, 24, 47]) {
        final bad = Uint8List.fromList(cipher)..[offset] ^= 127;
        final file = await File(
          '${root.path}/header-$offset',
        ).writeAsBytes(bad);
        await rejects(file.path);
      }
    },
  );

  test(
    'one valid credential required and PIN has at least six digits',
    () async {
      for (final pin in [
        '',
        '12345',
        'abcdef',
        '12345678901234567890123456789012345678901234567890123456789012345',
      ]) {
        await expectLater(
          archive.encrypt(snapshot, '${root.path}/bad', pin: pin),
          throwsA(isA<BackupProblem>()),
        );
      }
      await expectLater(
        archive.encrypt(snapshot, '${root.path}/bad'),
        throwsA(isA<BackupProblem>()),
      );
      await expectLater(
        archive.encrypt(snapshot, '${root.path}/bad', pin: '123456', key: key),
        throwsA(isA<BackupProblem>()),
      );
      await expectLater(
        archive.encrypt(snapshot, '${root.path}/bad', key: Uint8List(31)),
        throwsA(isA<BackupProblem>()),
      );
    },
  );

  test(
    'traversal, duplicate, unknown, symlink and portable-only exclusions rejected',
    () async {
      final cases = [
        ['hajnal.sqlite', '../outside'],
        ['hajnal.sqlite', '/absolute'],
        ['hajnal.sqlite', 'hajnal.sqlite'],
        ['hajnal.sqlite', 'cache/test'],
        ['hajnal.sqlite', 'voice_staging/0123456789abcdef0123456789abcdef.m4a'],
        ['hajnal.sqlite', '.history-scroll-fixture-v1'],
        ['hajnal.sqlite', 'artwork/artwork-1-2.img.tmp'],
      ];
      for (final files in cases) {
        final source = BackupSnapshot(
          directory: snapshot.directory,
          files: files,
          summary: BackupSummary(
            createdAt: snapshot.summary.createdAt,
            schemaVersion: 25,
            counts: {},
            totalBytes: snapshot.summary.totalBytes,
            portable: true,
          ),
        );
        await expectLater(
          archive.encrypt(source, '${root.path}/bad', pin: '00123456'),
          throwsA(isA<BackupProblem>()),
        );
      }
      final db = File('${snapshot.directory}/hajnal.sqlite');
      await db.delete();
      await Link(db.path).create('${snapshot.directory}/$voice');
      await expectLater(
        archive.encrypt(snapshot, '${root.path}/bad', key: key),
        throwsA(isA<BackupProblem>()),
      );
    },
  );

  test('file/count/total limits reject before reading large content', () async {
    final db = File('${snapshot.directory}/hajnal.sqlite');
    final handle = await db.open(mode: FileMode.write);
    await handle.truncate(1024 * 1024 * 1024 + 1);
    await handle.close();
    await expectLater(
      archive.encrypt(snapshot, '${root.path}/bad', key: key),
      throwsA(isA<BackupProblem>()),
    );
    final tooMany = BackupSnapshot(
      directory: snapshot.directory,
      files: List.filled(10001, 'hajnal.sqlite'),
      summary: snapshot.summary,
    );
    await expectLater(
      archive.encrypt(tooMany, '${root.path}/bad', key: key),
      throwsA(isA<BackupProblem>()),
    );
  });

  test('never overwrites existing output or restore target', () async {
    final output = await File('${root.path}/existing').writeAsString('keep');
    await expectLater(
      archive.encrypt(snapshot, output.path, key: key),
      throwsA(isA<BackupProblem>()),
    );
    expect(await output.readAsString(), 'keep');
    final path = await encrypted();
    final target = await Directory('${root.path}/target').create();
    await File('${target.path}/keep').writeAsString('keep');
    await expectLater(
      archive.decrypt(path, target.path, key: key),
      throwsA(isA<BackupProblem>()),
    );
    expect(await File('${target.path}/keep').readAsString(), 'keep');
  });
}
