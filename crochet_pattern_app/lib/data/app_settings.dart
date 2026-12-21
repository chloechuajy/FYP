// Persistent app preferences (e.g. US vs UK crochet terminology).

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AppSettings {
  static const _ukTermsKey = 'frogless_use_uk_terms_v1';

  /// Live notifier for US (false) vs UK (true) crochet terms.
  static final ValueNotifier<bool> useUkTerms = ValueNotifier<bool>(false);

  static Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    useUkTerms.value = prefs.getBool(_ukTermsKey) ?? false;
  }

  static Future<void> setUkTerms(bool uk) async {
    useUkTerms.value = uk;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_ukTermsKey, uk);
  }
}
