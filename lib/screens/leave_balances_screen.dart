import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';
import '../providers/theme_provider.dart';
import '../services/checkin_service.dart';
import '../services/leave_service.dart';

/// ═══════════════════════════════════════════════════════════════
/// 💰 أرصدة الإجازات — مستحق ومرحّل ومستخدم ومتبقٍ لكل موظف
///    ولكل نوع، مع تعديل الرصيد يدويًا، وترحيل أرصدة العام
///    إلى العام التالي بحد كل نوع الأقصى، وإدارة الأنواع.
/// ═══════════════════════════════════════════════════════════════
class LeaveBalancesScreen extends StatefulWidget {
  const LeaveBalancesScreen({super.key});

  @override
  State<LeaveBalancesScreen> createState() => _LeaveBalancesScreenState();
}

const _blue = Color(0xFF3B82F6);
const _blueDark = Color(0xFF1D4ED8);
const _gold = Color(0xFFF59E0B);
const _red = Color(0xFFEF4444);
const _green = Color(0xFF10B981);

class _LeaveBalancesScreenState extends State<LeaveBalancesScreen> {
  List<Map<String, dynamic>> _branches = [];
  List<Map<String, dynamic>> _rows = [];
  int? _branchId;
  int _year = DateTime.now().year;
  bool _loading = true;
  bool _rolling = false;
  String _query = '';
  bool _selectMode = false;
  final Set<int> _selected = {};

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    try {
      _branches = await CheckinService.branchesSettings();
    } catch (_) {}
    await _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final rows = await LeaveService.allBalances(_year, branchId: _branchId);
      if (mounted) {
        setState(() {
          _rows = rows;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _loading = false);
        _snack(LeaveService.errorMessage(e), error: true);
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

  String get _byName =>
      Provider.of<AuthProvider>(context, listen: false).user?.fullName ?? '';

  // تطبيع عربي للبحث: تجاهل الهمزات والتاء المربوطة والتشكيل
  String _normalizeArabic(String input) {
    var s = input.toLowerCase();
    s = s.replaceAll(RegExp(r'[\u064B-\u065F\u0670\u0640]'), '');
    s = s.replaceAll(RegExp(r'[أإآٱ]'), 'ا');
    s = s
        .replaceAll('ؤ', 'و')
        .replaceAll('ئ', 'ي')
        .replaceAll('ة', 'ه')
        .replaceAll('ى', 'ي');
    return s.trim();
  }

  // تجميع الصفوف المسطحة بحسب الموظف (مع تصفية البحث بالاسم)
  List<Map<String, dynamic>> get _employees {
    final q = _normalizeArabic(_query);
    final map = <int, Map<String, dynamic>>{};
    for (final r in _rows) {
      if (q.isNotEmpty &&
          !_normalizeArabic((r['empName'] ?? '').toString()).contains(q)) {
        continue;
      }
      final id = (r['EmpID'] as num).toInt();
      map.putIfAbsent(
          id,
          () => {
                'EmpID': id,
                'empName': r['empName'],
                'branchName': r['branchName'],
                'balances': <Map<String, dynamic>>[],
              });
      (map[id]!['balances'] as List<Map<String, dynamic>>).add(r);
    }
    return map.values.toList();
  }

  Future<void> _rollover() async {
    final selectedOnly = _selectMode && _selected.isNotEmpty;
    if (_selectMode && _selected.isEmpty) {
      _snack('اختر موظفًا واحدًا على الأقل، أو أوقف وضع التحديد للترحيل للكل',
          error: true);
      return;
    }
    final monthsCtrl = TextEditingController(text: '12');
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text('ترحيل الأرصدة إلى عام ${_year + 1}'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                selectedOnly
                    ? 'سيُرحَّل للمحددين فقط (${_selected.length} موظف).'
                    : 'سيُرحَّل لكل الموظفين النشطين في العرض الحالي.',
                style: const TextStyle(fontSize: 13),
              ),
              const SizedBox(height: 8),
              const Text(
                'المستحق الجديد هو الافتراضي لكل نوع، والمرحّل هو متبقي العام الحالي بحد أقصى حد الترحيل المضبوط على كل نوع. الأرصدة الموجودة أصلًا للعام الجديد لا تُمس.',
                style: TextStyle(fontSize: 12.5, height: 1.6),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: monthsCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'الحد الأدنى لمدة الخدمة للترحيل (شهور)',
                  helperText:
                      'من لم يكملها يُنشأ رصيده بالمستحق فقط — صفر تعني بلا شرط',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('إلغاء'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('نعم، رحّل'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final minMonths = int.tryParse(monthsCtrl.text.trim()) ?? 0;
    setState(() => _rolling = true);
    try {
      final res = await LeaveService.rollover(_year, _byName,
          empIds: selectedOnly ? _selected.toList() : null,
          minServiceMonths: minMonths < 0 ? 0 : minMonths);
      _snack((res['message'] ?? 'تم الترحيل').toString());
      setState(() {
        _year++;
        _selected.clear();
        _selectMode = false;
      });
      await _load();
    } catch (e) {
      _snack(LeaveService.errorMessage(e), error: true);
    } finally {
      if (mounted) setState(() => _rolling = false);
    }
  }

  Future<void> _adjust(Map<String, dynamic> emp) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) => _AdjustBalanceSheet(
        empName: (emp['empName'] ?? '').toString(),
        empId: (emp['EmpID'] as num).toInt(),
        year: _year,
        balances: (emp['balances'] as List).cast<Map<String, dynamic>>(),
        byName: _byName,
      ),
    );
    if (saved == true) _load();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Provider.of<ThemeProvider>(context).isDark;
    final bg = isDark ? const Color(0xFF1A1A2E) : const Color(0xFFF5F6FA);
    final card = isDark ? const Color(0xFF252836) : Colors.white;
    final text = isDark ? Colors.white : const Color(0xFF1F2937);
    final sub = isDark ? Colors.grey[400]! : const Color(0xFF6B7280);
    final employees = _employees;

    return Scaffold(
      backgroundColor: bg,
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          _hero(),
          SliverToBoxAdapter(
            child: _controlsCard(card: card, text: text, sub: sub, isDark: isDark),
          ),
          if (_loading)
            const SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.all(50),
                child: Center(child: CircularProgressIndicator(color: _blue)),
              ),
            )
          else if (employees.isEmpty)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.all(40),
                child: Text('لا توجد أرصدة لعرضها',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 13.5, color: sub)),
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
              sliver: SliverList(
                delegate: SliverChildBuilderDelegate(
                  (context, i) =>
                      _empCard(employees[i], card: card, text: text, sub: sub),
                  childCount: employees.length,
                ),
              ),
            ),
          const SliverToBoxAdapter(child: SizedBox(height: 24)),
        ],
      ),
    );
  }

  Widget _hero() {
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
            child: const Icon(Icons.category_rounded,
                color: Colors.white, size: 20),
          ),
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const LeaveTypesScreen()),
          ),
          tooltip: 'أنواع الإجازات',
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
          onPressed: _load,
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
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text('أرصدة الإجازات',
                              style: TextStyle(
                                  fontSize: 24,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white)),
                          SizedBox(height: 4),
                          Text('المستحق والمرحّل والمستخدم لكل موظف',
                              style: TextStyle(
                                  fontSize: 13, color: Colors.white70)),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.2),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: const Icon(Icons.account_balance_wallet_rounded,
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

  Widget _controlsCard(
      {required Color card,
      required Color text,
      required Color sub,
      required bool isDark}) {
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
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconButton(
                onPressed: () {
                  setState(() => _year--);
                  _load();
                },
                icon: const Icon(Icons.chevron_right_rounded),
              ),
              Text('عام $_year',
                  style: TextStyle(
                      fontSize: 16, fontWeight: FontWeight.bold, color: text)),
              IconButton(
                onPressed: () {
                  setState(() => _year++);
                  _load();
                },
                icon: const Icon(Icons.chevron_left_rounded),
              ),
            ],
          ),
          DropdownButtonFormField<int?>(
            value: _branchId,
            isExpanded: true,
            decoration: InputDecoration(
              labelText: 'الفرع',
              filled: true,
              fillColor: isDark ? const Color(0xFF1E1E2E) : Colors.grey[50],
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none,
              ),
            ),
            items: [
              const DropdownMenuItem<int?>(
                  value: null, child: Text('كل الفروع')),
              ..._branches.map((b) => DropdownMenuItem<int?>(
                    value: (b['IDbranch'] as num).toInt(),
                    child: Text((b['branchName'] ?? '').toString()),
                  )),
            ],
            onChanged: (v) {
              setState(() => _branchId = v);
              _load();
            },
          ),
          const SizedBox(height: 12),
          TextField(
            onChanged: (v) => setState(() => _query = v),
            decoration: InputDecoration(
              labelText: 'بحث باسم الموظف',
              hintText: 'اكتب الاسم — البحث يتجاهل الهمزات والتاء المربوطة',
              prefixIcon: const Icon(Icons.search_rounded, size: 20),
              filled: true,
              fillColor: isDark ? const Color(0xFF1E1E2E) : Colors.grey[50],
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none,
              ),
            ),
          ),
          const SizedBox(height: 6),
          Material(
            type: MaterialType.transparency,
            child: SwitchListTile(
            value: _selectMode,
            onChanged: (v) => setState(() {
              _selectMode = v;
              if (!v) _selected.clear();
            }),
            title: const Text('تحديد موظفين للترحيل',
                style: TextStyle(fontSize: 13.5)),
            subtitle: Text(
              _selectMode
                  ? 'اختر الموظفين من بطاقاتهم بالأسفل (${_selected.length} محدد)'
                  : 'مغلق — الترحيل لكل الموظفين النشطين',
              style: TextStyle(fontSize: 11.5, color: sub),
            ),
            contentPadding: EdgeInsets.zero,
            activeColor: _blue,
            ),
          ),
          SizedBox(
            width: double.infinity,
            height: 46,
            child: OutlinedButton.icon(
              onPressed: _rolling ? null : _rollover,
              style: OutlinedButton.styleFrom(
                foregroundColor: _gold,
                backgroundColor: _gold.withOpacity(0.08),
                side: BorderSide(color: _gold.withOpacity(0.5)),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
              ),
              icon: _rolling
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: _gold),
                    )
                  : const Icon(Icons.move_up_rounded, size: 19),
              label: Text('ترحيل الأرصدة إلى عام ${_year + 1}',
                  style: const TextStyle(
                      fontSize: 13.5, fontWeight: FontWeight.bold)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _empCard(Map<String, dynamic> emp,
      {required Color card, required Color text, required Color sub}) {
    final name = (emp['empName'] ?? '').toString();
    final initial = name.isNotEmpty ? name.characters.first : '؟';
    final balances = (emp['balances'] as List).cast<Map<String, dynamic>>();
    final empId = (emp['EmpID'] as num).toInt();
    final isSelected = _selected.contains(empId);
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: card,
        borderRadius: BorderRadius.circular(18),
        border: _selectMode && isSelected
            ? Border.all(color: _blue, width: 1.6)
            : null,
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
          onTap: () {
            if (_selectMode) {
              setState(() {
                if (isSelected) {
                  _selected.remove(empId);
                } else {
                  _selected.add(empId);
                }
              });
            } else {
              _adjust(emp);
            }
          },
          child: Padding(
            padding: const EdgeInsets.all(15),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    if (_selectMode)
                      Checkbox(
                        value: isSelected,
                        activeColor: _blue,
                        onChanged: (v) => setState(() {
                          if (v == true) {
                            _selected.add(empId);
                          } else {
                            _selected.remove(empId);
                          }
                        }),
                      ),
                    Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(
                        color: _blue.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(13),
                      ),
                      child: Center(
                        child: Text(initial,
                            style: const TextStyle(
                                fontSize: 19,
                                fontWeight: FontWeight.bold,
                                color: _blue)),
                      ),
                    ),
                    const SizedBox(width: 11),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(name,
                              style: TextStyle(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.bold,
                                  color: text)),
                          const SizedBox(height: 2),
                          Text((emp['branchName'] ?? '').toString(),
                              style: TextStyle(fontSize: 11.5, color: sub)),
                        ],
                      ),
                    ),
                    Icon(Icons.edit_rounded, size: 18, color: sub),
                  ],
                ),
                const SizedBox(height: 11),
                ...balances.map((b) => Padding(
                      padding: const EdgeInsets.only(bottom: 7),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text((b['TypeName'] ?? '').toString(),
                                style:
                                    TextStyle(fontSize: 12.5, color: text)),
                          ),
                          Text(
                            'مستحق ${b['Entitled']} • مرحّل ${b['CarriedOver']} • مستخدم ${b['UsedDays']}',
                            style: TextStyle(fontSize: 11, color: sub),
                          ),
                          const SizedBox(width: 9),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 9, vertical: 3),
                            decoration: BoxDecoration(
                              color: _green.withOpacity(0.12),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text('متبقي ${b['Remaining']}',
                                style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                    color: _green)),
                          ),
                        ],
                      ),
                    )),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ───────────────────────────────────────────────────────────────
// ✏️ تعديل رصيد موظف: المستحق والمرحّل لكل نوع
// ───────────────────────────────────────────────────────────────
class _AdjustBalanceSheet extends StatefulWidget {
  final String empName;
  final int empId;
  final int year;
  final List<Map<String, dynamic>> balances;
  final String byName;

  const _AdjustBalanceSheet({
    required this.empName,
    required this.empId,
    required this.year,
    required this.balances,
    required this.byName,
  });

  @override
  State<_AdjustBalanceSheet> createState() => _AdjustBalanceSheetState();
}

class _AdjustBalanceSheetState extends State<_AdjustBalanceSheet> {
  final Map<int, TextEditingController> _entitled = {};
  final Map<int, TextEditingController> _carried = {};
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    for (final b in widget.balances) {
      final id = (b['LeaveTypeID'] as num).toInt();
      _entitled[id] = TextEditingController(text: '${b['Entitled']}');
      _carried[id] = TextEditingController(text: '${b['CarriedOver']}');
    }
  }

  @override
  void dispose() {
    for (final c in _entitled.values) {
      c.dispose();
    }
    for (final c in _carried.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      for (final b in widget.balances) {
        final id = (b['LeaveTypeID'] as num).toInt();
        final ent = int.tryParse(_entitled[id]!.text.trim()) ?? 0;
        final car = int.tryParse(_carried[id]!.text.trim()) ?? 0;
        if (ent != ((b['Entitled'] as num?)?.toInt() ?? 0) ||
            car != ((b['CarriedOver'] as num?)?.toInt() ?? 0)) {
          await LeaveService.adjustBalance({
            'empId': widget.empId,
            'year': widget.year,
            'leaveTypeId': id,
            'entitled': ent,
            'carriedOver': car,
            'byName': widget.byName,
          });
        }
      }
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(LeaveService.errorMessage(e),
                textAlign: TextAlign.center),
            backgroundColor: _red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: 18,
        right: 18,
        top: 18,
        bottom: MediaQuery.of(context).viewInsets.bottom + 18,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('تعديل أرصدة ${widget.empName} — عام ${widget.year}',
                style:
                    const TextStyle(fontSize: 15.5, fontWeight: FontWeight.bold)),
            const SizedBox(height: 4),
            const Text(
              '«المستخدم» لا يُعدَّل يدويًا — يزداد باعتماد الطلبات فقط.',
              style: TextStyle(fontSize: 11.5, color: Color(0xFF6B7280)),
            ),
            const SizedBox(height: 14),
            ...widget.balances.map((b) {
              final id = (b['LeaveTypeID'] as num).toInt();
              return Padding(
                padding: const EdgeInsets.only(bottom: 13),
                child: Row(
                  children: [
                    Expanded(
                      flex: 3,
                      child: Text((b['TypeName'] ?? '').toString(),
                          style: const TextStyle(fontSize: 13)),
                    ),
                    Expanded(
                      flex: 2,
                      child: TextField(
                        controller: _entitled[id],
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'المستحق',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                    ),
                    const SizedBox(width: 9),
                    Expanded(
                      flex: 2,
                      child: TextField(
                        controller: _carried[id],
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'المرحّل',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton(
                onPressed: _saving ? null : _save,
                style: ElevatedButton.styleFrom(
                  backgroundColor: _blueDark,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
                child: _saving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                            strokeWidth: 2.5, color: Colors.white),
                      )
                    : const Text('حفظ التعديلات',
                        style: TextStyle(
                            fontSize: 14.5, fontWeight: FontWeight.bold)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}


// ───────────────────────────────────────────────────────────────
// 🏷️ إدارة أنواع الإجازات
// ───────────────────────────────────────────────────────────────
class LeaveTypesScreen extends StatefulWidget {
  const LeaveTypesScreen({super.key});

  @override
  State<LeaveTypesScreen> createState() => _LeaveTypesScreenState();
}

class _LeaveTypesScreenState extends State<LeaveTypesScreen> {
  List<Map<String, dynamic>> _types = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  String get _byName =>
      Provider.of<AuthProvider>(context, listen: false).user?.fullName ?? '';

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final rows = await LeaveService.types();
      if (mounted) {
        setState(() {
          _types = rows;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _loading = false);
        _snack(LeaveService.errorMessage(e), error: true);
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

  Future<void> _edit([Map<String, dynamic>? t]) async {
    final name = TextEditingController(text: (t?['TypeName'] ?? '').toString());
    final def = TextEditingController(text: '${t?['DefaultDays'] ?? 0}');
    final carry = TextEditingController(text: '${t?['MaxCarryOver'] ?? 0}');
    var paid = t?['IsPaid'] != false;
    var active = t?['IsActive'] != false;
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (context, setLocal) => AlertDialog(
          title: Text(t == null ? 'إضافة نوع إجازة' : 'تعديل النوع'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: name,
                  decoration: const InputDecoration(
                      labelText: 'اسم النوع', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: def,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                      labelText: 'المستحق الافتراضي سنويًا (يوم)',
                      border: OutlineInputBorder()),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: carry,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                      labelText: 'حد الترحيل الأقصى (يوم)',
                      border: OutlineInputBorder()),
                ),
                SwitchListTile(
                  value: paid,
                  onChanged: (v) => setLocal(() => paid = v),
                  title: const Text('إجازة مدفوعة'),
                  contentPadding: EdgeInsets.zero,
                ),
                SwitchListTile(
                  value: active,
                  onChanged: (v) => setLocal(() => active = v),
                  title: const Text('النوع مفعّل'),
                  contentPadding: EdgeInsets.zero,
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('إلغاء'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('حفظ'),
            ),
          ],
        ),
      ),
    );
    if (ok != true) return;
    final body = {
      'typeName': name.text.trim(),
      'isPaid': paid,
      'defaultDays': int.tryParse(def.text.trim()) ?? 0,
      'maxCarryOver': int.tryParse(carry.text.trim()) ?? 0,
      'isActive': active,
      'byName': _byName,
    };
    try {
      if (t == null) {
        await LeaveService.createType(body);
      } else {
        await LeaveService.updateType((t['LeaveTypeID'] as num).toInt(), body);
      }
      _snack('تم الحفظ');
      _load();
    } catch (e) {
      _snack(LeaveService.errorMessage(e), error: true);
    }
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
      appBar: AppBar(
        elevation: 0,
        foregroundColor: Colors.white,
        flexibleSpace: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [_blue, _blueDark],
            ),
          ),
        ),
        title: const Text('أنواع الإجازات', style: TextStyle(fontSize: 16)),
        actions: [
          IconButton(
            onPressed: () => _edit(),
            icon: const Icon(Icons.add_rounded),
            tooltip: 'إضافة نوع',
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: _blue))
          : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: _types.length,
              itemBuilder: (context, i) {
                final t = _types[i];
                final active = t['IsActive'] != false;
                return Container(
                  margin: const EdgeInsets.only(bottom: 11),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: card,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text((t['TypeName'] ?? '').toString(),
                                style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.bold,
                                    color: text)),
                            const SizedBox(height: 3),
                            Text(
                              '${t['IsPaid'] == true ? 'مدفوعة' : 'بدون أجر'} • مستحق افتراضي ${t['DefaultDays']} يوم • حد الترحيل ${t['MaxCarryOver']}${active ? '' : ' • موقوف'}',
                              style: TextStyle(fontSize: 11.5, color: sub),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        onPressed: () => _edit(t),
                        icon: const Icon(Icons.edit_rounded,
                            size: 19, color: _blue),
                      ),
                    ],
                  ),
                );
              },
            ),
    );
  }
}
