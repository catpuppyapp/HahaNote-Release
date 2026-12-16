import '../i18n/strings.g.dart';

abstract class LanguageUtil {
  static const langCodeAuto = "Auto";
  static const langCodeEn = "en";
  static const langCodeZhCn = "zh-CN";

  static final langCodeMap = {
    langCodeAuto: t.auto,
    langCodeEn: "English",
    langCodeZhCn: "中文（简体）"
  };


  static String getLanguageText({required String langCode}) {
    return langCodeMap[langCode] ?? t.auto;
  }

}
