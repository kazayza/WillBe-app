import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';
import '../providers/theme_provider.dart';
import '../services/api_service.dart';

/// ═══════════════════════════════════════════════════════════════
/// 🛡️ سجل مراجعة النظام (للأدمن فقط) — متابعة كل النظام:
///    من أضاف ومن عدّل ومن حذف، في الأطفال والموظفين والمستخدمين
///    والحضور والأذونات والإجازات والمخزون والإعدادات.
///    مع أرشفة احترافية: نقل السجلات القديمة إلى جدول أرشيف
///    يبقى قابلًا للعرض من نفس الشاشة.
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
const _slate = Color(0xFF475569);

/// ترجمة كل جداول النظام — أي جدول جديد يُسجّل في التدقيق
/// يظهر هنا باسمه العربي، وغير المعروف يُعرض منقّحًا بلا بادئة tbl_
const _tableLabels = <String, String>{
  'tbl_Child': 'الأطفال',
  'tbl_empolyee': 'الموظفون',
  'tbl_users': 'المستخدمون',
  'tbl_AttendanceLog': 'الحضور اليدوي',
  'tbl_PermissionRequest': 'الأذونات',
  'tbl_LeaveRequest': 'طلبات الإجازات',
  'tbl_LeaveType': 'أنواع الإجازات',
  'tbl_LeaveBalance': 'أرصدة الإجازات',
  'tbl_Item': 'الأصناف',
  'tbl_StockMovement': 'حركات المخزون',
  'tbl_StockTransfer': 'تحويلات المخزون',
  'tbl_Supplier': 'الموردون',
  'tbl_Purchase': 'المشتريات',
  'tbl_ItemSale': 'مبيعات الأصناف',
  'tbl_Classroom': 'الفصول',
  'tbl_ChildClassHistory': 'تسجيل الفصول',
  'tbl_Branch': 'إعدادات الفروع',
  'tbl_OfficialHoliday': 'العطلات',
  'tbl_AuditLog': 'سجل المراجعة',
};

String _tableLabel(String table) {
  final known = _tableLabels[table];
  if (known != null) return known;
  var t = table.startsWith('tbl_') ? table.substring(4) : table;
  t = t.replaceAllMapped(
      RegExp(r'(?<=[a-z])(?=[A-Z])'), (m) => ' ');
  return t;
}

const _actionLabels = <String, (String, Color, IconData)>{
  'Add': ('إضافة', _green, Icons.add_circle_rounded),
  'Update': ('تعديل', _gold, Icons.edit_rounded),
  'Delete': ('حذف', _red, Icons.delete_rounded),
  'Archive': ('أرشفة', _slate, Icons.inventory_2_rounded),
};

const _fieldLabels = <String, String>{
  // الأطفال
  'FullNameArabic': 'اسم الطفل',
  'FullNameEnglish': 'الاسم بالإنجليزية',
  'NationalID': 'الرقم القومي',
  'birthDate': 'تاريخ الميلاد',
  'Branch': 'الفرع',
  'FatherName': 'اسم الأب',
  'FatherMobile1': 'هاتف الأب',
  'MotherName': 'اسم الأم',
  'MotherMobile1': 'هاتف الأم',
  'ResidenceAddress': 'العنوان',
  'Notes': 'ملاحظات',
  'Allergies': 'حساسية',
  'Status': 'الحالة',
  // تحويل طفل بين الفروع
  'FromBranch': 'من فرع',
  'ToBranch': 'إلى فرع',
  'NewClassID': 'الفصل الجديد',
  'ClosedEnrollments': 'تسجيلات أُغلقت',
  // الموظفون
  'empName': 'اسم الموظف',
  'mobile1': 'الهاتف',
  'mobile2': 'هاتف إضافي',
  'email': 'البريد',
  'job': 'الوظيفة',
  'BranchID': 'الفرع',
  'empstatus': 'الحالة',
  'notes': 'ملاحظات',
  'CanMobileCheckin': 'التسجيل من الهاتف',
  'ExemptFromLocation': 'معفى من الموقع',
  'ExemptFromAttendance': 'معفى من الحضور',
  'DeviceReset': 'إعادة تعيين الهاتف',
  'BoundDeviceId': 'الهاتف المرتبط',
  // المستخدمون
  'UserName': 'اسم المستخدم',
  'FullName': 'الاسم الكامل',
  'Role': 'الصلاحية',
  'EmpID': 'الموظف المرتبط',
  'IsActive': 'الحالة',
  'PasswordChanged': 'تغيير كلمة المرور',
  'PermissionsChanged': 'تغيير الصلاحيات',
  // الحضور والأذونات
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
  // الإجازات
  'LeaveTypeID': 'نوع الإجازة',
  'StartDate': 'من تاريخ',
  'EndDate': 'إلى تاريخ',
  'Days': 'عدد الأيام',
  'Name': 'الاسم',
  'DaysPerYear': 'أيام السنة',
  'CarryOverMax': 'أقصى ترحيل',
  'Paid': 'مدفوعة',
  'Balance': 'الرصيد',
  'UsedDays': 'الأيام المستخدمة',
  'Year': 'السنة',
  'ApprovedBy': 'اعتمدها',
  // المخزون
  'ItemName': 'اسم الصنف',
  'name': 'الاسم',
  'MinAlert': 'حد التنبيه',
  'FreeFirstPerChild': 'أول مرة مجانًا',
  'IncomeKindID': 'نوع الإيراد المرتبط',
  'opening': 'مخزون افتتاحي لفرع',
  'lines': 'عدد البنود',
  'Qty': 'الكمية',
  'LastCost': 'آخر تكلفة',
  'Price': 'السعر',
  'TotalAmount': 'الإجمالي',
  'SupplierID': 'المورد',
  'VariantID': 'المتغير',
  // الأرشفة
  'keepMonths': 'مدة الاحتفاظ (شهور)',
  'moved': 'سجلات نُقلت للأرشيف',
};

class _SystemAuditScreenState extends State<SystemAuditScreen> {
  List<dynamic> _rows = [];
  bool _loading = true;
  String _table = 'all';
  String _action = 'all';
  String _source = 'live'; // live | archive
  Map<String, dynamic>? _stats;
  bool _archiving = false;

  bool get _isAdmin =>
      Provider.of<AuthProvider>(context, listen: false).user?.isAdmin ?? false;

  @override
  void initState() {
    super.initState();
    if (_isAdmin) {
      _load();
      _loadStats();
    }
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final params = <String>[
        if (_table != 'all') 'table=$_table',
        if (_action != 'all') 'action=$_action',
        if (_source == 'archive') 'source=archive',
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

  Future<void> _loadStats() async {
    try {
      final res = await ApiService.get('system/audit-stats');
      if (res is Map && mounted) {
        setState(() => _stats = Map<String, dynamic>.from(res));
      }
    } catch (_) {}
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
    const enums = <String, String>{
      'manual': 'تسجيل يدوي',
      'mobile': 'بالبصمة من الهاتف',
      'Pending': 'قيد الانتظار',
      'Approved': 'معتمد',
      'Rejected': 'مرفوض',
      'Cancelled': 'ملغي',
      'Active': 'نشط',
      'Inactive': 'غير نشط',
    };
    return enums[s] ?? (s.isEmpty ? '—' : s);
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

  String _dayLabel(DateTime dt) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(dt.year, dt.month, dt.day);
    if (day == today) return 'اليوم';
    if (day == today.subtract(const Duration(days: 1))) return 'أمس';
    return '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';
  }

  String _dateOnly(dynamic raw) {
    final dt = DateTime.tryParse((raw ?? '').toString());
    if (dt == null) return '—';
    return '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';
  }

  // ─── الأرشفة ───
  Future<void> _showArchiveDialog() async {
    var keepMonths = 12;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Row(
            children: [
              Icon(Icons.inventory_2_rounded, color: _slate),
              SizedBox(width: 8),
              Expanded(
                child: Text('أرشفة السجلات القديمة',
                    style:
                        TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'ستُنقل السجلات الأقدم من مدة الاحتفاظ إلى جدول الأرشيف. '
                'الأرشيف لا يُحذف، ويبقى قابلًا للعرض من هذه الشاشة في أي وقت.',
                style: TextStyle(fontSize: 13, height: 1.5),
              ),
              const SizedBox(height: 12),
              const Text('الاحتفاظ في السجل الحي بآخر:',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                children: [
                  for (final m in [6, 12, 24])
                    ChoiceChip(
                      label: Text(m == 24 ? 'سنتين' : (m == 12 ? 'سنة' : '٦ شهور')),
                      selected: keepMonths == m,
                      onSelected: (_) => setLocal(() => keepMonths = m),
                      selectedColor: _slate,
                      labelStyle: TextStyle(
                        color: keepMonths == m ? Colors.white : null,
                        fontWeight: FontWeight.w600,
                        fontSize: 12.5,
                      ),
                    ),
                ],
              ),
              if (_stats != null) ...[
                const SizedBox(height: 12),
                Text(
                  'السجل الحي الآن: ${_stats!['liveCount']} سجلًا'
                  '${_stats!['liveOldest'] != null ? ' منذ ${_dateOnly(_stats!['liveOldest'])}' : ''}'
                  ' — وفي الأرشيف: ${_stats!['archiveCount']} سجل.',
                  style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('إلغاء'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              style: FilledButton.styleFrom(backgroundColor: _slate),
              child: const Text('أرشف الآن'),
            ),
          ],
        ),
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _archiving = true);
    try {
      final user =
          Provider.of<AuthProvider>(context, listen: false).user;
      final res = await ApiService.post('system/audit-archive', {
        'keepMonths': keepMonths,
        'editor': user?.fullName ?? 'غير معروف',
      });
      final moved = (res is Map ? res['moved'] : null) ?? 0;
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(moved > 0
              ? 'تمت أرشفة $moved سجلًا بنجاح'
              : 'لا توجد سجلات أقدم من المدة المختارة'),
          backgroundColor: _green,
        ));
      }
      _load();
      _loadStats();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('فشلت الأرشفة — حاول مجددًا'),
          backgroundColor: _red,
        ));
      }
    }
    if (mounted) setState(() => _archiving = false);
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
              colors: [Color(0xFF475569), Color(0xFF1E293B)],
            ),
            borderRadius: BorderRadius.only(
                bottomLeft: Radius.circular(30),
                bottomRight: Radius.circular(30)),
          ),
        ),
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('سجل مراجعة النظام',
                style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold)),
            Text('من أضاف وعدّل وحذف في كل أقسام النظام',
                style: TextStyle(fontSize: 11.5, color: Colors.white70)),
          ],
        ),
        actions: [
          IconButton(
            onPressed: () {
              _load();
              _loadStats();
            },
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
                // المصدر + بطاقة الأرشفة
                Container(
                  color: card,
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          _sourceChip('live', 'السجل الحي', Icons.bolt_rounded,
                              isDark),
                          const SizedBox(width: 8),
                          _sourceChip('archive', 'الأرشيف',
                              Icons.inventory_2_rounded, isDark),
                          const Spacer(),
                          if (_source == 'live')
                            _archiving
                                ? const SizedBox(
                                    width: 22,
                                    height: 22,
                                    child: CircularProgressIndicator(
                                        strokeWidth: 2.4, color: _slate),
                                  )
                                : OutlinedButton.icon(
                                    onPressed: _showArchiveDialog,
                                    icon: const Icon(
                                        Icons.archive_rounded, size: 16),
                                    label: const Text('أرشفة',
                                        style: TextStyle(
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w600)),
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: _slate,
                                      side: const BorderSide(
                                          color: Color(0xFFCBD5E1)),
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 12, vertical: 6),
                                    ),
                                  ),
                        ],
                      ),
                      if (_stats != null) ...[
                        const SizedBox(height: 8),
                        Text(
                          _source == 'live'
                              ? 'السجل الحي: ${_stats!['liveCount']} سجلًا${_stats!['liveOldest'] != null ? ' منذ ${_dateOnly(_stats!['liveOldest'])}' : ''} • في الأرشيف: ${_stats!['archiveCount']} سجل'
                              : 'الأرشيف: ${_stats!['archiveCount']} سجل${_stats!['archiveOldest'] != null ? ' منذ ${_dateOnly(_stats!['archiveOldest'])}' : ''} • السجل الحي: ${_stats!['liveCount']} سجل',
                          style: TextStyle(fontSize: 11.5, color: sub),
                        ),
                      ],
                      const SizedBox(height: 8),
                    ],
                  ),
                ),
                // الفلاتر
                Container(
                  color: card,
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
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
                              child: Text(
                                  _source == 'archive'
                                      ? 'الأرشيف فارغ بهذه التصفية'
                                      : 'لا توجد حركات مسجلة بهذه التصفية',
                                  style: TextStyle(fontSize: 13, color: sub)),
                            )
                          : _buildTimeline(card: card, text: text, sub: sub),
                ),
              ],
            ),
    );
  }

  Widget _sourceChip(String key, String label, IconData icon, bool isDark) {
    final selected = _source == key;
    return ChoiceChip(
      avatar: Icon(icon,
          size: 15, color: selected ? Colors.white : const Color(0xFF64748B)),
      label: Text(label),
      selected: selected,
      onSelected: (_) {
        if (_source == key) return;
        setState(() => _source = key);
        _load();
      },
      selectedColor: _slate,
      labelStyle: TextStyle(
        color: selected
            ? Colors.white
            : (isDark ? Colors.white70 : const Color(0xFF33415E)),
        fontSize: 12.5,
        fontWeight: FontWeight.w600,
      ),
      backgroundColor: isDark ? const Color(0xFF232F49) : Colors.white,
      side: BorderSide(color: selected ? _slate : const Color(0xFFD7DEEB)),
    );
  }

  // قائمة مجمعة بالأيام مع عدّاد لكل حركة في الأعلى
  Widget _buildTimeline(
      {required Color card, required Color text, required Color sub}) {
    // عدّادات الحركات المعروضة
    final counts = <String, int>{};
    for (final r in _rows) {
      final a = (r['ActionType'] ?? '').toString();
      counts[a] = (counts[a] ?? 0) + 1;
    }
    // التجميع بالأيام مع الحفاظ على ترتيب السيرفر (الأحدث أولًا)
    final groups = <String, List<Map<String, dynamic>>>{};
    for (final r in _rows) {
      final row = Map<String, dynamic>.from(r as Map);
      final dt = DateTime.tryParse((row['Timestamp'] ?? '').toString());
      final label = dt == null ? 'بدون تاريخ' : _dayLabel(dt);
      groups.putIfAbsent(label, () => []).add(row);
    }
    final items = <Widget>[];
    // شريط العدّادات
    items.add(Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 2),
      child: Wrap(
        spacing: 7,
        runSpacing: 7,
        children: [
          for (final e in _actionLabels.entries)
            if ((counts[e.key] ?? 0) > 0)
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: e.value.$2.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text('${e.value.$1}: ${counts[e.key]}',
                    style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.bold,
                        color: e.value.$2)),
              ),
        ],
      ),
    ));
    groups.forEach((label, rows) {
      items.add(Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
        child: Row(
          children: [
            Text(label,
                style: TextStyle(
                    fontSize: 13, fontWeight: FontWeight.bold, color: text)),
            const SizedBox(width: 8),
            Expanded(
              child: Divider(
                  color: sub.withOpacity(0.25), height: 1, thickness: 1),
            ),
            const SizedBox(width: 8),
            Text('${rows.length}',
                style: TextStyle(fontSize: 11.5, color: sub)),
          ],
        ),
      ));
      for (final row in rows) {
        items.add(_entryCard(row, card: card, text: text, sub: sub));
      }
    });
    return ListView(
      padding: const EdgeInsets.only(bottom: 16),
      children: items,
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
    final (actionLabel, actionColor, actionIcon) =
        _actionLabels[action] ?? (action, _navy, Icons.history_rounded);
    final table = (row['TableName'] ?? '').toString();
    final tableLabel = _tableLabel(table);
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
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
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
                      '$tableLabel${recordId != null ? ' • رقم $recordId' : ''}',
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
                                          const Icon(
                                              Icons.arrow_back_rounded,
                                              size: 13,
                                              color: _gold),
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
