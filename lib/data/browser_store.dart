import 'package:web/web.dart';

String? readBrowser(String key) => window.localStorage.getItem(key);
void writeBrowser(String key, String data) =>
    window.localStorage.setItem(key, data);
