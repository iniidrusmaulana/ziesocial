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
