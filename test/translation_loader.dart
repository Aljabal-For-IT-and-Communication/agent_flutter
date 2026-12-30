import 'dart:convert';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

// Bundle.loadString uses a background isolate for translations over 50 KiB.
// Widget tests must finish decoding before pumpAndSettle returns.
class TestTranslationLoader extends AssetLoader {
  const TestTranslationLoader();

  @override
  Future<Map<String, dynamic>> load(String path, Locale locale) async {
    final data = await rootBundle.load('$path/$locale.json');
    return jsonDecode(utf8.decode(Uint8List.sublistView(data)));
  }
}
