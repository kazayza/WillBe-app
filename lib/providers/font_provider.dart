import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// ═══════════════════════════════════════════════════════════════
/// 🔤 Provider التحكم في الخط وحجمه
/// ───────────────────────────────────────────────────────────────
/// بيخزن اختيار المستخدم (نوع الخط + حجمه) في shared_preferences
/// عشان يفضل محفوظ بعد إغلاق التطبيق.
/// ═══════════════════════════════════════════════════════════════
class FontProvider with ChangeNotifier {
  static const String _fontKey = 'selected_font_family';
  static const String _scaleKey = 'selected_font_scale';

  static const String defaultFont = 'Cairo';
  static const double defaultScale = 1.0;

  // الخطوط العربية المتاحة
  static const List<String> availableFonts = [
    'Cairo',
    'Tajawal',
    'Almarai',
    'IBM Plex Sans Arabic',
    'Alexandria',
    'El Messiri',
    'Amiri',
    'Noto Sans Arabic', // روح Roboto بالعربي
    'Roboto',           // خط AppSheet (لاتيني - للأرقام والإنجليزي)
  ];

  String _fontFamily = defaultFont;
  double _fontScale = defaultScale;

  String get fontFamily => _fontFamily;
  double get fontScale => _fontScale;

  // التحميل من التخزين عند بدء التطبيق
  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _fontFamily = prefs.getString(_fontKey) ?? defaultFont;
      _fontScale = prefs.getDouble(_scaleKey) ?? defaultScale;
      notifyListeners();
    } catch (_) {
      // لو فشل التحميل، نستخدم الافتراضي
    }
  }

  // تغيير الخط
  Future<void> setFontFamily(String fontFamily) async {
    _fontFamily = fontFamily;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_fontKey, fontFamily);
    } catch (_) {}
  }

  // تغيير حجم الخط
  Future<void> setFontScale(double scale) async {
    _fontScale = scale;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setDouble(_scaleKey, scale);
    } catch (_) {}
  }

  // إعادة الضبط للافتراضي
  Future<void> reset() async {
    _fontFamily = defaultFont;
    _fontScale = defaultScale;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_fontKey);
      await prefs.remove(_scaleKey);
    } catch (_) {}
  }
}
