import 'session_storage_io.dart'
    if (dart.library.js_interop) 'session_storage_web.dart';

class SessionStorage {
  static String? readUserJson() => readSavedUserJson();
  static void writeUserJson(String? jsonStr) => writeSavedUserJson(jsonStr);
}
