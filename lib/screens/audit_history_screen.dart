import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/theme_provider.dart';
import '../services/api_service.dart';

/// ═══════════════════════════════════════════════════════════════
/// 📋 سجل المراجعة — تعديلات جهة بعينها (طفل/موظف) من tbl_AuditLog
///    خط زمني من اليمين لليسار: من عدّل ومتى، وكل حقل تغيّر
///    بقيمته قبل التعديل وبعده.
/// ═══════════════════════════════════════════════════════════════
class AuditHistoryScreen extends StatefulWidget {
  final String table; // tbl_Child | tbl_empolyee
  final int recordId;
  final String entityName;

  const AuditHistoryScreen({
    super.key,
    required this.table,
    required this.recordId,
    required this.entityName,
  });

  @override
  State<AuditHistoryScreen> createState() => _AuditHistoryScreenState();
}

const _navy = Color(0xFF16233F);
const _gold = Color(0xFFC9A227);
const _red = Color(0xFFC93B3B);
const _green = Color(0xFF159A66);

const _fieldLabels = <String, Map<String, String>>{
  'tbl_Child': {
    'FullNameArabic': 'الاسم',
    'Branch': 'الفرع',
    'FatherName': 'اسم الأب',
    'FatherMobile1': 'هاتف الأب',
    'MotherName': 'اسم الأم',
    'MotherMobile1': 'هاتف الأم',
    'ResidenceAddress': 'العنوان',
    'Notes': 'ملاحظات',
    'Allergies': 'حساسية',
  },
  'tbl_empolyee': {
    'empName': 'الاسم',
    'mobile1': 'الهاتف',
    'mobile2': 'هاتف إضافي',
    'email': 'البريد الإلكتروني',
    'job': 'الوظيفة',
    'BranchID': 'الفرع',
    'empstatus': 'الحالة',
    'notes': 'ملاحظات',
    'CanMobileCheckin': 'التسجيل من الهاتف',
    'ExemptFromLocation': 'معفى من شرط الموقع',
    'ExemptFromAttendance': 'معفى من الحضور',
    'DeviceReset': 'إعادة تعيين الهاتف',
  },
};

class _Change {
  final String label;
  final String oldText;
  final String newText;
  const _Change(this.label, this.oldText, this.newText);
}

class _AuditHistoryScreenState extends State<AuditHistoryScreen> {
  List<dynamic> _rows = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final res = await ApiService.get(
          'system/audit-logs?table=${widget.table}&recordId=${widget.recordId}');
      if (res is List) {
        if (mounted) {
          setState(() {
            _rows = res;
            _loading = false;
          });
        }
        return;
      }
    } catch (_) {}
    if (mounted) setState(() => _loading = false);
  }

  Map<String, dynamic> _decode(dynamic raw) {
    if (raw is Map) return Map<String, dynamic>.from(raw);
    if (raw is String && raw.isNotEmpty) {
      try {
        final d = jsonDecode(raw);
        if (d is Map) return Map<String, dynamic>.from(d);
      } catch (_) {}
    }
    return {};
  }

  String _valueText(String key, dynamic v) {
    if (v == null) return '—';
    if (key == 'empstatus') {
      if (v == true || v == 1 || v == '1') return 'نشط';
      if (v == false || v == 0 || v == '0') return 'غير نشط';
    }
    if (v is bool) return v ? 'نعم' : 'لا';
    final s = v.toString().trim();
    return s.isEmpty ? '—' : s;
  }

  List<_Change> _changesFor(Map<String, dynamic> row) {
    final labels = _fieldLabels[widget.table] ?? const {};
    final newVals = _decode(row['NewValues']);
    final oldVals = _decode(row['OldValues']);
    final out = <_Change>[];
    // كل الحقول المسجلة في أيٍّ من اللقطتين — حتى بلا لقطة قديمة
    // (كإضافة جديدة أو تغيير حقوق) تظهر القيم ولا تختفي الحركة
    final keys = <String>{
      ...oldVals.keys,
      ...newVals.keys,
    }.where((k) => !k.startsWith('_'));
    for (final key in keys) {
      final label = labels[key] ?? key;
      final inOld = oldVals.containsKey(key);
      final inNew = newVals.containsKey(key);
      final oldT = inOld ? _valueText(key, oldVals[key]) : '—';
      final newT = inNew ? _valueText(key, newVals[key]) : '—';
      if (!inOld && inNew) {
        out.add(_Change(label, '—', newT));
      } else if (oldT != newT) {
        out.add(_Change(label, oldT, newT));
      }
    }
    return out;
  }

  String _formatTime(dynamic raw) {
    final dt = DateTime.tryParse((raw ?? '').toString());
    if (dt == null) return (raw ?? '').toString();
    final date =
        '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';
    var h = dt.hour;
    final period = h >= 12 ? 'م' : 'ص';
    h = h % 12;
    if (h == 0) h = 12;
    final time =
        '${h.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')} $period';
    return '$date • $time';
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Provider.of<ThemeProvider>(context).isDark;
    final bg = isDark ? const Color(0xFF0E1420) : const Color(0xFFF2F4F9);
    final card = isDark ? const Color(0xFF1A2438) : Colors.white;
    final text = isDark ? Colors.white : const Color(0xFF1F2937);
    final sub = isDark ? const Color(0xFF9DB0CC) : const Color(0xFF5A6B8A);

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: _navy,
        foregroundColor: Colors.white,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('سجل المراجعة', style: TextStyle(fontSize: 16)),
            Text(widget.entityName,
                style: const TextStyle(fontSize: 11, color: Colors.white70)),
          ],
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: _navy))
          : _rows.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(32),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.history_rounded, size: 56, color: sub),
                        const SizedBox(height: 14),
                        Text('لا توجد تعديلات مسجلة بعد',
                            style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.bold,
                                color: text)),
                        const SizedBox(height: 6),
                        Text(
                          'يبدأ التسجيل من أول تعديل قادم على هذا الملف، وسيظهر هنا من عدّل ومتى وماذا غيّر.',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 12, color: sub),
                        ),
                      ],
                    ),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 18, 16, 18),
                  itemCount: _rows.length,
                  itemBuilder: (context, i) {
                    final row = Map<String, dynamic>.from(_rows[i] as Map);
                    final newVals = _decode(row['NewValues']);
                    final editor =
                        (newVals['_editor'] ?? 'غير معروف').toString();
                    final changes = _changesFor(row);
                    final isLast = i == _rows.length - 1;

                    return IntrinsicHeight(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // الخط الزمني — في بداية الصف (اليمين في العربية)
                          SizedBox(
                            width: 26,
                            child: Column(
                              children: [
                                Container(
                                  width: 26,
                                  height: 26,
                                  decoration: BoxDecoration(
                                    color: _navy,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                        color: _gold, width: 2),
                                  ),
                                  child: const Icon(Icons.edit_rounded,
                                      size: 12, color: Colors.white),
                                ),
                                if (!isLast)
                                  Expanded(
                                    child: Container(
                                      width: 2,
                                      color: isDark
                                          ? const Color(0xFF2A3850)
                                          : const Color(0xFFD7DEEB),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          // بطاقة التعديل
                          Expanded(
                            child: Container(
                              margin: EdgeInsets.only(bottom: isLast ? 0 : 14),
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: card,
                                borderRadius: BorderRadius.circular(16),
                                boxShadow: isDark
                                    ? null
                                    : [
                                        BoxShadow(
                                          color: Colors.black.withOpacity(0.05),
                                          blurRadius: 8,
                                          offset: const Offset(0, 3),
                                        ),
                                      ],
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          'تعديل بواسطة: $editor',
                                          style: TextStyle(
                                              fontSize: 13.5,
                                              fontWeight: FontWeight.bold,
                                              color: text),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 9, vertical: 3),
                                    decoration: BoxDecoration(
                                      color: _gold.withOpacity(0.16),
                                      borderRadius:
                                          BorderRadius.circular(999),
                                    ),
                                    child: Text(
                                      _formatTime(row['Timestamp']),
                                      style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w600,
                                          color: text),
                                    ),
                                  ),
                                  if (changes.isEmpty)
                                    Padding(
                                      padding: const EdgeInsets.only(top: 10),
                                      child: Text(
                                        'حُفظ التعديل دون تغيير في الحقول المتعقبة',
                                        style: TextStyle(
                                            fontSize: 12, color: sub),
                                      ),
                                    )
                                  else
                                    ...changes.map((c) => _changeBlock(c,
                                        text: text, sub: sub)),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
    );
  }

  Widget _changeBlock(_Change c,
      {required Color text, required Color sub}) {
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(c.label,
              style: TextStyle(
                  fontSize: 12, fontWeight: FontWeight.bold, color: sub)),
          const SizedBox(height: 5),
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 6,
            runSpacing: 6,
            children: [
              _valueChip(c.oldText, _red),
              const Icon(Icons.arrow_back_rounded, size: 15, color: _gold),
              _valueChip(c.newText, _green),
            ],
          ),
        ],
      ),
    );
  }

  Widget _valueChip(String value, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.10),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withOpacity(0.35)),
      ),
      child: Text(
        value,
        style: TextStyle(
            fontSize: 12.5, fontWeight: FontWeight.w600, color: color),
      ),
    );
  }
}
