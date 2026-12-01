import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/theme_provider.dart';

/// ═══════════════════════════════════════════════════════════════
/// 💰 مرتباتي — تاريخ المرتبات المعتمدة للموظف (من «ملفي»).
///    كل صف: الشهر، الصافي، الأساسي، وفرقه عن الشهر الذي قبله
///    (زاد / قل / ثابت). المرتبات المسودة لا تصل إلى هنا أصلًا.
/// ═══════════════════════════════════════════════════════════════
class MyPayslipsScreen extends StatelessWidget {
  final List<Map<String, dynamic>> payslips;

  const MyPayslipsScreen({super.key, required this.payslips});

  static const _blue = Color(0xFF3B82F6);
  static const _blueDark = Color(0xFF1D4ED8);
  static const _green = Color(0xFF10B981);
  static const _red = Color(0xFFEF4444);
  static const _gray = Color(0xFF6B7280);

  static const _monthNames = [
    'يناير',
    'فبراير',
    'مارس',
    'أبريل',
    'مايو',
    'يونيو',
    'يوليو',
    'أغسطس',
    'سبتمبر',
    'أكتوبر',
    'نوفمبر',
    'ديسمبر'
  ];

  static String _fmtNum(num v) {
    final neg = v < 0;
    var s = v.abs().round().toString();
    final buf = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) buf.write(',');
      buf.write(s[i]);
    }
    return '${neg ? '-' : ''}$buf';
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Provider.of<ThemeProvider>(context).isDark;
    final bg = isDark ? const Color(0xFF1A1A2E) : const Color(0xFFF5F6FA);
    final card = isDark ? const Color(0xFF252836) : Colors.white;
    final text = isDark ? Colors.white : const Color(0xFF1F2937);
    final sub = isDark ? Colors.grey[400]! : _gray;

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        foregroundColor: Colors.white,
        title: const Text('مرتباتي', style: TextStyle(fontSize: 16)),
        flexibleSpace: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(colors: [_blue, _blueDark]),
          ),
        ),
      ),
      body: payslips.isEmpty
          ? Center(
              child: Text('لا توجد مرتبات معتمدة بعد',
                  style: TextStyle(fontSize: 13.5, color: sub)),
            )
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  'تظهر المرتبات المعتمدة فقط — آخر ${payslips.length} مرتبًا',
                  style: TextStyle(fontSize: 11.5, color: sub),
                ),
                const SizedBox(height: 10),
                for (var i = 0; i < payslips.length; i++)
                  _row(context, i, card: card, text: text, sub: sub),
              ],
            ),
    );
  }

  Widget _row(BuildContext context, int i,
      {required Color card, required Color text, required Color sub}) {
    final p = payslips[i];
    final net = (p['net'] as num?)?.toDouble() ?? 0;
    final base = (p['baseSalary'] as num?)?.toDouble() ?? 0;
    final monthName = _monthNames[((p['month'] as num?)?.toInt() ?? 1) - 1];
    // الفرق عن الشهر الأقدم التالي في القائمة
    double? delta;
    if (i + 1 < payslips.length) {
      delta = net - ((payslips[i + 1]['net'] as num?)?.toDouble() ?? 0);
    }
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: card,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: _blue.withOpacity(0.1),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(Icons.payments_rounded, color: _blue, size: 23),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('$monthName ${p['year']}',
                    style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.bold,
                        color: text)),
                const SizedBox(height: 2),
                Text('الأساسي ${_fmtNum(base)} ج',
                    style: TextStyle(fontSize: 11.5, color: sub)),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text('${_fmtNum(net)} ج',
                  style: TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.bold,
                      color: text)),
              if (delta != null) ...[
                const SizedBox(height: 3),
                _deltaChip(delta),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _deltaChip(double delta) {
    if (delta > 0) {
      return _chip(Icons.trending_up_rounded, 'زاد ${_fmtNum(delta)} ج', _green);
    }
    if (delta < 0) {
      return _chip(
          Icons.trending_down_rounded, 'قل ${_fmtNum(-delta)} ج', _red);
    }
    return _chip(Icons.trending_flat_rounded, 'نفس الشهر الماضي', _gray);
  }

  Widget _chip(IconData icon, String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 4),
          Text(label,
              style: TextStyle(
                  fontSize: 10.5, fontWeight: FontWeight.bold, color: color)),
        ],
      ),
    );
  }
}
