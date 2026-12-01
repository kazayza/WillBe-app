import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/theme_provider.dart';
import '../services/profile_service.dart';

/// ═══════════════════════════════════════════════════════════════
/// 🗓️ سجل حضوري الكامل — حضور الموظف شهرًا بشهر (من «ملفي»):
///    تنقل بين الشهور، إحصاءات الشهر، وحالة كل يوم فيه.
/// ═══════════════════════════════════════════════════════════════
class MyAttendanceScreen extends StatefulWidget {
  final int empId;

  const MyAttendanceScreen({super.key, required this.empId});

  @override
  State<MyAttendanceScreen> createState() => _MyAttendanceScreenState();
}

const _blue = Color(0xFF3B82F6);
const _blueDark = Color(0xFF1D4ED8);
const _gold = Color(0xFFF59E0B);
const _red = Color(0xFFEF4444);
const _green = Color(0xFF10B981);
const _gray = Color(0xFF6B7280);

const _weekdays = [
  'الاثنين',
  'الثلاثاء',
  'الأربعاء',
  'الخميس',
  'الجمعة',
  'السبت',
  'الأحد'
];
const _monthNames = [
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

class _MyAttendanceScreenState extends State<MyAttendanceScreen> {
  late int _year;
  late int _month;
  Map<String, dynamic>? _data;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _year = now.year;
    _month = now.month;
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final d =
          await ProfileService.attendance(widget.empId, _year, _month);
      if (mounted) {
        setState(() {
          _data = d;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = ProfileService.errorMessage(e);
          _loading = false;
        });
      }
    }
  }

  bool get _isCurrentMonth {
    final now = DateTime.now();
    return _year == now.year && _month == now.month;
  }

  void _shift(int delta) {
    var m = _month + delta;
    var y = _year;
    while (m < 1) {
      m += 12;
      y--;
    }
    while (m > 12) {
      m -= 12;
      y++;
    }
    // لا مستقبل
    final now = DateTime.now();
    if (y > now.year || (y == now.year && m > now.month)) return;
    setState(() {
      _year = y;
      _month = m;
    });
    _load();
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
        title: const Text('سجل حضوري', style: TextStyle(fontSize: 16)),
        flexibleSpace: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(colors: [_blue, _blueDark]),
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // تنقل الشهور
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            decoration: BoxDecoration(
              color: card,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: [
                IconButton(
                  onPressed: () => _shift(-1),
                  icon: const Icon(Icons.chevron_right_rounded),
                  color: _blueDark,
                  tooltip: 'الشهر السابق',
                ),
                Expanded(
                  child: Text(
                    '${_monthNames[_month - 1]} $_year',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.bold,
                        color: text),
                  ),
                ),
                IconButton(
                  onPressed: _isCurrentMonth ? null : () => _shift(1),
                  icon: const Icon(Icons.chevron_left_rounded),
                  color: _isCurrentMonth ? sub.withOpacity(0.4) : _blueDark,
                  tooltip: 'الشهر التالي',
                ),
              ],
            ),
          ),
          const SizedBox(height: 13),
          if (_loading)
            const Padding(
              padding: EdgeInsets.only(top: 60),
              child: Center(child: CircularProgressIndicator(color: _blue)),
            )
          else if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 40),
              child: Column(
                children: [
                  Text(_error!,
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 13, color: sub)),
                  const SizedBox(height: 12),
                  OutlinedButton(
                    onPressed: _load,
                    child: const Text('إعادة المحاولة'),
                  ),
                ],
              ),
            )
          else
            _monthBody(card: card, text: text, sub: sub),
        ],
      ),
    );
  }

  Widget _monthBody(
      {required Color card, required Color text, required Color sub}) {
    final d = _data!;
    final days = ((d['days'] as List?) ?? [])
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList()
        .reversed
        .toList();
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: card,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _stat('${d['present']}', 'يوم حضور', _green),
              _stat('${d['lateCount']}', 'مرة تأخير', _gold),
              _stat('${d['absentDays']}', 'يوم غياب', _red),
              _stat('${d['leaveDays']}', 'يوم إجازة', _blue),
            ],
          ),
          if (((d['lateMinutes'] as num?)?.toInt() ?? 0) > 0)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                  'إجمالي دقائق التأخير هذا الشهر: ${d['lateMinutes']} دقيقة',
                  style: TextStyle(fontSize: 11.5, color: sub)),
            ),
          const SizedBox(height: 10),
          const Divider(height: 1),
          if (days.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: Text('لا توجد أيام مسجلة في هذا الشهر بعد',
                  style: TextStyle(fontSize: 12.5, color: sub)),
            )
          else
            ...days.map((r) {
              final dt = DateTime.tryParse((r['date'] ?? '').toString());
              final wd = dt != null ? _weekdays[dt.weekday - 1] : '';
              final (label, color) = switch (r['kind']) {
                'present' => (
                    '${r['checkIn'] ?? ''} — ${r['checkOut'] ?? 'لم ينصرف'}',
                    _green
                  ),
                'leave' => ('إجازة: ${r['leaveType'] ?? ''}', _blue),
                'off' => ('راحة أسبوعية أو عطلة', _gray),
                'today' => ('اليوم — لم تسجل بعد', _gold),
                _ => ('غياب', _red),
              };
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  children: [
                    SizedBox(
                      width: 118,
                      child: Text('$wd ${r['date']}',
                          style: TextStyle(fontSize: 11.5, color: sub)),
                    ),
                    Expanded(
                      child: Text(label,
                          style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: color)),
                    ),
                    if (r['kind'] == 'present' &&
                        ((r['lateMinutes'] as num?)?.toInt() ?? 0) > 0)
                      Text('تأخير ${r['lateMinutes']} د',
                          style: const TextStyle(fontSize: 11, color: _gold)),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }

  Widget _stat(String value, String label, Color color) {
    return Expanded(
      child: Column(
        children: [
          Text(value,
              style: TextStyle(
                  fontSize: 19, fontWeight: FontWeight.bold, color: color)),
          const SizedBox(height: 2),
          Text(label, style: const TextStyle(fontSize: 10.5, color: _gray)),
        ],
      ),
    );
  }
}
