import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';
import '../providers/theme_provider.dart';
import '../services/api_service.dart';

/// ═══════════════════════════════════════════════════════════════
/// 🛡️ سجل مراجعة النظام (للأدمن فقط) — متابعة كل النظام:
///    من أضاف ومن عدّل ومن حذف، في الأطفال والموظفين والمستخدمين
///    والحضور والأذونات والإعدادات، من جدول tbl_AuditLog.
/// ═══════════════════════════════════════════════════════════════
class SystemAuditScreen extends StatefulWidget {
  const SystemAuditScreen({super.key});

  @override
  State<SystemAuditScreen> createState() => _SystemAuditScreenState();
}

const _navy = Color(0xFF4B5563);
const _gold = Color(0xFFC9A227);
const _red = Color(0xFFC93B3B);
const _green = Color(0xFF159A66);

const _tableLabels = <String, String>{
  'tbl_Child': 'الأطفال',
  'tbl_empolyee': 'الموظفون',
  'tbl_users': 'المستخدمون',
  'tbl_AttendanceLog': 'الحضور اليدوي',
  'tbl_PermissionRequest': 'الأذونات',
  'tbl_Branch': 'إعدادات الفروع',
  'tbl_OfficialHoliday': 'العطلات',
};

const _actionLabels = <String, (String, Color)>{
  'Add': ('إضافة', _green),
  'Update': ('تعديل', _gold),
  'Delete': ('حذف', _red),
};

const _fieldLabels = <String, String>{
  'FullNameArabic': 'اسم الطفل',
  'Branch': 'الفرع',
  'FatherName': 'اسم الأب',
  'FatherMobile1': 'هاتف الأب',
  'MotherName': 'اسم الأم',
  'MotherMobile1': 'هاتف الأم',
  'ResidenceAddress': 'العنوان',
  'Notes': 'ملاحظات',
  'Allergies': 'حساسية',
  'empName': 'اسم الموظف',
  'mobile1': 'الهاتف',
  'mobile2': 'هاتف إضافي',
  'email': 'البريد',
  'job': 'الوظيفة',
  'BranchID': 'الفرع',
  'empstatus': 'الحالة',
  'notes': 'ملاحظات',
  'UserName': 'اسم المستخدم',
  'FullName': 'الاسم الكامل',
  'Role': 'الصلاحية',
  'EmpID': 'الموظف المرتبط',
  'IsActive': 'الحالة',
  'PasswordChanged': 'تغيير كلمة المرور',
  'PermissionsChanged': 'تغيير الصلاحيات',
  'CanMobileCheckin': 'التسجيل من الهاتف',
  'ExemptFromLocation': 'معفى من الموقع',
  'ExemptFromAttendance': 'معفى من الحضور',
  'DeviceReset': 'إعادة تعيين الهاتف',
  'LogDate': 'التاريخ',
  'RequestDate': 'تاريخ الإذن',
  'CheckInTime': 'الحضور',
  'CheckOutTime': 'الانصراف',
  'ManualReason': 'سبب التسجيل اليدوي',
  'Method': 'الطريقة',
  'PermType': 'نوع الإذن',
  'Reason': 'السبب',
  'Decision': 'القرار',
  'HolidayDate': 'تاريخ العطلة',
  'HolidayName': 'اسم العطلة',
  'workStart': 'وقت الحضور',
  'workEnd': 'وقت الانصراف',
  'graceMinutes': 'سماح التأخير',
  'radiusMeters': 'نطاق التسجيل (متر)',
  'weeklyOffDays': 'الإجازة الأسبوعية',
  'latitude': 'خط العرض',
  'longitude': 'خط الطول',
};

class _SystemAuditScreenState extends State<SystemAuditScreen> {
  List<dynamic> _rows = [];
  bool _loading = true;
  String _table = 'all';
  String _action = 'all';

  bool get _isAdmin =>
      Provider.of<AuthProvider>(context, listen: false).user?.isAdmin ?? false;

  @override
  void initState() {
    super.initState();
    if (_isAdmin) _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final params = <String>[
        if (_table != 'all') 'table=$_table',
        if (_action != 'all') 'action=$_action',
      ];
      final res = await ApiService.get(
          'system/audit-logs${params.isEmpty ? '' : '?${params.join('&')}'}');
      if (res is List && mounted) {
        setState(() {
          _rows = res;
          _loading = false;
        });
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

  String _valueText(dynamic v) {
    if (v == null) return '—';
    if (v is bool) return v ? 'نعم' : 'لا';
    final s = v.toString().trim();
    if (s == 'manual') return 'تسجيل يدوي';
    if (s == 'mobile') return 'بالبصمة من الهاتف';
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
        flexibleSpace: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF4B5563), Color(0xFF6B7280)],
            ),
          ),
        ),
        title: const Text('سجل مراجعة النظام', style: TextStyle(fontSize: 16)),
        actions: [
          IconButton(
            onPressed: _load,
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'تحديث',
          ),
        ],
      ),
      body: !_isAdmin
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.lock_rounded, size: 52, color: sub),
                    const SizedBox(height: 12),
                    Text('هذه الشاشة للإدارة فقط',
                        style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                            color: text)),
                  ],
                ),
              ),
            )
          : Column(
              children: [
                Container(
                  color: card,
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            _chip('all', 'كل الجهات', _table, isDark, (v) {
                              setState(() => _table = v);
                              _load();
                            }),
                            ..._tableLabels.entries.map((e) => _chip(
                                  e.key,
                                  e.value,
                                  _table,
                                  isDark,
                                  (v) {
                                    setState(() => _table = v);
                                    _load();
                                  },
                                )),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            _chip('all', 'كل الحركات', _action, isDark, (v) {
                              setState(() => _action = v);
                              _load();
                            }),
                            ..._actionLabels.entries.map((e) => _chip(
                                  e.key,
                                  e.value.$1,
                                  _action,
                                  isDark,
                                  (v) {
                                    setState(() => _action = v);
                                    _load();
                                  },
                                )),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: _loading
                      ? const Center(
                          child: CircularProgressIndicator(color: _navy))
                      : _rows.isEmpty
                          ? Center(
                              child: Text('لا توجد حركات مسجلة بهذه التصفية',
                                  style: TextStyle(fontSize: 13, color: sub)),
                            )
                          : ListView.builder(
                              padding: const EdgeInsets.all(16),
                              itemCount: _rows.length,
                              itemBuilder: (context, i) => _entryCard(
                                Map<String, dynamic>.from(_rows[i] as Map),
                                card: card,
                                text: text,
                                sub: sub,
                              ),
                            ),
                ),
              ],
            ),
    );
  }

  Widget _chip(String key, String label, String current, bool isDark,
      void Function(String) onPick) {
    final selected = current == key;
    return Padding(
      padding: const EdgeInsets.only(left: 8),
      child: ChoiceChip(
        label: Text(label),
        selected: selected,
        onSelected: (_) => onPick(key),
        selectedColor: _navy,
        labelStyle: TextStyle(
          color: selected
              ? Colors.white
              : (isDark ? Colors.white70 : const Color(0xFF33415E)),
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
        backgroundColor: isDark ? const Color(0xFF232F49) : Colors.white,
        side: BorderSide(color: selected ? _navy : const Color(0xFFD7DEEB)),
      ),
    );
  }

  Widget _entryCard(Map<String, dynamic> row,
      {required Color card, required Color text, required Color sub}) {
    final action = (row['ActionType'] ?? '').toString();
    final (actionLabel, actionColor) =
        _actionLabels[action] ?? (action, _navy);
    final table = (row['TableName'] ?? '').toString();
    final tableLabel = _tableLabels[table] ?? table;
    final newVals = _decode(row['NewValues']);
    final oldVals = _decode(row['OldValues']);
    final editor = (newVals['_editor'] ?? oldVals['_editor'] ?? 'غير معروف')
        .toString();
    final recordId = row['RecordID'];

    // فروق الحقول: للإضافة القيم الجديدة، وللحذف القيم القديمة،
    // وللتعديل ما تغيّر فقط — فإن لم توجد لقطة قديمة تُعرض القيم
    // المسجلة كما هي دون مقارنة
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
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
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
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '$tableLabel${recordId != null ? ' • رقم $recordId' : ''}',
                  style: TextStyle(
                      fontSize: 13.5, fontWeight: FontWeight.bold, color: text),
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          Text(
            'بواسطة: $editor • ${_formatTime(row['Timestamp'])}',
            style: TextStyle(fontSize: 11.5, color: sub),
          ),
          if (detailRows.isNotEmpty) ...[
            const SizedBox(height: 8),
            ...detailRows.map((d) => Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: 108,
                        child: Text(d.$1,
                            style: TextStyle(fontSize: 11.5, color: sub)),
                      ),
                      Expanded(
                        child: d.$3 == null
                            ? Text(d.$2,
                                style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: text))
                            : Wrap(
                                crossAxisAlignment: WrapCrossAlignment.center,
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
                )),
          ],
        ],
      ),
    );
  }
}
