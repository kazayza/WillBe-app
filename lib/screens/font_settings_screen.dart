import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../providers/font_provider.dart';
import '../providers/theme_provider.dart';

/// ═══════════════════════════════════════════════════════════════
/// 🔤 شاشة إعدادات الخط والحجم
///    - اختيار الخط من قائمة خطوط عربية
///    - معاينة حية (Live Preview)
///    - التحكم في حجم الخط
/// ═══════════════════════════════════════════════════════════════
class FontSettingsScreen extends StatefulWidget {
  const FontSettingsScreen({super.key});

  @override
  State<FontSettingsScreen> createState() => _FontSettingsScreenState();
}

class _FontSettingsScreenState extends State<FontSettingsScreen> {
  @override
  Widget build(BuildContext context) {
    final isDark = Provider.of<ThemeProvider>(context).isDark;
    final fontProvider = Provider.of<FontProvider>(context);

    final bg = isDark ? const Color(0xFF0F0F1E) : const Color(0xFFF5F7FA);
    final cardColor = isDark ? const Color(0xFF1E1E2E) : Colors.white;
    final textColor = isDark ? Colors.white : const Color(0xFF1F2937);

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        elevation: 0,
        backgroundColor: Colors.transparent,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new_rounded, color: textColor),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'إعدادات الخط والحجم',
          style: TextStyle(color: textColor, fontWeight: FontWeight.bold),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // ═══════════ معاينة حية ═══════════
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF6366F1), Color(0xFF8B5CF6)],
              ),
              borderRadius: BorderRadius.circular(24),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'معاينة حية',
                  style: TextStyle(
                    color: Colors.white.withOpacity(0.8),
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'مرحباً بكم في حضانة ويل بي',
                  style: GoogleFonts.getFont(
                    fontProvider.fontFamily,
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  'الأطفال هم مستقبلنا، ونحن نعتني بهم بعناية فائقة. هذا نص تجريبي لتوضيح شكل الخط والحجم المختار.',
                  style: GoogleFonts.getFont(
                    fontProvider.fontFamily,
                    color: Colors.white.withOpacity(0.9),
                    fontSize: 14,
                    height: 1.6,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  'الأرقام: 0123456789 - ٩٨٧٦٥٤٣٢١٠',
                  style: GoogleFonts.getFont(
                    fontProvider.fontFamily,
                    color: Colors.white.withOpacity(0.8),
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 20),

          // ═══════════ حجم الخط ═══════════
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: cardColor,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.format_size_rounded, color: const Color(0xFF6366F1), size: 22),
                    const SizedBox(width: 10),
                    Text(
                      'حجم الخط',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: textColor),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                // أزرار الحجم
                Row(
                  children: [
                    _sizeOption(fontProvider, 0.85, 'صغير', 'A', textColor, isDark),
                    const SizedBox(width: 10),
                    _sizeOption(fontProvider, 1.0, 'متوسط', 'A', textColor, isDark),
                    const SizedBox(width: 10),
                    _sizeOption(fontProvider, 1.15, 'كبير', 'A', textColor, isDark),
                    const SizedBox(width: 10),
                    _sizeOption(fontProvider, 1.3, 'كبير جداً', 'A', textColor, isDark),
                  ],
                ),
                const SizedBox(height: 16),
                // Slider للتحكم الدقيق
                Row(
                  children: [
                    const Icon(Icons.text_decrease_rounded, color: Colors.grey),
                    Expanded(
                      child: Slider(
                        value: fontProvider.fontScale,
                        min: 0.8,
                        max: 1.5,
                        divisions: 14,
                        activeColor: const Color(0xFF6366F1),
                        label: '${(fontProvider.fontScale * 100).round()}%',
                        onChanged: (v) => fontProvider.setFontScale(v),
                      ),
                    ),
                    const Icon(Icons.text_increase_rounded, color: Colors.grey),
                  ],
                ),
                Center(
                  child: Text(
                    '${(fontProvider.fontScale * 100).round()}%',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: const Color(0xFF6366F1),
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 20),

          // ═══════════ قائمة الخطوط ═══════════
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: cardColor,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.font_download_rounded, color: const Color(0xFF6366F1), size: 22),
                    const SizedBox(width: 10),
                    Text(
                      'اختر الخط',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: textColor),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                ...FontProvider.availableFonts.map((font) {
                  final isSelected = fontProvider.fontFamily == font;
                  return _fontOption(font, isSelected, textColor, isDark, fontProvider);
                }),
              ],
            ),
          ),

          const SizedBox(height: 20),

          // ═══════════ إعادة الضبط ═══════════
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () => fontProvider.reset(),
              icon: const Icon(Icons.restart_alt_rounded),
              label: const Text('إعادة الضبط للافتراضي'),
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.grey,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
            ),
          ),
          const SizedBox(height: 30),
        ],
      ),
    );
  }

  // خيار حجم الخط
  Widget _sizeOption(
    FontProvider fontProvider,
    double scale,
    String label,
    String letter,
    Color textColor,
    bool isDark,
  ) {
    final isSelected = (fontProvider.fontScale - scale).abs() < 0.01;
    return Expanded(
      child: GestureDetector(
        onTap: () => fontProvider.setFontScale(scale),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 14),
          decoration: BoxDecoration(
            color: isSelected ? const Color(0xFF6366F1) : (isDark ? const Color(0xFF252836) : Colors.grey[100]),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: isSelected ? const Color(0xFF6366F1) : Colors.transparent,
            ),
          ),
          child: Column(
            children: [
              Text(
                letter,
                style: TextStyle(
                  fontSize: 14 + (scale - 0.85) * 20,
                  fontWeight: FontWeight.bold,
                  color: isSelected ? Colors.white : textColor,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                label,
                style: TextStyle(
                  fontSize: 11,
                  color: isSelected ? Colors.white : Colors.grey[600],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // خيار الخط
  Widget _fontOption(
    String font,
    bool isSelected,
    Color textColor,
    bool isDark,
    FontProvider fontProvider,
  ) {
    return GestureDetector(
      onTap: () => fontProvider.setFontFamily(font),
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: isSelected
              ? const Color(0xFF6366F1).withOpacity(0.1)
              : (isDark ? const Color(0xFF252836) : Colors.grey[50]),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isSelected ? const Color(0xFF6366F1) : Colors.transparent,
            width: 1.5,
          ),
        ),
        child: Row(
          children: [
            // اسم الخط بنفس خطه
            Expanded(
              child: Text(
                font,
                style: GoogleFonts.getFont(
                  font,
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                  color: textColor,
                ),
              ),
            ),
            // علامة الاختيار
            if (isSelected)
              const Icon(Icons.check_circle_rounded, color: Color(0xFF6366F1), size: 22)
            else
              Icon(Icons.circle_outlined, color: Colors.grey[400], size: 22),
          ],
        ),
      ),
    );
  }
}
