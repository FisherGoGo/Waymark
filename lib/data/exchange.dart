import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../models/progress_models.dart';
import 'importers.dart';

bool get supportsExchange =>
    !kIsWeb && (Platform.isWindows || Platform.isLinux || Platform.isMacOS);

/// Versioned handoff through an explicitly selected folder. No latest-wins writes.
class ArchiveFolder {
  ArchiveFolder(this.root);
  final Directory root;
  static final _name = RegExp(r'^waymark-([0-9]{16})-[a-f0-9]{8}\.json$');
  Future<List<({DateTime time, File file})>> versions() async {
    final result = <({DateTime time, File file})>[];
    await for (final f in root.list(followLinks: false)) {
      if (f is! File) continue;
      final match = _name.firstMatch(f.uri.pathSegments.last);
      if (match == null) continue;
      result.add((
        time: DateTime.fromMicrosecondsSinceEpoch(int.parse(match[1]!)),
        file: f,
      ));
    }
    return result..sort((a, b) => b.time.compareTo(a.time));
  }

  Future<void> publish(WaymarkStore store) async {
    final salt = Random.secure()
        .nextInt(1 << 32)
        .toRadixString(16)
        .padLeft(8, '0');
    final name = 'waymark-${DateTime.now().microsecondsSinceEpoch}-$salt.json';
    final file = File('${root.path}${Platform.pathSeparator}$name');
    final temp = File('${file.path}.part');
    await temp.create(exclusive: true);
    await temp.writeAsString(JsonArchiveCodec.encodeStore(store), flush: true);
    await temp.rename(file.path);
  }
}
