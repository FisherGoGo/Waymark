import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:url_launcher/url_launcher.dart';

import 'browser_stub.dart' if (dart.library.js_interop) 'browser_store.dart';

import '../models/progress_models.dart';
import 'example_program.dart';
import 'importers.dart';

class LocalRepository {
  LocalRepository({this.overridePath});

  final String? overridePath;
  Future<void> _writeQueue = Future<void>.value();

  String? recoveryNotice;
  String? _mobilePath;
  WaymarkStore? _previous;
  DateTime? _lastBackup;
  static const _key = 'waymark.store';
  static const _history = 'waymark.history';
  static const _limit = 5;
  // DateTime supports up to 100 million days from the Unix epoch.
  static const _maxBackupTime = 8_640_000_000_000_000_000;
  final _checkpoints = Queue<WaymarkStore>();

  void beforeReplacement(WaymarkStore store) {
    _checkpoints.addLast(store);
  }

  Future<List<int>> history() async {
    if (kIsWeb) {
      final raw = readBrowser(_history);
      return raw == null ? [] : [jsonDecode(raw)['time'] as int];
    }
    final path = resolveStoragePath();
    final folder = File(path).parent;
    if (!await folder.exists()) return [];
    final times = <int>[];
    final prefix = '${File(path).uri.pathSegments.last}.backup-';
    await for (final file in folder.list(followLinks: false)) {
      if (file is File && file.uri.pathSegments.last.startsWith(prefix)) {
        final suffix = file.uri.pathSegments.last.substring(prefix.length);
        final time = int.tryParse(suffix);
        if (time != null &&
            time > 0 &&
            time <= _maxBackupTime &&
            time.toString() == suffix) {
          times.add(time);
        }
      }
    }
    return times..sort((a, b) => b.compareTo(a));
  }

  Future<String> readBackup(int time) async {
    if (kIsWeb) {
      final backup = jsonDecode(readBrowser(_history)!);
      if (backup['time'] != time) throw const FormatException('备份已变更');
      return jsonEncode(backup['store']);
    }
    return File('${resolveStoragePath()}.backup-$time').readAsString();
  }

  Future<void> _backup(WaymarkStore previous) async {
    final now = DateTime.now();
    final time = now.microsecondsSinceEpoch;
    if (kIsWeb) {
      writeBrowser(
        _history,
        jsonEncode({'time': time, 'store': previous.toJson()}),
      );
    } else {
      final file = File('${resolveStoragePath()}.backup-$time');
      final temp = File('${file.path}.tmp');
      await temp.writeAsString(jsonEncode(previous.toJson()), flush: true);
      await temp.rename(file.path);
      for (final old in (await history()).skip(_limit)) {
        try {
          await File('${resolveStoragePath()}.backup-$old').delete();
        } on FileSystemException {
          // A locked old backup must not prevent the current save.
        }
      }
    }
    _lastBackup = now;
  }

  bool _protectOriginal = false;
  WaymarkStore? _pending;
  Completer<bool>? _batch;

  Future<void> flush() async {
    Future<void> last;
    do {
      last = _writeQueue;
      await last;
    } while (!identical(last, _writeQueue));
  }

  String resolveStoragePath() {
    if (overridePath != null) return overridePath!;
    if (kIsWeb) return '当前浏览器本地存储';
    if (_mobilePath != null) return _mobilePath!;
    if (Platform.isWindows) {
      final base =
          Platform.environment['LOCALAPPDATA'] ??
          Platform.environment['APPDATA'] ??
          Directory.systemTemp.path;
      return '$base\\Waymark\\waymark_store.json';
    }
    final home = Platform.environment['HOME'];
    if (home != null && home.isNotEmpty) {
      return '$home/.waymark/waymark_store.json';
    }
    return '${Directory.systemTemp.path}/waymark/waymark_store.json';
  }

  Future<WaymarkStore> loadOrCreateDefault() async {
    if (kIsWeb) {
      try {
        final raw = readBrowser(_key);
        if (raw == null) return _previous = _defaultStore();
        return _previous = JsonArchiveCodec.decodeStore(jsonDecode(raw));
      } catch (_) {
        _protectOriginal = true;
        recoveryNotice = '浏览器存储无法读取，已暂停保存。请导出当前更改，检查站点存储权限和应用版本。';
        return _defaultStore();
      }
    }
    if (overridePath == null && (Platform.isAndroid || Platform.isIOS)) {
      try {
        final legacy = File(resolveStoragePath());
        final dir = await getApplicationSupportDirectory();
        final path = '${dir.path}/waymark_store.json';
        if (!await File(path).exists() && await legacy.exists()) {
          await legacy.copy(path);
        }
        _mobilePath = path;
      } catch (_) {
        _protectOriginal = true;
        recoveryNotice = '无法访问应用数据目录，已暂停保存，请导出本次更改。';
        return _defaultStore();
      }
    }
    final file = File(resolveStoragePath());
    try {
      if (await file.exists()) {
        final raw = await file.readAsString();
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) {
          if ((decoded['schemaVersion'] as num? ?? 1) > 2) {
            _protectOriginal = true;
            recoveryNotice = '本地档案版本较新，已暂停写入。请升级 Waymark 后打开。';
            return _defaultStore();
          }
          return _previous = JsonArchiveCodec.decodeStore(decoded);
        }
        throw const FormatException('无有效项目');
      }
    } catch (_) {
      // Never overwrite an unreadable archive without first preserving its bytes.
      final backup =
          '${file.path}.recovery-${DateTime.now().microsecondsSinceEpoch}';
      try {
        await file.copy(backup);
        recoveryNotice = '无法读取学习记录，已启用默认模板。原文件副本位于 $backup';
      } catch (_) {
        _protectOriginal = true;
        recoveryNotice = '无法读取或备份学习记录，已暂停自动保存。请在设置中导出本次更改。';
        return _defaultStore();
      }
    }
    final initial = _defaultStore();
    if (!await saveStore(initial)) {
      recoveryNotice ??= '初始化本地存储失败，请检查文件写入权限。';
    }
    return initial;
  }

  Future<bool> saveStore(WaymarkStore store) {
    if (_protectOriginal) return Future.value(false);
    // While a write is in flight, only the newest complete snapshot is needed.
    _pending = store;
    if (_batch != null) return _batch!.future;
    final batch = _batch = Completer<bool>();
    _writeQueue = _writeQueue.then((_) async {
      final snapshot = _pending!;
      _pending = null;
      _batch = null;
      // Coalesce the main file, but preserve each pre-replacement snapshot.
      // A failed backup stays queued for the next save attempt.
      while (_checkpoints.length > (kIsWeb ? 1 : _limit)) {
        _checkpoints.removeFirst();
      }
      final checkpointCount = _checkpoints.length;
      try {
        if (!kIsWeb) {
          await File(resolveStoragePath()).parent.create(recursive: true);
        }
        final previous = _previous;
        if (checkpointCount > 0) {
          for (var i = 0; i < checkpointCount; i++) {
            await _backup(_checkpoints.first);
            _checkpoints.removeFirst();
          }
        } else if (previous != null &&
            (_lastBackup == null ||
                DateTime.now().difference(_lastBackup!) >=
                    const Duration(minutes: 15))) {
          await _backup(previous);
        }
        final raw = jsonEncode(snapshot.toJson());
        if (kIsWeb) {
          writeBrowser(_key, raw);
        } else {
          final file = File(resolveStoragePath());
          final temp = File('${file.path}.tmp');
          await temp.writeAsString(raw, flush: true);
          await temp.rename(file.path);
        }
        _previous = snapshot;
        batch.complete(true);
      } catch (_) {
        batch.complete(false);
      }
    });
    return batch.future;
  }

  Future<bool> openExternalUrl(String rawUrl) async {
    final uri = Uri.tryParse(rawUrl.trim());
    if (uri == null || (uri.scheme != 'https' && uri.scheme != 'http')) {
      return false;
    }
    if (uri.host.isEmpty) return false;
    try {
      return await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      return false;
    }
  }

  WaymarkStore _defaultStore() => buildExampleStore();
}
