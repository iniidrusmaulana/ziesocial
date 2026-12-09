import 'package:web/web.dart' as web;

const String _storageKey = 'ziesocial_logged_in_user';

String? readSavedUserJson() {
  try {
    return web.window.localStorage.getItem(_storageKey);
  } catch (_) {
    return null;
  }
}

void writeSavedUserJson(String? jsonStr) {
  try {
    if (jsonStr == null || jsonStr.isEmpty) {
      web.window.localStorage.removeItem(_storageKey);
    } else {
      web.window.localStorage.setItem(_storageKey, jsonStr);
    }
  } catch (_) {}
}

String? readSavedValue(String key) {
  try {
    return web.window.localStorage.getItem(key);
  } catch (_) {
    return null;
  }
}

void writeSavedValue(String key, String? value) {
  try {
    if (value == null || value.isEmpty) {
      web.window.localStorage.removeItem(key);
    } else {
      web.window.localStorage.setItem(key, value);
    }
  } catch (_) {}
}
