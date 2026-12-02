import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/theme_provider.dart';
import '../services/api_service.dart';

/// ═══════════════════════════════════════════════════════════════
/// 🕘 سجل تعديلات طفل بعينه (للأدمن) — من سجل مراجعة النظام
///    مُصفّى على هذا الطفل فقط: إضافته، تعديلاته، تحويلاته.
/// ═══════════════════════════════════════════════════════════════
class ChildAuditScreen extends StatefulWidget {
  final int childId;
  final String childName;

  const ChildAuditScreen({
    super.key,
    required this.childId,
    required this.childName,
  });

  @override
  State<ChildAuditScreen> createState() => _ChildAuditScreenState();
}

const _indigo = Color(0xFF6366F1);
const _violet = Color(0xFF8B5CF6);
const _gold = Color(0xFFC9A227);
const _red = Color(0xFFC93B3B);
const _green = Color(0xFF159A66);

const _actionLabels = <String, (String, Color, IconData)>{
  'Add': ('إضافة', _green, Icons.add_circle_rounded),
  'Update': ('تعديل', _gold, Icons.edit_rounded),
  'Delete': ('حذف', _red, Icons.delete_rounded),
};

const _fieldLabels = <String, String>{
  'FullNameArabic': 'اسم الطفل',
  'FullNameEnglish': 'الاسم بالإنجليزية',
  'NationalID': 'الرقم القومي',
  'birthDate': 'تاريخ الميلاد',
  'Branch': 'الفرع',
  'FatherName': 'اسم الأب',
  'FatherMobile1': 'هاتف الأب',
  'FatherMobile2': 'هاتف الأب ٢',
  'MotherName': 'اسم الأم',
  'MotherMobile1': 'هاتف الأم',
  'MotherMobile2': 'هاتف الأم ٢',
  'ResidenceAddress': 'العنوان',
  'Notes': 'ملاحظات',
  'Allergies': 'حساسية',
  'Status': 'الحالة',
  'FromBranch': 'من فرع',
  'ToBranch': 'إلى فرع',
  'NewClassID': 'الفصل الجديد',
  'ClosedEnrollments': 'تسجيلات أُغلقت',
};

class _ChildAuditScreenState extends State<ChildAuditScreen> {
  List<dynamic> _rows = [];
  bool _loading = true;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final res = await ApiService.get(
          'system/audit-logs?table=tbl_Child&recordId=${widget.childId}');
      if (res is List && mounted) {
        setState(() {
          _rows = res;
          _loading = false;
        });
        return;
      }
    } catch (_) {}
    if (mounted) {
      setState(() {
        _loading = false;
        _failed = true;
      });
    }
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

  String _valueText(dynamic v) {
    if (v == null) return '—';
    if (v is bool) return v ? 'نعم' : 'لا';
    final s = v.toString().trim();
    return s.isEmpty ? '—' : s;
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
    return '$date • ${h.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')} $period';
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
        elevation: 0,
        foregroundColor: Colors.white,
        toolbarHeight: 78,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.only(
              bottomLeft: Radius.circular(30), bottomRight: Radius.circular(30)),
        ),
        flexibleSpace: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [_indigo, _violet],
            ),
            borderRadius: BorderRadius.only(
                bottomLeft: Radius.circular(30),
                bottomRight: Radius.circular(30)),
          ),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('سجل تعديلات الطفل',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            Text(widget.childName,
                style: const TextStyle(fontSize: 11.5, color: Colors.white70),
                maxLines: 1,
                overflow: TextOverflow.ellipsis),
          ],
        ),
        actions: [
          IconButton(
            onPressed: _load,
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'تحديث',
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: _indigo))
          : _failed
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.cloud_off_rounded, size: 46, color: sub),
                      const SizedBox(height: 10),
                      Text('تعذر تحميل السجل',
                          style: TextStyle(fontSize: 14, color: text)),
                      const SizedBox(height: 8),
                      OutlinedButton(
                          onPressed: _load, child: const Text('إعادة المحاولة')),
                    ],
                  ),
                )
              : _rows.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.history_rounded, size: 46, color: sub),
                          const SizedBox(height: 10),
                          Text('لا توجد حركات مسجلة لهذا الطفل بعد',
                              style: TextStyle(fontSize: 13.5, color: sub)),
                        ],
                      ),
                    )
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                      children: [
                        Text('${_rows.length} حركة مسجلة',
                            style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.bold,
                                color: sub)),
                        const SizedBox(height: 10),
                        ..._rows.map((r) => _entryCard(
                            Map<String, dynamic>.from(r as Map),
                            card: card,
                            text: text,
                            sub: sub)),
                      ],
                    ),
    );
  }

  Widget _entryCard(Map<String, dynamic> row,
      {required Color card, required Color text, required Color sub}) {
    final action = (row['ActionType'] ?? '').toString();
    final (actionLabel, actionColor, actionIcon) =
        _actionLabels[action] ?? (action, _indigo, Icons.history_rounded);
    final newVals = _decode(row['NewValues']);
    final oldVals = _decode(row['OldValues']);
    final editor =
        (newVals['_editor'] ?? oldVals['_editor'] ?? 'غير معروف').toString();
    final isTransfer = newVals['_transfer'] == true;

    final hasOldSnapshot =
        oldVals.keys.where((k) => !k.startsWith('_')).isNotEmpty;
    final detailRows = <(String, String, String?)>[];
    final keys = <String>{
      ...oldVals.keys,
      ...newVals.keys,
    }.where((k) => !k.startsWith('_')).toList();
    for (final k in keys) {
      final label = _fieldLabels[k] ?? k;
      final oldT = _valueText(oldVals[k]);
      final newT = _valueText(newVals[k]);
      if (action == 'Add' || (action == 'Update' && !hasOldSnapshot)) {
        if (newVals.containsKey(k)) detailRows.add((label, newT, null));
      } else if (action == 'Delete') {
        if (oldVals.containsKey(k)) detailRows.add((label, oldT, null));
      } else {
        if (oldT != newT) detailRows.add((label, newT, oldT));
      }
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: card,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: actionColor.withOpacity(0.13),
                  shape: BoxShape.circle,
                ),
                child: Icon(actionIcon, color: actionColor, size: 18),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isTransfer ? 'تحويل بين الفروع' : actionLabel,
                      style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.bold,
                          color: text),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'بواسطة: $editor • ${_formatTime(row['Timestamp'])}',
                      style: TextStyle(fontSize: 11.5, color: sub),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                decoration: BoxDecoration(
                  color: actionColor.withOpacity(0.13),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(actionLabel,
                    style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: actionColor)),
              ),
            ],
          ),
          if (detailRows.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
              decoration: BoxDecoration(
                color: sub.withOpacity(0.06),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                children: detailRows
                    .map((d) => Padding(
                          padding: const EdgeInsets.only(top: 4, bottom: 4),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              SizedBox(
                                width: 108,
                                child: Text(d.$1,
                                    style:
                                        TextStyle(fontSize: 11.5, color: sub)),
                              ),
                              Expanded(
                                child: d.$3 == null
                                    ? Text(d.$2,
                                        style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                            color: text))
                                    : Wrap(
                                        crossAxisAlignment:
                                            WrapCrossAlignment.center,
                                        spacing: 6,
                                        runSpacing: 4,
                                        children: [
                                          Text(d.$3!,
                                              style: const TextStyle(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w600,
                                                  color: _red)),
                                          const Icon(Icons.arrow_back_rounded,
                                              size: 13, color: _gold),
                                          Text(d.$2,
                                              style: const TextStyle(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w600,
                                                  color: _green)),
                                        ],
                                      ),
                              ),
                            ],
                          ),
                        ))
                    .toList(),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
