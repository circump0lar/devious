import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum AppThemeMode { system, light, dark }

/// Préférences locales, persistées en JSON dans les SharedPreferences.
///
/// Tout est best-effort : si le stockage est indisponible (tests, appareil
/// verrouillé) l'app fonctionne avec les valeurs par défaut.
class AppSettings extends ChangeNotifier {
  AppSettings._(this._prefs, this._data);

  static const _storageKey = 'devious.settings.v1';
  static const defaultTabs = <String>[
    'feed',
    'favorites',
    'subscriptions',
    'notifications',
    'profile',
  ];
  static const defaultSeed = 0xFF05CC47;

  final SharedPreferences? _prefs;
  Map<String, Object?> _data;

  static Future<AppSettings> load() async {
    SharedPreferences? prefs;
    try {
      prefs = await SharedPreferences.getInstance();
    } on Exception {
      prefs = null;
    }

    var data = <String, Object?>{};
    try {
      final raw = prefs?.getString(_storageKey);
      if (raw != null) {
        final decoded = jsonDecode(raw);
        if (decoded is Map) {
          data = decoded.map((key, value) => MapEntry('$key', value));
        }
      }
    } on Exception {
      data = <String, Object?>{};
    }

    return AppSettings._(prefs, data);
  }

  // --- lecture -------------------------------------------------------------

  bool get matureContent => _data['mature'] == true;

  bool get matureWarning => _data['matureWarning'] != false;

  bool get dynamicColor => _data['dynamicColor'] != false;

  bool get dataSaver => _data['dataSaver'] == true;

  bool get offlineCache => _data['offlineCache'] != false;

  /// Fond noir pur en thème sombre (écrans OLED).
  bool get amoled => _data['amoled'] == true;

  /// Masque le contenu de l'app dans le sélecteur d'applications.
  bool get privacyMode => _data['privacy'] == true;

  bool get appLock => _data['appLock'] == true;

  int get gridColumns {
    final value = _data['gridColumns'];
    if (value is int && value >= 2 && value <= 4) return value;
    return 2;
  }

  AppThemeMode get themeMode {
    switch (_data['themeMode']) {
      case 'light':
        return AppThemeMode.light;
      case 'dark':
        return AppThemeMode.dark;
      default:
        return AppThemeMode.system;
    }
  }

  int get seedColor {
    final value = _data['seedColor'];
    return value is int ? value : defaultSeed;
  }

  String get language {
    final value = _data['language'];
    return value == 'en' ? 'en' : 'fr';
  }

  List<String> get tabs {
    final value = _data['tabs'];
    if (value is List) {
      final cleaned = value
          .whereType<String>()
          .where(defaultTabs.contains)
          .toSet()
          .toList(growable: false);
      if (cleaned.isNotEmpty) return cleaned;
    }
    return defaultTabs;
  }

  List<String> get tagHistory {
    final value = _data['tags'];
    if (value is List) {
      return value.whereType<String>().toList(growable: false);
    }
    return const [];
  }

  // --- écriture ------------------------------------------------------------

  void setMatureContent(bool value) => _write('mature', value);

  void setMatureWarning(bool value) => _write('matureWarning', value);

  void setDynamicColor(bool value) => _write('dynamicColor', value);

  void setDataSaver(bool value) => _write('dataSaver', value);

  void setOfflineCache(bool value) => _write('offlineCache', value);

  void setAmoled(bool value) => _write('amoled', value);

  void setPrivacyMode(bool value) => _write('privacy', value);

  void setAppLock(bool value) => _write('appLock', value);

  void setGridColumns(int value) => _write('gridColumns', value.clamp(2, 4));

  void setThemeMode(AppThemeMode value) => _write('themeMode', value.name);

  void setSeedColor(int value) => _write('seedColor', value);

  void setLanguage(String value) => _write('language', value == 'en' ? 'en' : 'fr');

  void setTabs(List<String> value) {
    final ordered = defaultTabs.where(value.contains).toList(growable: false);
    if (ordered.isEmpty) return;
    _write('tabs', ordered);
  }

  void rememberTag(String raw) {
    final tag = raw.trim().replaceFirst(RegExp(r'^#'), '').toLowerCase();
    if (tag.isEmpty) return;
    final next = [tag, ...tagHistory.where((entry) => entry != tag)];
    _write('tags', next.take(24).toList(growable: false));
  }

  void forgetTag(String tag) {
    _write('tags', tagHistory.where((entry) => entry != tag).toList());
  }

  void clearTagHistory() => _write('tags', const <String>[]);

  void _write(String key, Object? value) {
    _data = {..._data, key: value};
    notifyListeners();
    try {
      _prefs?.setString(_storageKey, jsonEncode(_data));
    } on Exception {
      // Pas de persistance : les préférences restent valables pour la session.
    }
  }
}
