import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'mic_speech_button.dart';

/// ═══════════════════════════════════════════════════════════════
/// 🔍 حقل بحث عن موظف — بحث يدوي + ميكروفون + قائمة نتائج منسدلة
/// ───────────────────────────────────────────────────────────────
/// بديل للـ Autocomplete لأن الميكروفون (Speech-to-Text) بيكتب
/// النص برمجياً، والـ Autocomplete مش بيرصد التغييرات البرمجية.
/// ده حقل عادي مع listener على الـ controller، فبيشتغل مع الكتابة
/// اليدوية والميكروفون الاتنين.
/// ═══════════════════════════════════════════════════════════════
class EmployeeSearchField extends StatefulWidget {
  final List<dynamic> employees; // الموظفين النشطين
  final Color accentColor; // لون التمييز (أحمر للخصم / أخضر للإضافة / برتقالي للإشراف)
  final bool isDark;
  final ValueChanged<Map<String, dynamic>> onSelected;

  const EmployeeSearchField({
    super.key,
    required this.employees,
    required this.accentColor,
    required this.isDark,
    required this.onSelected,
  });

  @override
  State<EmployeeSearchField> createState() => _EmployeeSearchFieldState();
}

class _EmployeeSearchFieldState extends State<EmployeeSearchField> {
  final TextEditingController _controller = TextEditingController();
  final FocusNode _focusNode = FocusNode();

  List<Map<String, dynamic>> _results = [];
  bool _showResults = false;

  @override
  void initState() {
    super.initState();
    // أي تغيير في النص (يدوي أو من الميكروفون) → إعادة الفلترة
    _controller.addListener(_onTextChanged);
    _focusNode.addListener(() {
      if (_focusNode.hasFocus && _controller.text.isNotEmpty) {
        setState(() => _showResults = true);
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  // تطبيع عربي للبحث من غير همزات
  String _normalizeArabic(String text) {
    if (text.isEmpty) return text;
    return text
        .replaceAll(RegExp(r'[أإآ]'), 'ا')
        .replaceAll('ة', 'ه')
        .replaceAll('ى', 'ي')
        .replaceAll(RegExp(r'[ًٌٍَُِّْ]'), '')
        .toLowerCase();
  }

  void _onTextChanged() {
    final query = _controller.text.trim();
    if (!mounted) return;

    setState(() {
      if (query.isEmpty) {
        _results = [];
        _showResults = false;
        return;
      }
      final q = _normalizeArabic(query);
      _results = widget.employees
          .map<Map<String, dynamic>>((e) => Map<String, dynamic>.from(e))
          .where((e) {
        final name = _normalizeArabic((e['empName'] ?? '').toString());
        final job = _normalizeArabic((e['job'] ?? '').toString());
        return name.contains(q) || job.contains(q);
      }).toList();
      _showResults = true;
    });
  }

  void _selectEmployee(Map<String, dynamic> emp) {
    widget.onSelected(emp);
    // مسح الحقل وإخفاء القائمة
    _controller.clear();
    setState(() => _showResults = false);
    FocusScope.of(context).unfocus();
    HapticFeedback.selectionClick();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // حقل البحث
        TextField(
          controller: _controller,
          focusNode: _focusNode,
          style: TextStyle(
            fontSize: 15,
            color: widget.isDark ? Colors.white : Colors.black87,
          ),
          decoration: InputDecoration(
            hintText: 'ابحث واختر الموظف...',
            prefixIcon: Icon(
              Icons.person_search_rounded,
              color: widget.accentColor,
            ),
            suffixIcon: MicSpeechButton(
              controller: _controller,
              isDark: widget.isDark,
            ),
            filled: true,
            fillColor: widget.isDark ? const Color(0xFF1E1E2E) : Colors.white,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: Colors.grey.shade300),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: Colors.grey.shade300),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: widget.accentColor, width: 2),
            ),
          ),
        ),

        // قائمة النتائج (منسدلة تحت الحقل)
        if (_showResults) ...[
          const SizedBox(height: 6),
          Container(
            constraints: const BoxConstraints(maxHeight: 220),
            decoration: BoxDecoration(
              color: widget.isDark ? const Color(0xFF252836) : Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: widget.accentColor.withOpacity(0.3),
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.1),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: _results.isEmpty
                ? Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(
                      'لا يوجد موظفين مطابقين',
                      style: TextStyle(color: Colors.grey[500], fontSize: 13),
                    ),
                  )
                : ListView.builder(
                    shrinkWrap: true,
                    itemCount: _results.length,
                    itemBuilder: (context, index) {
                      final emp = _results[index];
                      return ListTile(
                        dense: true,
                        leading: CircleAvatar(
                          radius: 16,
                          backgroundColor: widget.accentColor.withOpacity(0.15),
                          child: Text(
                            (emp['empName'] ?? '?').toString().isNotEmpty
                                ? (emp['empName'] ?? '?').toString()[0].toUpperCase()
                                : '?',
                            style: TextStyle(
                              color: widget.accentColor,
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                            ),
                          ),
                        ),
                        title: Text(
                          emp['empName'] ?? '',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: widget.isDark ? Colors.white : Colors.black87,
                          ),
                        ),
                        subtitle: emp['job'] != null
                            ? Text(
                                emp['job'],
                                style: const TextStyle(fontSize: 11, color: Colors.grey),
                              )
                            : null,
                        onTap: () => _selectEmployee(emp),
                      );
                    },
                  ),
          ),
        ],
      ],
    );
  }
}
