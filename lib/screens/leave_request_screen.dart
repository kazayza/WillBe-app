import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/theme_provider.dart';
import '../services/leave_service.dart';

/// ═══════════════════════════════════════════════════════════════
/// 🌴 إجازاتي — الموظف يطلب إجازة ويرى طلباته وأرصدته.
///    المدة يحسبها الخادم بأيام العمل فقط (تُستبعد الراحة
///    الأسبوعية والعطلات الرسمية)، والاعتماد لمدير فرعه والأدمن.
/// ═══════════════════════════════════════════════════════════════
class LeaveRequestScreen extends StatefulWidget {
  final int empId;
  final int initialTab;

  const LeaveRequestScreen({super.key, required this.empId, this.initialTab = 0});

  @override
  State<LeaveRequestScreen> createState() => _LeaveRequestScreenState();
}

const _blue = Color(0xFF3B82F6);
const _blueDark = Color(0xFF1D4ED8);
const _gold = Color(0xFFF59E0B);
const _red = Color(0xFFEF4444);
const _green = Color(0xFF10B981);
const _gray = Color(0xFF6B7280);

String _fmtDate(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

class _LeaveRequestScreenState extends State<LeaveRequestScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;
  List<Map<String, dynamic>> _types = [];
  List<Map<String, dynamic>> _balances = [];
  List<Map<String, dynamic>> _requests = [];
  int? _typeId;
  DateTime _start = DateTime.now();
  DateTime _end = DateTime.now();
  final _reason = TextEditingController();
  int _balanceYear = DateTime.now().year;
  bool _loading = true;
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 3, vsync: this, initialIndex: widget.initialTab);
    _loadAll();
  }

  @override
  void dispose() {
    _tabs.dispose();
    _reason.dispose();
    super.dispose();
  }

  Future<void> _loadAll() async {
    setState(() => _loading = true);
    try {
      final results = await Future.wait([
        LeaveService.types(),
        LeaveService.myBalances(widget.empId, _balanceYear),
        LeaveService.myRequests(widget.empId),
      ]);
      if (mounted) {
        setState(() {
          _types = results[0].where((t) => t['IsActive'] != false).toList();
          _balances = results[1];
          _requests = results[2];
          _typeId ??= _types.isNotEmpty
              ? (_types.first['LeaveTypeID'] as num).toInt()
              : null;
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

  Map<String, dynamic>? get _selectedBalance {
    for (final b in _balances) {
      if ((b['LeaveTypeID'] as num).toInt() == _typeId) return b;
    }
    return null;
  }

  Future<void> _pickDate(bool isStart) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: isStart ? _start : _end,
      firstDate: DateTime(DateTime.now().year - 1),
      lastDate: DateTime(DateTime.now().year + 2, 12, 31),
    );
    if (picked != null) {
      setState(() {
        if (isStart) {
          _start = picked;
          if (_end.isBefore(_start)) _end = _start;
        } else {
          _end = picked;
        }
      });
    }
  }

  Future<void> _submit() async {
    if (_typeId == null) {
      _snack('اختر نوع الإجازة', error: true);
      return;
    }
    if (_reason.text.trim().isEmpty) {
      _snack('سبب الإجازة مطلوب', error: true);
      return;
    }
    setState(() => _sending = true);
    try {
      final res = await LeaveService.createRequest({
        'empId': widget.empId,
        'leaveTypeId': _typeId,
        'startDate': _fmtDate(_start),
        'endDate': _fmtDate(_end),
        'reason': _reason.text.trim(),
      });
      _snack((res['message'] ?? 'تم إرسال الطلب').toString());
      _reason.clear();
      await _loadAll();
      _tabs.animateTo(1);
    } catch (e) {
      _snack(LeaveService.errorMessage(e), error: true);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _cancel(Map<String, dynamic> r) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('إلغاء الطلب'),
        content: const Text('هل تريد إلغاء طلب الإجازة هذا؟'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('لا'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('نعم، إلغاء', style: TextStyle(color: _red)),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await LeaveService.cancel((r['RequestID'] as num).toInt(), widget.empId);
      _snack('تم إلغاء الطلب');
      _loadAll();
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
        title: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.beach_access_rounded, size: 21),
            SizedBox(width: 8),
            Text('إجازاتي', style: TextStyle(fontSize: 17)),
          ],
        ),
        actions: [
          IconButton(
            onPressed: _loadAll,
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'تحديث',
          ),
        ],
        bottom: TabBar(
          controller: _tabs,
          indicatorColor: Colors.white,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white70,
          labelStyle:
              const TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold),
          tabs: const [
            Tab(text: 'طلب جديد'),
            Tab(text: 'طلباتي'),
            Tab(text: 'أرصدتي'),
          ],
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: _blue))
          : TabBarView(
              controller: _tabs,
              children: [
                _formTab(card: card, text: text, sub: sub, isDark: isDark),
                _requestsTab(card: card, text: text, sub: sub),
                _balancesTab(card: card, text: text, sub: sub),
              ],
            ),
    );
  }

  // ── تبويب الطلب الجديد ───────────────────────────────────────
  Widget _formTab(
      {required Color card,
      required Color text,
      required Color sub,
      required bool isDark}) {
    final calendarDays = _end.difference(_start).inDays + 1;
    final bal = _selectedBalance;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Container(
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
                value: _typeId,
                isExpanded: true,
                decoration: _deco('نوع الإجازة', isDark),
                items: _types.map((t) {
                  Map<String, dynamic>? b;
                  for (final x in _balances) {
                    if ((x['LeaveTypeID'] as num).toInt() ==
                        (t['LeaveTypeID'] as num).toInt()) {
                      b = x;
                    }
                  }
                  final rem = b?['Remaining'];
                  return DropdownMenuItem<int>(
                    value: (t['LeaveTypeID'] as num).toInt(),
                    child: Text(
                      '${t['TypeName']}${rem != null ? ' — متبقي $rem يوم' : ''}',
                      overflow: TextOverflow.ellipsis,
                    ),
                  );
                }).toList(),
                onChanged: (v) => setState(() => _typeId = v),
              ),
              if (bal != null) ...[
                const SizedBox(height: 10),
                Text(
                  'رصيدك في هذا النوع لعام ${_balanceYear}: مستحق ${bal['Entitled']} • مرحّل ${bal['CarriedOver']} • مستخدم ${bal['UsedDays']} • متبقي ${bal['Remaining']} يوم',
                  style: TextStyle(fontSize: 11.5, color: sub),
                ),
              ],
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: _dateTile('من تاريخ', _start, () => _pickDate(true), sub, isDark),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _dateTile('إلى تاريخ', _end, () => _pickDate(false), sub, isDark),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                'الأيام بين التاريخين: $calendarDays — والمدة النهائية تُحسب بأيام العمل فقط عند الإرسال (تُستبعد الراحة الأسبوعية والعطلات الرسمية).',
                style: TextStyle(fontSize: 11.5, color: sub, height: 1.5),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _reason,
                maxLines: 2,
                decoration: _deco('سبب الإجازة *', isDark,
                    hint: 'مثال: ظروف عائلية'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Container(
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
              onTap: _sending ? null : _submit,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (_sending)
                    const SizedBox(
                      width: 19,
                      height: 19,
                      child: CircularProgressIndicator(
                          strokeWidth: 2.5, color: Colors.white),
                    )
                  else
                    const Icon(Icons.send_rounded, color: Colors.white, size: 19),
                  const SizedBox(width: 9),
                  const Text('إرسال الطلب',
                      style: TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.bold,
                          color: Colors.white)),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        Text(
          'يصل طلبك إلى مدير فرعك والأدمن مع إشعار فوري، ويصلك إشعار بقرارهم.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 11.5, color: sub),
        ),
      ],
    );
  }

  InputDecoration _deco(String label, bool isDark, {String? hint}) {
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

  Widget _dateTile(
      String label, DateTime value, VoidCallback onTap, Color sub, bool isDark) {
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
            const Icon(Icons.event_rounded, size: 18, color: _blue),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: TextStyle(fontSize: 11, color: sub)),
                  Text(_fmtDate(value),
                      style: const TextStyle(
                          fontSize: 14, fontWeight: FontWeight.bold)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── تبويب طلباتي ─────────────────────────────────────────────
  Widget _requestsTab(
      {required Color card, required Color text, required Color sub}) {
    if (_requests.isEmpty) {
      return Center(
        child: Text('لا توجد طلبات إجازة بعد',
            style: TextStyle(fontSize: 13.5, color: sub)),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: _requests.length,
      itemBuilder: (context, i) {
        final r = _requests[i];
        final status = (r['Status'] ?? 'pending').toString();
        final color = switch (status) {
          'approved' => _green,
          'rejected' => _red,
          'cancelled' => _gray,
          _ => _gold,
        };
        return Container(
          margin: const EdgeInsets.only(bottom: 11),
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
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text((r['TypeName'] ?? '').toString(),
                        style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: text)),
                  ),
                  _pill(leaveStatusLabels[status] ?? status, color),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                'من ${r['StartDate']} إلى ${r['EndDate']} • ${r['DaysCount']} أيام عمل',
                style: TextStyle(fontSize: 12, color: sub),
              ),
              const SizedBox(height: 3),
              Text('السبب: ${r['Reason']}',
                  style: TextStyle(fontSize: 12.5, color: text)),
              if ((r['DecidedBy'] ?? '').toString().isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 3),
                  child: Text('القرار بواسطة: ${r['DecidedBy']}',
                      style: TextStyle(fontSize: 11.5, color: sub)),
                ),
              if (status == 'pending')
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: TextButton.icon(
                    onPressed: () => _cancel(r),
                    icon: const Icon(Icons.cancel_outlined, size: 16),
                    label: const Text('إلغاء الطلب'),
                    style: TextButton.styleFrom(foregroundColor: _red),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  // ── تبويب أرصدتي ─────────────────────────────────────────────
  Widget _balancesTab(
      {required Color card, required Color text, required Color sub}) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            IconButton(
              onPressed: () {
                setState(() => _balanceYear--);
                _loadAll();
              },
              icon: const Icon(Icons.chevron_right_rounded),
            ),
            Text('أرصدة عام $_balanceYear',
                style: TextStyle(
                    fontSize: 15, fontWeight: FontWeight.bold, color: text)),
            IconButton(
              onPressed: () {
                setState(() => _balanceYear++);
                _loadAll();
              },
              icon: const Icon(Icons.chevron_left_rounded),
            ),
          ],
        ),
        const SizedBox(height: 6),
        ..._balances.map((b) {
          final total =
              ((b['Entitled'] as num?)?.toInt() ?? 0) +
                  ((b['CarriedOver'] as num?)?.toInt() ?? 0);
          final remaining = (b['Remaining'] as num?)?.toInt() ?? 0;
          final ratio = total > 0 ? (remaining / total).clamp(0.0, 1.0) : 0.0;
          return Container(
            margin: const EdgeInsets.only(bottom: 11),
            padding: const EdgeInsets.all(15),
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
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text((b['TypeName'] ?? '').toString(),
                          style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                              color: text)),
                    ),
                    _pill(b['IsPaid'] == true ? 'مدفوعة' : 'بدون أجر',
                        b['IsPaid'] == true ? _green : _gold),
                  ],
                ),
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: LinearProgressIndicator(
                    value: ratio,
                    minHeight: 9,
                    backgroundColor: _blue.withOpacity(0.12),
                    valueColor: const AlwaysStoppedAnimation(_blue),
                  ),
                ),
                const SizedBox(height: 9),
                Text(
                  'مستحق ${b['Entitled']} • مرحّل ${b['CarriedOver']} • مستخدم ${b['UsedDays']} • المتبقي $remaining يوم',
                  style: TextStyle(fontSize: 12, color: sub),
                ),
              ],
            ),
          );
        }),
        if (_balances.isEmpty)
          Padding(
            padding: const EdgeInsets.all(24),
            child: Text('لا توجد أرصدة لهذا العام',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: sub)),
          ),
      ],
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
}
