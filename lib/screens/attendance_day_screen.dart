import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/theme_provider.dart';
import '../services/checkin_service.dart';
import 'manual_entry_screen.dart';
import 'permission_request_screen.dart' show permTypeLabels;

/// ═══════════════════════════════════════════════════════════════
/// 📅 حضور اليوم — بلغة تصميم شاشات التطبيق (ترويسة متدرجة بلون
///    قسم الموارد البشرية، بطاقات بيضاء، وأيقونات ملوّنة خفيفة):
///    من حضر ومن تأخر ومن لم يسجل، وتسجيل يدوي موثق بالسبب.
/// ═══════════════════════════════════════════════════════════════
class AttendanceDayScreen extends StatefulWidget {
  const AttendanceDayScreen({super.key});

  @override
  State<AttendanceDayScreen> createState() => _AttendanceDayScreenState();
}

const _blue = Color(0xFF3B82F6);
const _blueDark = Color(0xFF1D4ED8);
const _gold = Color(0xFFF59E0B);
const _red = Color(0xFFEF4444);
const _green = Color(0xFF10B981);
const _gray = Color(0xFF6B7280);

String _fmtDate(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

class _AttendanceDayScreenState extends State<AttendanceDayScreen> {
  List<Map<String, dynamic>> _branches = [];
  int? _branchId;
  DateTime _date = DateTime.now();
  Map<String, dynamic>? _data;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    try {
      final branches = await CheckinService.branchesSettings();
      if (mounted) {
        setState(() {
          _branches = branches;
          if (branches.isNotEmpty) {
            _branchId = (branches.first['IDbranch'] as num).toInt();
          }
        });
      }
      await _loadDay();
    } catch (e) {
      if (mounted) {
        setState(() => _loading = false);
        _snack(CheckinService.errorMessage(e), error: true);
      }
    }
  }

  Future<void> _loadDay() async {
    if (_branchId == null) {
      setState(() => _loading = false);
      return;
    }
    setState(() => _loading = true);
    try {
      final data = await CheckinService.day(_branchId!, _fmtDate(_date));
      if (mounted) {
        setState(() {
          _data = data;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _loading = false);
        _snack(CheckinService.errorMessage(e), error: true);
      }
    }
  }

  void _snack(String msg, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg, textAlign: TextAlign.center),
        backgroundColor: error ? _red : _green,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        margin: const EdgeInsets.all(16),
      ),
    );
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(DateTime.now().year - 1),
      lastDate: DateTime.now(),
    );
    if (picked != null) {
      setState(() => _date = picked);
      _loadDay();
    }
  }

  Future<void> _manualFor(Map<String, dynamic> row) async {
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => ManualEntryScreen(
          branchId: _branchId,
          empId: (row['EmpID'] as num).toInt(),
          date: _date,
          initialIn: row['CheckInTime']?.toString(),
          initialOut: row['CheckOutTime']?.toString(),
        ),
      ),
    );
    if (saved == true) _loadDay();
  }

  Future<void> _addManual() async {
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => ManualEntryScreen(branchId: _branchId, date: _date),
      ),
    );
    if (saved == true) _loadDay();
  }

  String get _branchName {
    for (final b in _branches) {
      if ((b['IDbranch'] as num?)?.toInt() == _branchId) {
        return (b['branchName'] ?? '').toString();
      }
    }
    return '';
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Provider.of<ThemeProvider>(context).isDark;
    final bg = isDark ? const Color(0xFF1A1A2E) : const Color(0xFFF5F6FA);
    final card = isDark ? const Color(0xFF252836) : Colors.white;
    final text = isDark ? Colors.white : const Color(0xFF1F2937);
    final sub = isDark ? Colors.grey[400]! : const Color(0xFF6B7280);

    final summary = _data?['summary'] == null
        ? null
        : Map<String, dynamic>.from(_data!['summary'] as Map);
    final rows = _data?['rows'] == null
        ? <Map<String, dynamic>>[]
        : (_data!['rows'] as List)
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList();
    final dayKind = (_data?['dayKindName'] ?? '').toString();

    return Scaffold(
      backgroundColor: bg,
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          _hero(isDark, dayKind),
          SliverToBoxAdapter(
            child: _controlsCard(card: card, text: text, sub: sub),
          ),
          if (summary != null)
            SliverToBoxAdapter(
              child: _stats(summary, card: card, sub: sub),
            ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 10),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: _blue.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(Icons.people_rounded,
                        size: 18, color: _blue),
                  ),
                  const SizedBox(width: 10),
                  Text('موظفو اليوم',
                      style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: text)),
                  const Spacer(),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: _blue.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text('${rows.length} موظف',
                        style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.bold,
                            color: _blue)),
                  ),
                ],
              ),
            ),
          ),
          if (_loading)
            const SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.all(50),
                child: Center(child: CircularProgressIndicator(color: _blue)),
              ),
            )
          else if (rows.isEmpty)
            SliverToBoxAdapter(child: _emptyState(sub))
          else
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              sliver: SliverList(
                delegate: SliverChildBuilderDelegate(
                  (context, i) =>
                      _rowCard(rows[i], card: card, text: text, sub: sub),
                  childCount: rows.length,
                ),
              ),
            ),
          const SliverToBoxAdapter(child: SizedBox(height: 24)),
        ],
      ),
    );
  }

  // ── الترويسة المتدرجة بلون القسم مع دوائر زخرفية ──────────────
  Widget _hero(bool isDark, String dayKind) {
    final subtitle = [
      if (_branchName.isNotEmpty) _branchName,
      if (dayKind.isNotEmpty) dayKind,
    ].join(' • ');
    return SliverAppBar(
      expandedHeight: 150,
      floating: false,
      pinned: true,
      elevation: 0,
      backgroundColor: _blue,
      leading: IconButton(
        icon: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.2),
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Icon(Icons.arrow_back_ios_new,
              color: Colors.white, size: 18),
        ),
        onPressed: () => Navigator.pop(context),
      ),
      actions: [
        IconButton(
          icon: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.2),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(Icons.add_rounded, color: Colors.white, size: 20),
          ),
          onPressed: _addManual,
          tooltip: 'إضافة حضور يدوي',
        ),
        IconButton(
          icon: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.2),
              borderRadius: BorderRadius.circular(12),
            ),
            child:
                const Icon(Icons.refresh_rounded, color: Colors.white, size: 20),
          ),
          onPressed: _loadDay,
          tooltip: 'تحديث',
        ),
        const SizedBox(width: 8),
      ],
      flexibleSpace: FlexibleSpaceBar(
        background: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [_blue, _blueDark],
            ),
          ),
          child: Stack(
            children: [
              Positioned(
                right: -50,
                top: -50,
                child: Container(
                  width: 200,
                  height: 200,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white.withOpacity(0.1),
                  ),
                ),
              ),
              Positioned(
                left: -30,
                bottom: 20,
                child: Container(
                  width: 100,
                  height: 100,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white.withOpacity(0.08),
                  ),
                ),
              ),
              PositionedDirectional(
                start: 20,
                end: 20,
                bottom: 18,
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Text('حضور اليوم',
                              style: TextStyle(
                                  fontSize: 24,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white)),
                          const SizedBox(height: 4),
                          Text(
                            subtitle.isEmpty
                                ? 'متابعة حضور الموظفين بالبصمة'
                                : subtitle,
                            style: TextStyle(
                                fontSize: 13,
                                color: Colors.white.withOpacity(0.85)),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.2),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: const Icon(Icons.fingerprint_rounded,
                          color: Colors.white, size: 30),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ── بطاقة الفرع والتاريخ ──────────────────────────────────────
  Widget _controlsCard(
      {required Color card, required Color text, required Color sub}) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: card,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          DropdownButtonFormField<int>(
            value: _branchId,
            isExpanded: true,
            decoration: InputDecoration(
              labelText: 'الفرع',
              filled: true,
              fillColor: Theme.of(context).brightness == Brightness.dark
                  ? const Color(0xFF1E1E2E)
                  : Colors.grey[50],
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none,
              ),
            ),
            items: _branches
                .map((b) => DropdownMenuItem<int>(
                      value: (b['IDbranch'] as num).toInt(),
                      child: Text(b['branchName'].toString()),
                    ))
                .toList(),
            onChanged: (v) {
              if (v == null) return;
              setState(() => _branchId = v);
              _loadDay();
            },
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: _blue.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.calendar_month_rounded,
                    size: 20, color: _blue),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('تاريخ الحضور',
                        style: TextStyle(fontSize: 11.5, color: sub)),
                    Text(_fmtDate(_date),
                        style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                            color: text)),
                  ],
                ),
              ),
              Container(
                decoration: BoxDecoration(
                  gradient: const LinearGradient(colors: [_blue, _blueDark]),
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: [
                    BoxShadow(
                      color: _blue.withOpacity(0.35),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Material(
                  type: MaterialType.transparency,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: _pickDate,
                    child: const Padding(
                      padding:
                          EdgeInsets.symmetric(horizontal: 20, vertical: 11),
                      child: Text('اختيار',
                          style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.bold,
                              color: Colors.white)),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ── بطاقات الإحصاء ────────────────────────────────────────────
  Widget _stats(Map<String, dynamic> s,
      {required Color card, required Color sub}) {
    Widget stat(String label, dynamic v, IconData icon, Color color) {
      return Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 6),
          decoration: BoxDecoration(
            color: card,
            borderRadius: BorderRadius.circular(16),
            border: Border(bottom: BorderSide(color: color, width: 3)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.04),
                blurRadius: 10,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: color.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: 19, color: color),
              ),
              const SizedBox(height: 8),
              Text('${v ?? 0}',
                  style: const TextStyle(
                      fontSize: 19, fontWeight: FontWeight.w800)),
              Text(label, style: TextStyle(fontSize: 11, color: sub)),
            ],
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
      child: Column(
        children: [
          Row(
            children: [
              stat('حاضر', s['present'], Icons.check_circle_rounded, _green),
              const SizedBox(width: 10),
              stat('متأخر', s['late'], Icons.schedule_rounded, _gold),
              const SizedBox(width: 10),
              stat('لم يسجل', s['absent'], Icons.cancel_rounded, _red),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              stat('انصرف', s['checkedOut'], Icons.logout_rounded, _blue),
              const SizedBox(width: 10),
              stat('معفى', s['exempt'], Icons.shield_rounded, _gray),
              const SizedBox(width: 10),
              stat('الإجمالي', s['total'], Icons.people_rounded, _blueDark),
            ],
          ),
        ],
      ),
    );
  }

  Widget _emptyState(Color sub) {
    return Padding(
      padding: const EdgeInsets.all(40),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              color: _blue.withOpacity(0.08),
              shape: BoxShape.circle,
            ),
            child: Icon(Icons.people_outline_rounded,
                size: 44, color: _blue.withOpacity(0.6)),
          ),
          const SizedBox(height: 14),
          Text('لا يوجد موظفون في هذا الفرع',
              style: TextStyle(fontSize: 13.5, color: sub)),
        ],
      ),
    );
  }

  // ── بطاقة موظف ────────────────────────────────────────────────
  Widget _rowCard(Map<String, dynamic> r,
      {required Color card, required Color text, required Color sub}) {
    final exempt = r['ExemptFromAttendance'] == true;
    final inT = r['CheckInTime']?.toString();
    final outT = r['CheckOutTime']?.toString();
    final late = (r['LateMinutes'] as num?)?.toInt() ?? 0;
    final early = (r['EarlyLeaveMinutes'] as num?)?.toInt() ?? 0;
    final manual = r['Method']?.toString() == 'manual';
    final name = r['empName'].toString();
    final initial = name.isNotEmpty ? name.characters.first : '؟';

    Widget status;
    if (exempt) {
      status = _pill('معفى', _gray);
    } else if (inT == null && r['ApprovedLeave'] != null) {
      status = _pill('في إجازة', _green);
    } else if (inT != null) {
      status = Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('حضور $inT',
              style: const TextStyle(
                  fontSize: 13, fontWeight: FontWeight.bold, color: _green)),
          if (outT != null)
            Text('انصراف $outT', style: TextStyle(fontSize: 12, color: sub)),
          if (late > 0) _miniPill('تأخير $late دقيقة', _red),
          if (early > 0) _miniPill('انصراف مبكر $early دقيقة', _gold),
          if (manual) _miniPill('تسجيل يدوي', _gold),
        ],
      );
    } else {
      status = _pill('لم يسجل', _red);
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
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
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: exempt ? null : () => _manualFor(r),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: _blue.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Center(
                    child: Text(initial,
                        style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: _blue)),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(name,
                          style: TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.bold,
                              color: text)),
                      const SizedBox(height: 3),
                      Text((r['job'] ?? '').toString(),
                          style: TextStyle(fontSize: 11.5, color: sub)),
                      if (r['ApprovedPermission'] != null) ...[
                        const SizedBox(height: 7),
                        _pill(
                            'إذن: ${permTypeLabels[r['ApprovedPermission']] ?? 'معتمد'}',
                            _green),
                      ],
                      if (r['ApprovedLeave'] != null) ...[
                        const SizedBox(height: 7),
                        _pill('إجازة: ${r['ApprovedLeave']}', _green),
                      ],
                      if (inT != null &&
                          r['CheckinBranchName'] != null &&
                          r['CheckinBranchName'].toString() != _branchName) ...[
                        const SizedBox(height: 7),
                        _pill('بصم من: ${r['CheckinBranchName']}', _blue),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                status,
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _pill(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(label,
          style: TextStyle(
              fontSize: 11, fontWeight: FontWeight.bold, color: color)),
    );
  }

  Widget _miniPill(String label, Color color) {
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: _pill(label, color),
    );
  }
}
