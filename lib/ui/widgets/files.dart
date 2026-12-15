import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

void fileMessage(BuildContext context, String text) {
  if (context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }
}

Future<void> saveDocument(
  BuildContext context,
  String name,
  String data,
) async {
  try {
    final uri = await FilePicker.saveFile(
      fileName: name,
      bytes: utf8.encode(data),
      mimeType: name.endsWith('.md') ? 'text/markdown' : 'application/json',
    );
    if (context.mounted && (uri != null || kIsWeb)) {
      fileMessage(context, kIsWeb ? '已请求下载' : '已保存 $name');
    }
  } catch (e) {
    if (context.mounted) fileMessage(context, '保存失败 · $e');
  }
}

Future<String?> pickArchive(BuildContext context) async {
  try {
    final file = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: ['json'],
    );
    if (file == null) return null;
    return utf8.decode(await file.readAsBytes());
  } catch (e) {
    if (context.mounted) fileMessage(context, '无法读取档案 · $e');
    return null;
  }
}
