// Persistent app preferences: US/UK crochet terminology, default hook size,
// and default yarn weight.

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AppSettings {
  static const _ukTermsKey = 'frogless_use_uk_terms_v1';
  static const _defaultHookKey = 'frogless_default_hook_mm_v1';
  static const _defaultYarnKey = 'frogless_default_yarn_weight_v1';

  /// Live notifier for US (false) vs UK (true) crochet terms.
  static final ValueNotifier<bool> useUkTerms = ValueNotifier<bool>(false);

  /// Default hook size in mm pre-filled when creating a new pattern.
  static final ValueNotifier<double> defaultHookMm = ValueNotifier<double>(3.5);

  /// Default yarn weight key pre-filled when creating a new pattern.
  static final ValueNotifier<String> defaultYarnWeight = ValueNotifier<String>(
    'worsted',
  );

  static Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    useUkTerms.value = prefs.getBool(_ukTermsKey) ?? false;
    defaultHookMm.value = prefs.getDouble(_defaultHookKey) ?? 3.5;
    defaultYarnWeight.value = prefs.getString(_defaultYarnKey) ?? 'worsted';
  }

  static Future<void> setUkTerms(bool uk) async {
    useUkTerms.value = uk;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_ukTermsKey, uk);
  }

  static Future<void> setDefaultHookMm(double mm) async {
    defaultHookMm.value = mm;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(_defaultHookKey, mm);
  }

  static Future<void> setDefaultYarnWeight(String weight) async {
    defaultYarnWeight.value = weight;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_defaultYarnKey, weight);
  }
}
