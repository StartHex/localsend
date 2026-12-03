import 'package:flutter/material.dart';

/// Minimal localization helper for the Activity feature.
///
/// The strings are intentionally kept here instead of in the generated slang
/// files: adding a new key would require running `dart run slang` to regenerate
/// 59 locale files, which is not available in every build environment. Chinese
/// and English are provided; other locales fall back to English.
bool _isChinese(BuildContext context) {
  final code = Localizations.localeOf(context).languageCode.toLowerCase();
  return code == 'zh';
}

String activityText(BuildContext context, String zh, String en) {
  return _isChinese(context) ? zh : en;
}

String formatActivityTime(BuildContext context, DateTime timestamp) {
  final local = timestamp.toLocal();
  final now = DateTime.now();
  final sameDay = local.year == now.year && local.month == now.month && local.day == now.day;
  final hh = local.hour.toString().padLeft(2, '0');
  final mm = local.minute.toString().padLeft(2, '0');
  if (sameDay) {
    return '$hh:$mm';
  }
  return '${local.month}/${local.day} $hh:$mm';
}
