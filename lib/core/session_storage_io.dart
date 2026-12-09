import 'dart:io';

File _getSessionFile() {
  return File('${Directory.systemTemp.path}/ziesocial_logged_in_user.json');
}

String? readSavedUserJson() {
  try {
    final file = _getSessionFile();
    if (file.existsSync()) {
      return file.readAsStringSync();
    }
  } catch (_) {}
  return null;
}

void writeSavedUserJson(String? jsonStr) {
  try {
    final file = _getSessionFile();
    if (jsonStr == null || jsonStr.isEmpty) {
      if (file.existsSync()) {
        file.deleteSync();
      }
    } else {
      file.writeAsStringSync(jsonStr);
    }
  } catch (_) {}
}

File _getPrefFile(String key) {
  final safeKey = key.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
  return File('${Directory.systemTemp.path}/$safeKey.txt');
}

String? readSavedValue(String key) {
  try {
    final file = _getPrefFile(key);
    if (file.existsSync()) {
      return file.readAsStringSync();
    }
  } catch (_) {}
  return null;
}

void writeSavedValue(String key, String? value) {
  try {
    final file = _getPrefFile(key);
    if (value == null || value.isEmpty) {
      if (file.existsSync()) {
        file.deleteSync();
      }
    } else {
      file.writeAsStringSync(value);
    }
  } catch (_) {}
}
