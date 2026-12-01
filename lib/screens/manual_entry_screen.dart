import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';
import '../providers/theme_provider.dart';
import '../services/checkin_service.dart';

/// ═══════════════════════════════════════════════════════════════
/// ✍️ إضافة حضور يدوي — بلغة تصميم شاشات التطبيق: الفرع، الموظف،
///    التاريخ، وقتا الحضور والانصراف، والسبب إلزامي. كل تسجيل
///    يُوثق في سجل المراجعة باسم من سجّله وسببه.
///    (تفتح فارغة للإضافة، أو جاهزة بموظف وتاريخ من «حضور اليوم»)
/// ═══════════════════════════════════════════════════════════════
class ManualEntryScreen extends StatefulWidget {
  final int? branchId;
  final int? empId;
  final DateTime? date;
  final String? initialIn;
  final String? initialOut;

  const ManualEntryScreen({
    super.key,
    this.branchId,
    this.empId,
    this.date,
    this.initialIn,
    this.initialOut,
  });

  @override
  State<ManualEntryScreen> createState() => _ManualEntryScreenState();
}

const _blue = Color(0xFF3B82F6);
const _blueDark = Color(0xFF1D4ED8);
const _gold = Color(0xFFF59E0B);
const _red = Color(0xFFEF4444);
const _green = Color(0xFF10B981);

String _fmtDate(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

class _ManualEntryScreenState extends State<ManualEntryScreen> {
  List<Map<String, dynamic>> _branches = [];
  List<Map<String, dynamic>> _employees = [];
  int? _branchId;
  int? _empId;
  DateTime _date = DateTime.now();
  String? _inTime;
  String? _outTime;
  final _reason = TextEditingController();
  bool _loadingBranches = true;
  bool _loadingEmployees = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    if (widget.date != null) _date = widget.date!;
    _inTime = widget.initialIn;
    _outTime = widget.initialOut;
    _empId = widget.empId;
    _branchId = widget.branchId;
    _loadBranches();
  }

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<void> _loadBranches() async {
    try {
      final branches = await CheckinService.branchesSettings();
      if (!mounted) return;
      setState(() {
        _branches = branches;
        _loadingBranches = false;
        _branchId ??= (_branches.isNotEmpty
            ? (_branches.first['IDbranch'] as num).toInt()
            : null);
      });
      if (_branchId != null) _loadEmployees();
    } catch (e) {
      if (mounted) {
        setState(() => _loadingBranches = false);
        _snack(CheckinService.errorMessage(e), error: true);
      }
    }
  }

  Future<void> _loadEmployees() async {
    if (_branchId == null) return;
    setState(() => _loadingEmployees = true);
    try {
      final day = await CheckinService.day(_branchId!, _fmtDate(_date));
      final list = day['rows'];
      if (mounted) {
        setState(() {
          _employees = list is List
              ? list.map((e) => Map<String, dynamic>.from(e as Map)).toList()
              : [];
          _loadingEmployees = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _loadingEmployees = false);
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

  Future<String?> _pickTime(String? current) async {
    TimeOfDay initial = const TimeOfDay(hour: 8, minute: 0);
    if (current != null && current.contains(':')) {
      final p = current.split(':');
      initial = TimeOfDay(
          hour: int.tryParse(p[0]) ?? 8, minute: int.tryParse(p[1]) ?? 0);
    }
    final picked = await showTimePicker(context: context, initialTime: initial);
    if (picked == null) return current;
    return '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}';
  }

  Future<void> _save() async {
    if (_empId == null) {
      _snack('اختر الموظف أولًا', error: true);
      return;
    }
    if (_inTime == null && _outTime == null) {
      _snack('أدخل وقت الحضور أو الانصراف على الأقل', error: true);
      return;
    }
    if (_reason.text.trim().isEmpty) {
      _snack('سبب التسجيل اليدوي إلزامي', error: true);
      return;
    }
    final byName =
        Provider.of<AuthProvider>(context, listen: false).user?.fullName ?? '';
    setState(() => _saving = true);
    try {
      await CheckinService.manualEntry({
        'empId': _empId,
        'date': _fmtDate(_date),
        'checkIn': _inTime,
        'checkOut': _outTime,
        'reason': _reason.text.trim(),
        'byName': byName,
      });
      _snack('تم حفظ التسجيل اليدوي وتوثيقه في سجل المراجعة');
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      _snack(CheckinService.errorMessage(e), error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  InputDecoration _fieldDeco(BuildContext context, String label,
      {String? hint}) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return InputDecoration(
      labelText: label,
      hintText: hint,
      filled: true,
      fillColor: isDark ? const Color(0xFF1E1E2E) : Colors.grey[50],
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide.none,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Provider.of<ThemeProvider>(context).isDark;
    final bg = isDark ? const Color(0xFF1A1A2E) : const Color(0xFFF5F6FA);
    final card = isDark ? const Color(0xFF252836) : Colors.white;
    final text = isDark ? Colors.white : const Color(0xFF1F2937);
    final sub = isDark ? Colors.grey[400]! : const Color(0xFF6B7280);

    return Scaffold(
      backgroundColor: bg,
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          _hero(),
          if (_loadingBranches)
            const SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.all(50),
                child: Center(child: CircularProgressIndicator(color: _blue)),
              ),
            )
          else
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                child: Column(
                  children: [
                    _formCard(card: card, text: text, sub: sub),
                    const SizedBox(height: 14),
                    _noteCard(isDark),
                    const SizedBox(height: 90),
                  ],
                ),
              ),
            ),
        ],
      ),
      bottomNavigationBar: _loadingBranches ? null : _saveBar(),
    );
  }

  Widget _hero() {
    return SliverAppBar(
      expandedHeight: 140,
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
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text('إضافة حضور يدوي',
                              style: TextStyle(
                                  fontSize: 23,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white)),
                          SizedBox(height: 4),
                          Text('تسجيل موثق في سجل المراجعة باسمك وسببك',
                              style: TextStyle(
                                  fontSize: 12.5, color: Colors.white70)),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.all(13),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.2),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: const Icon(Icons.edit_calendar_rounded,
                          color: Colors.white, size: 28),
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

  Widget _formCard(
      {required Color card, required Color text, required Color sub}) {
    return Container(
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
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          DropdownButtonFormField<int>(
            value: _branchId,
            isExpanded: true,
            decoration: _fieldDeco(context, 'الفرع'),
            items: _branches
                .map((b) => DropdownMenuItem<int>(
                      value: (b['IDbranch'] as num).toInt(),
                      child: Text((b['branchName'] ?? '').toString(),
                          overflow: TextOverflow.ellipsis),
                    ))
                .toList(),
            onChanged: (v) {
              setState(() {
                _branchId = v;
                _empId = null;
              });
              _loadEmployees();
            },
          ),
          const SizedBox(height: 14),
          DropdownButtonFormField<int>(
            value: _empId,
            isExpanded: true,
            decoration: _fieldDeco(context, 'الموظف',
                hint: _loadingEmployees ? 'جارٍ التحميل...' : 'اختيار'),
            items: _employees
                .where((e) => e['ExemptFromAttendance'] != true)
                .map((e) => DropdownMenuItem<int>(
                      value: (e['EmpID'] as num).toInt(),
                      child: Text((e['empName'] ?? '').toString(),
                          overflow: TextOverflow.ellipsis),
                    ))
                .toList(),
            onChanged: (v) => setState(() => _empId = v),
          ),
          const SizedBox(height: 14),
          _tapTile(
            icon: Icons.calendar_month_rounded,
            label: 'التاريخ',
            value: _fmtDate(_date),
            sub: sub,
            onTap: () async {
              final picked = await showDatePicker(
                context: context,
                initialDate: _date,
                firstDate: DateTime(2024),
                lastDate: DateTime.now(),
              );
              if (picked != null) {
                setState(() => _date = picked);
                _loadEmployees();
              }
            },
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _timeTile(
                  'وقت الحضور',
                  _inTime,
                  () async {
                    final v = await _pickTime(_inTime);
                    setState(() => _inTime = v);
                  },
                  () => setState(() => _inTime = null),
                  sub,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _timeTile(
                  'وقت الانصراف',
                  _outTime,
                  () async {
                    final v = await _pickTime(_outTime);
                    setState(() => _outTime = v);
                  },
                  () => setState(() => _outTime = null),
                  sub,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _reason,
            maxLines: 2,
            decoration: _fieldDeco(context, 'سبب التسجيل اليدوي *',
                hint: 'مثال: نسي الموظف التسجيل من هاتفه'),
          ),
        ],
      ),
    );
  }

  Widget _tapTile({
    required IconData icon,
    required String label,
    required String value,
    required Color sub,
    required VoidCallback onTap,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF1E1E2E) : Colors.grey[50],
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: _blue.withOpacity(0.1),
                borderRadius: BorderRadius.circular(9),
              ),
              child: Icon(icon, size: 18, color: _blue),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: TextStyle(fontSize: 11, color: sub)),
                  Text(value,
                      style: const TextStyle(
                          fontSize: 14.5, fontWeight: FontWeight.bold)),
                ],
              ),
            ),
            Icon(Icons.chevron_left_rounded, size: 20, color: sub),
          ],
        ),
      ),
    );
  }

  Widget _timeTile(String label, String? value, VoidCallback onTap,
      VoidCallback onClear, Color sub) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF1E1E2E) : Colors.grey[50],
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            const Icon(Icons.access_time_rounded, size: 18, color: _blue),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: TextStyle(fontSize: 11, color: sub)),
                  Text(value ?? 'اختيار',
                      style: const TextStyle(
                          fontSize: 14.5, fontWeight: FontWeight.bold)),
                ],
              ),
            ),
            if (value != null)
              GestureDetector(
                onTap: onClear,
                child: Icon(Icons.clear_rounded, size: 17, color: sub),
              ),
          ],
        ),
      ),
    );
  }

  Widget _noteCard(bool isDark) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _gold.withOpacity(isDark ? 0.16 : 0.1),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.verified_user_rounded, size: 20, color: _gold),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'يُحفظ التسجيل موسومًا «تسجيل يدوي» باسمك وسببك، ويُكتب في سجل مراجعة النظام. وإن كان للموظف تسجيل بالبصمة في اليوم نفسه، تُكمل الأوقات الناقصة فقط دون مسح تسجيله.',
              style: TextStyle(
                  fontSize: 11.5,
                  height: 1.5,
                  color: isDark ? Colors.white70 : const Color(0xFF6B7280)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _saveBar() {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
        child: Container(
          height: 54,
          decoration: BoxDecoration(
            gradient: const LinearGradient(colors: [_blue, _blueDark]),
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: _blue.withOpacity(0.4),
                blurRadius: 14,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: _saving ? null : _save,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (_saving)
                    const SizedBox(
                      width: 19,
                      height: 19,
                      child: CircularProgressIndicator(
                          strokeWidth: 2.5, color: Colors.white),
                    )
                  else
                    const Icon(Icons.save_rounded,
                        color: Colors.white, size: 20),
                  const SizedBox(width: 9),
                  const Text('حفظ التسجيل',
                      style: TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.bold,
                          color: Colors.white)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
