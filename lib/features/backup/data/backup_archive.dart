import '../domain/backup_pin.dart';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:cryptography/dart.dart';
import 'package:path/path.dart' as p;
import 'package:sodium/sodium_sumo.dart';

import '../application/backup_ports.dart';
import 'backup_snapshot_files.dart';

/// V1: fixed 48-byte public header; library secretstream (64 KiB chunks).
/// Plaintext: identical header, BE uint32 JSON length, UTF-8 manifest, raw files.
/// No personal value is public. See docs/implementation/HUMAN150_IMPLEMENTACIOS_NAPLO.md.
class SodiumBackupArchive implements BackupArchive {
  @override
  Future<void> encrypt(
    BackupSnapshot source,
    String output, {
    String? pin,
    Uint8List? key,
  }) async {
    _credential(pin, key);
    final copy = key == null ? null : Uint8List.fromList(key);
    try {
      await Isolate.run(() => _encrypt(source, output, pin, copy));
    } finally {
      copy?.fillRange(0, copy.length, 0);
    }
  }

  @override
  Future<BackupSnapshot> decrypt(
    String source,
    String target, {
    String? pin,
    Uint8List? key,
  }) async {
    _credential(pin, key);
    final copy = key == null ? null : Uint8List.fromList(key);
    try {
      return await Isolate.run(() => _decrypt(source, target, pin, copy));
    } finally {
      copy?.fillRange(0, copy.length, 0);
    }
  }
}

const _headerSize = 48, _chunk = 65536, _manifestLimit = 2 * 1024 * 1024;
const _fileLimit = 1024 * 1024 * 1024, _totalLimit = 4 * _fileLimit;
const _plainLimit = _totalLimit + _manifestLimit + _headerSize + 4;
const _cipherLimit =
    _headerSize + 24 + _plainLimit + ((_plainLimit ~/ _chunk) + 1) * 17;
const _invalid = BackupProblem(BackupFailure.invalidPackage);

void _credential(String? pin, Uint8List? key) {
  if ((pin == null) == (key == null) ||
      (pin != null && !validBackupPin(pin)) ||
      (key != null && key.length != 32)) {
    throw _invalid;
  }
}

Uint8List _header(SodiumSumo sodium, bool device) {
  final header = Uint8List(_headerSize);
  header.setRange(0, 8, ascii.encode('HAJNALB1'));
  final data = ByteData.sublistView(header);
  data.setUint16(8, 1);
  header[10] = device ? 2 : 1;
  header[11] = device ? 0 : 1; // Argon2id13 = 1; device key = 0.
  data.setUint32(12, device ? 0 : 3);
  data.setUint32(16, device ? 0 : 64 * 1024 * 1024);
  data.setUint32(20, device ? 0 : 1);
  data.setUint32(24, _chunk);
  header.setRange(28, 44, sodium.randombytes.buf(16));
  return header;
}

void _validateHeader(Uint8List header, bool device) {
  if (!_same(header.sublist(0, 8), ascii.encode('HAJNALB1'))) throw _invalid;
  final data = ByteData.sublistView(header);
  if (data.getUint16(8) != 1) {
    throw const BackupProblem(BackupFailure.unsupportedVersion);
  }
  if (header[10] != (device ? 2 : 1) ||
      header[11] != (device ? 0 : 1) ||
      data.getUint32(12) != (device ? 0 : 3) ||
      data.getUint32(16) != (device ? 0 : 64 * 1024 * 1024) ||
      data.getUint32(20) != (device ? 0 : 1) ||
      data.getUint32(24) != _chunk ||
      data.getUint32(44) != 0) {
    throw _invalid;
  }
}

SecureKey _derive(
  SodiumSumo sodium,
  Uint8List header,
  String? pin,
  Uint8List? key,
) {
  if (key != null) return SecureKey.fromList(sodium, key);
  final password = Int8List(pin!.length);
  for (var i = 0; i < pin.length; i++) {
    password[i] = pin.codeUnitAt(i);
  }
  try {
    return sodium.crypto.pwhash(
      outLen: 32,
      password: password,
      salt: Uint8List.sublistView(header, 28, 44),
      opsLimit: 3,
      memLimit: 64 * 1024 * 1024,
      alg: CryptoPwhashAlgorithm.argon2id13,
    );
  } finally {
    password.fillRange(0, password.length, 0);
  }
}

Future<void> _encrypt(
  BackupSnapshot source,
  String output,
  String? pin,
  Uint8List? key,
) async {
  Directory? work;
  SecureKey? secret;
  try {
    await _safeDestination(output);
    await _safeDirectory(source.directory);
    _paths(source.files, source.summary.portable);
    if (source.summary.portable != (pin != null)) throw _invalid;
    final records = <Map<String, Object>>[];
    var total = 0;
    for (final name in source.files) {
      final file = await _sourceFile(source.directory, name);
      final size = await file.length();
      if (size > _fileLimit || total + size > _totalLimit) throw _invalid;
      total += size;
      records.add({
        'path': name,
        'size': size,
        'sha256': await _digest(file.openRead(), size),
      });
    }
    if (total != source.summary.totalBytes) throw _invalid;
    final manifest = utf8.encode(
      jsonEncode({
        'version': 1,
        'createdAt': source.summary.createdAt.toUtc().toIso8601String(),
        'schemaVersion': source.summary.schemaVersion,
        'counts': source.summary.counts,
        'totalBytes': total,
        'portable': source.summary.portable,
        'files': records,
      }),
    );
    if (manifest.length > _manifestLimit) throw _invalid;
    final sodium = await SodiumSumoInit.init();
    final header = _header(sodium, key != null);
    secret = _derive(sodium, header, pin, key);
    work = await Directory(p.dirname(output)).createTemp('.backup-');
    final temporary = File(p.join(work.path, 'encrypted'));
    final writer = await temporary.open(mode: FileMode.writeOnly);
    try {
      await writer.writeFrom(header);
      await for (final bytes in sodium.crypto.secretStream.pushChunked(
        messageStream: _plaintext(source.directory, header, manifest, records),
        key: secret,
        chunkSize: _chunk,
      )) {
        await writer.writeFrom(bytes);
      }
      await writer.flush();
    } finally {
      await writer.close();
    }
    await _safeDestination(output);
    await temporary.rename(output);
  } on BackupProblem {
    rethrow;
  } on FileSystemException {
    throw const BackupProblem(BackupFailure.storage);
  } catch (_) {
    throw _invalid;
  } finally {
    secret?.dispose();
    key?.fillRange(0, key.length, 0);
    if (work != null && await work.exists()) await work.delete(recursive: true);
  }
}

Stream<List<int>> _plaintext(
  String root,
  Uint8List header,
  List<int> manifest,
  List<Map<String, Object>> files,
) async* {
  yield header;
  final size = ByteData(4)..setUint32(0, manifest.length);
  yield size.buffer.asUint8List();
  yield manifest;
  for (final entry in files) {
    final file = await _sourceFile(root, entry['path']! as String);
    final hash = const DartSha256().newHashSink();
    var length = 0;
    await for (final bytes in file.openRead()) {
      length += bytes.length;
      if (length > (entry['size']! as int)) throw _invalid;
      hash.add(bytes);
      yield bytes;
    }
    hash.close();
    if (length != entry['size'] ||
        _hex((await hash.hash()).bytes) != entry['sha256']) {
      throw _invalid;
    }
  }
}

Future<BackupSnapshot> _decrypt(
  String source,
  String target,
  String? pin,
  Uint8List? key,
) async {
  Directory? work;
  SecureKey? secret;
  try {
    await _safeDestination(target);
    if (await FileSystemEntity.type(source, followLinks: false) !=
        FileSystemEntityType.file) {
      throw _invalid;
    }
    await _safeDirectory(p.dirname(source));
    final input = File(source);
    final size = await input.length();
    if (size < _headerSize + 24 + 17 || size > _cipherLimit) throw _invalid;
    final reader = await input.open();
    late Uint8List header;
    try {
      header = await _read(reader, _headerSize);
    } finally {
      await reader.close();
    }
    _validateHeader(header, key != null); // Bounded profile before any KDF.
    final sodium = await SodiumSumoInit.init();
    secret = _derive(sodium, header, pin, key);
    work = await Directory(p.dirname(target)).createTemp('.backup-');
    final plain = File(p.join(work.path, 'authenticated-plaintext'));
    final writer = await plain.open(mode: FileMode.writeOnly);
    try {
      var length = 0;
      await for (final bytes
          in input
              .openRead(_headerSize)
              .transform(
                sodium.crypto.secretStream.createPullChunked(
                  key: secret,
                  chunkSize: _chunk,
                  requireFinalized: true,
                ),
              )) {
        length += bytes.length;
        if (length > _plainLimit) throw _invalid;
        await writer.writeFrom(bytes);
      }
      await writer.flush();
    } finally {
      await writer.close();
    }
    // No JSON parsing, path creation or extraction before the final tag succeeds.
    final stage = await Directory(p.join(work.path, 'extracted')).create();
    final result = await _extract(plain, stage, header, pin != null);
    await _safeDestination(target);
    await stage.rename(target);
    return BackupSnapshot(
      directory: target,
      files: result.files,
      summary: result.summary,
    );
  } on BackupProblem {
    rethrow;
  } on FileSystemException {
    throw const BackupProblem(BackupFailure.storage);
  } catch (_) {
    throw _invalid;
  } finally {
    secret?.dispose();
    key?.fillRange(0, key.length, 0);
    if (work != null && await work.exists()) await work.delete(recursive: true);
  }
}

Future<BackupSnapshot> _extract(
  File plain,
  Directory stage,
  Uint8List header,
  bool portable,
) async {
  final reader = await plain.open();
  try {
    if (!_same(await _read(reader, _headerSize), header)) throw _invalid;
    final manifestSize = ByteData.sublistView(
      await _read(reader, 4),
    ).getUint32(0);
    if (manifestSize == 0 || manifestSize > _manifestLimit) throw _invalid;
    final decoded = jsonDecode(utf8.decode(await _read(reader, manifestSize)));
    if (decoded is! Map<String, dynamic> ||
        !_keys(decoded, {
          'version',
          'createdAt',
          'schemaVersion',
          'counts',
          'totalBytes',
          'portable',
          'files',
        }) ||
        decoded['version'] != 1 ||
        decoded['portable'] != portable ||
        decoded['schemaVersion'] is! int ||
        (decoded['schemaVersion'] as int) < 1 ||
        decoded['files'] is! List ||
        decoded['counts'] is! Map<String, dynamic>) {
      throw _invalid;
    }
    final createdAt = DateTime.tryParse(
      decoded['createdAt'] is String ? decoded['createdAt'] as String : '',
    );
    if (createdAt == null || !createdAt.isUtc) throw _invalid;
    final entries = decoded['files'] as List;
    if (entries.isEmpty || entries.length > 10000) throw _invalid;
    final names = <String>[];
    var total = 0;
    for (final entry in entries) {
      if (entry is! Map<String, dynamic> ||
          !_keys(entry, {'path', 'size', 'sha256'}) ||
          entry['path'] is! String ||
          entry['size'] is! int ||
          (entry['size'] as int) < 0 ||
          (entry['size'] as int) > _fileLimit ||
          entry['sha256'] is! String ||
          !_matches(RegExp(r'^[0-9a-f]{64}$'), entry['sha256'] as String)) {
        throw _invalid;
      }
      total += entry['size'] as int;
      if (total > _totalLimit) throw _invalid;
      names.add(entry['path'] as String);
    }
    _paths(names, portable);
    if (decoded['totalBytes'] is! int ||
        decoded['totalBytes'] != total ||
        await plain.length() != _headerSize + 4 + manifestSize + total) {
      throw _invalid;
    }
    final counts = <String, int>{};
    for (final entry in (decoded['counts'] as Map<String, dynamic>).entries) {
      if (entry.key.length > 128 ||
          entry.value is! int ||
          (entry.value as int) < 0) {
        throw _invalid;
      }
      counts[entry.key] = entry.value as int;
    }
    for (final entry in entries) {
      final file = File(p.join(stage.path, entry['path'] as String));
      await file.parent.create(recursive: true);
      final writer = await file.open(mode: FileMode.writeOnly);
      final hash = const DartSha256().newHashSink();
      try {
        var remaining = entry['size'] as int;
        while (remaining > 0) {
          final bytes = await _read(
            reader,
            remaining < _chunk ? remaining : _chunk,
          );
          hash.add(bytes);
          await writer.writeFrom(bytes);
          remaining -= bytes.length;
        }
        await writer.flush();
      } finally {
        await writer.close();
      }
      hash.close();
      if (_hex((await hash.hash()).bytes) != entry['sha256']) throw _invalid;
    }
    if ((await reader.read(1)).isNotEmpty) throw _invalid;
    return BackupSnapshot(
      directory: stage.path,
      files: names,
      summary: BackupSummary(
        createdAt: createdAt,
        schemaVersion: decoded['schemaVersion'] as int,
        counts: counts,
        totalBytes: total,
        portable: portable,
      ),
    );
  } finally {
    await reader.close();
  }
}

void _paths(List<String> names, bool portable) {
  if (names.isEmpty ||
      names.length > 10000 ||
      names.toSet().length != names.length ||
      !names.contains('hajnal.sqlite')) {
    throw _invalid;
  }
  for (final name in names) {
    if (!isBackupFilePath(name, portable: portable)) throw _invalid;
  }
}

Future<void> _safeDirectory(String path) async {
  final absolute = p.normalize(p.absolute(path));
  if (await Directory(absolute).resolveSymbolicLinks() != absolute) {
    throw _invalid;
  }
}

Future<void> _safeDestination(String path) async {
  await _safeDirectory(p.dirname(path));
  if (await FileSystemEntity.type(path, followLinks: false) !=
      FileSystemEntityType.notFound) {
    throw _invalid;
  }
}

Future<File> _sourceFile(String root, String name) async {
  final file = File(p.join(root, name));
  if (await FileSystemEntity.type(file.path, followLinks: false) !=
          FileSystemEntityType.file ||
      await file.resolveSymbolicLinks() != p.normalize(p.absolute(file.path))) {
    throw _invalid;
  }
  return file;
}

Future<Uint8List> _read(RandomAccessFile reader, int size) async {
  final result = Uint8List(size);
  var offset = 0;
  while (offset < size) {
    final count = await reader.readInto(result, offset, size);
    if (count == 0) throw _invalid;
    offset += count;
  }
  return result;
}

Future<String> _digest(Stream<List<int>> bytes, int expectedSize) async {
  final hash = const DartSha256().newHashSink();
  var size = 0;
  await for (final part in bytes) {
    size += part.length;
    if (size > expectedSize) throw _invalid;
    hash.add(part);
  }
  if (size != expectedSize) throw _invalid;
  hash.close();
  return _hex((await hash.hash()).bytes);
}

String _hex(List<int> bytes) =>
    bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
bool _same(List<int> a, List<int> b) {
  if (a.length != b.length) return false;
  var difference = 0;
  for (var i = 0; i < a.length; i++) {
    difference |= a[i] ^ b[i];
  }
  return difference == 0;
}

bool _keys(Map<String, dynamic> map, Set<String> keys) =>
    map.length == keys.length && map.keys.every(keys.contains);

bool _matches(RegExp pattern, String value) {
  final match = pattern.firstMatch(value);
  return match != null && match.start == 0 && match.end == value.length;
}
