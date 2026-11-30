import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';
import '../providers/theme_provider.dart';
import '../services/api_service.dart';

// ═══════════════════════════════════════════════════════════════
// شاشة مراجعة الإيرادات: كل إيراد حالته «غير مراجع» (IncomeDone = 0)
// بحث بالطفل والتاريخ ورقم الإيصال والفرع والنوع + مراجعة وتعديل وحذف
// ═══════════════════════════════════════════════════════════════

class IncomeReviewScreen extends StatefulWidget {
  const IncomeReviewScreen({super.key});

  @override
  State<IncomeReviewScreen> createState() => _IncomeReviewScreenState();
}

class _IncomeReviewScreenState extends State<IncomeReviewScreen> {
  static const _navy = Color(0xFF1B2A4A);
  static const _navy2 = Color(0xFF24365E);
  static const _gold = Color(0xFFC9A227);
  static const _green = Color(0xFF1F9D66);

  final _childCtrl = TextEditingController();
  final _receiptCtrl = TextEditingController();
  final _dateFormat = DateFormat('dd/MM/yyyy', 'ar_EG');
  final _moneyFormat = NumberFormat('#,##0.##', 'ar_EG');

  List<dynamic> _items = [];
  List<dynamic> _kinds = [];
  List<dynamic> _branches = [];
  bool _isLoading = true;
  DateTime? _fromDate;
  DateTime? _toDate;
  int? _branchId;
  int? _kindId;
  Timer? _debounce;

  bool get _isDark =>
      Provider.of<ThemeProvider>(context, listen: false).isDark;

  double get _total => _items.fold(
      0.0, (sum, e) => sum + ((e['amount'] as num?)?.toDouble() ?? 0));

  @override
  void initState() {
    super.initState();
    _loadMeta();
    _fetch();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _childCtrl.dispose();
    _receiptCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadMeta() async {
    try {
      final results = await Future.wait([
        ApiService.get('incomes/kinds'),
        ApiService.get('general/branches'),
      ]);
      if (!mounted) return;
      setState(() {
        if (results[0] is List) _kinds = results[0] as List;
        if (results[1] is List) _branches = results[1] as List;
      });
    } catch (_) {}
  }

  Future<void> _fetch() async {
    setState(() => _isLoading = true);
    final items = await ApiService.getPendingReviewIncomes(
      childQuery: _childCtrl.text.trim().isEmpty ? null : _childCtrl.text.trim(),
      receiptNo:
          _receiptCtrl.text.trim().isEmpty ? null : _receiptCtrl.text.trim(),
      fromDate: _fromDate,
      toDate: _toDate,
      branchId: _branchId,
      kindId: _kindId,
    );
    if (!mounted) return;
    setState(() {
      _items = items;
      _isLoading = false;
    });
  }

  void _debouncedFetch() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 500), _fetch);
  }

  void _snack(String msg, {bool isError = false, SnackBarAction? action}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: isError ? Colors.red[700] : _navy,
        behavior: SnackBarBehavior.floating,
        action: action,
      ),
    );
  }

  // ─── المراجعة الفردية مع تراجع ───
  Future<void> _reviewOne(Map item) async {
    final id = item['id'] as int;
    setState(() => _items.removeWhere((e) => e['id'] == id));
    final result = await ApiService.reviewIncome(id);
    if (result['success'] == true) {
      _snack('تمت مراجعة الإيراد', action: SnackBarAction(
        label: 'تراجع',
        textColor: _gold,
        onPressed: () async {
          await ApiService.reviewIncome(id, done: false);
          _fetch();
        },
      ));
    } else {
      _snack(result['message'] ?? 'فشل المراجعة', isError: true);
      _fetch();
    }
  }

  // ─── مراجعة كل المعروض ───
  Future<void> _reviewAll() async {
    if (_items.isEmpty) return;
    final count = _items.length;
    final total = _total;
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('مراجعة كل المعروض'),
        content: Text(
            'سيتم اعتماد مراجعة $count إيراد بمجموع ${_moneyFormat.format(total)} ج.م. متابعة؟'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('إلغاء')),
          TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('اعتماد الكل')),
        ],
      ),
    );
    if (confirm != true) return;
    final ids = _items.map((e) => e['id'] as int).toList();
    final result = await ApiService.reviewIncomesBulk(ids);
    if (result['success'] == true) {
      _snack('تمت مراجعة $count إيراد');
      _fetch();
    } else {
      _snack(result['message'] ?? 'فشلت المراجعة الجماعية', isError: true);
    }
  }

  // ─── الحذف ───
  Future<void> _deleteOne(Map item) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('حذف الإيراد'),
        content: Text(
            'حذف إيراد ${item['childName'] ?? ''} بمبلغ ${_moneyFormat.format((item['amount'] as num?)?.toDouble() ?? 0)} ج.م نهائيًا؟'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('إلغاء')),
          TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('حذف', style: TextStyle(color: Colors.red))),
        ],
      ),
    );
    if (confirm != true) return;
    final result = await ApiService.deleteIncome(item['id'] as int);
    if (result['success'] == true) {
      setState(() => _items.removeWhere((e) => e['id'] == item['id']));
      _snack('تم حذف الإيراد');
    } else {
      _snack(result['message'] ?? 'فشل الحذف', isError: true);
    }
  }

  // ─── التعديل ───
  Future<void> _editOne(Map item) async {
    if (item['childId'] == null || item['branchId'] == null) {
      _snack('هذا الإيراد بلا تفاصيل مرتبطة، لا يمكن تعديله من هنا',
          isError: true);
      return;
    }
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _EditIncomeSheet(item: item, kinds: _kinds),
    );
    if (saved == true) {
      _snack('تم التعديل، والإيراد ما زال بانتظار المراجعة');
      _fetch();
    }
  }

  Future<void> _pickDate(bool isFrom) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: (isFrom ? _fromDate : _toDate) ?? DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (picked == null) return;
    setState(() {
      if (isFrom) {
        _fromDate = picked;
      } else {
        _toDate = picked;
      }
    });
    _fetch();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = _isDark;
    final bg = isDark ? const Color(0xFF0F0F1E) : const Color(0xFFF4F6FA);
    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        title: const Text('مراجعة الإيرادات'),
        backgroundColor: _navy,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _fetch,
          ),
        ],
      ),
      body: Column(
        children: [
          _buildSummary(isDark),
          _buildFilters(isDark),
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _items.isEmpty
                    ? _buildEmpty()
                    : RefreshIndicator(
                        onRefresh: _fetch,
                        child: ListView.builder(
                          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                          itemCount: _items.length,
                          itemBuilder: (_, i) =>
                              _buildCard(_items[i] as Map, isDark),
                        ),
                      ),
          ),
        ],
      ),
    );
  }

  Widget _buildSummary(bool isDark) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 16, 16, 12),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [_navy, _navy2]),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('بانتظار المراجعة',
                    style: TextStyle(color: Colors.white70, fontSize: 13)),
                const SizedBox(height: 6),
                Text('${_items.length} إيراد',
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.bold)),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              const Text('المجموع',
                  style: TextStyle(color: Colors.white70, fontSize: 13)),
              const SizedBox(height: 6),
              Text('${_moneyFormat.format(_total)} ج.م',
                  style: const TextStyle(
                      color: _gold,
                      fontSize: 20,
                      fontWeight: FontWeight.bold)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildFilters(bool isDark) {
    final cardColor = isDark ? const Color(0xFF1E1E2E) : Colors.white;
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _childCtrl,
                  onChanged: (_) => _debouncedFetch(),
                  decoration: const InputDecoration(
                    hintText: 'بحث باسم الطفل...',
                    prefixIcon: Icon(Icons.search_rounded, size: 20),
                    isDense: true,
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.all(Radius.circular(12))),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  controller: _receiptCtrl,
                  onChanged: (_) => _debouncedFetch(),
                  decoration: const InputDecoration(
                    hintText: 'رقم الإيصال',
                    prefixIcon: Icon(Icons.receipt_long_rounded, size: 20),
                    isDense: true,
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.all(Radius.circular(12))),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _pickDate(true),
                  icon: const Icon(Icons.date_range_rounded, size: 18),
                  label: Text(_fromDate == null
                      ? 'من تاريخ'
                      : _dateFormat.format(_fromDate!)),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _pickDate(false),
                  icon: const Icon(Icons.date_range_rounded, size: 18),
                  label: Text(_toDate == null
                      ? 'إلى تاريخ'
                      : _dateFormat.format(_toDate!)),
                ),
              ),
              if (_fromDate != null || _toDate != null)
                IconButton(
                  icon: const Icon(Icons.clear_rounded, size: 20),
                  onPressed: () {
                    setState(() {
                      _fromDate = null;
                      _toDate = null;
                    });
                    _fetch();
                  },
                ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<int?>(
                  value: _branchId,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'الفرع',
                    isDense: true,
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.all(Radius.circular(12))),
                  ),
                  items: [
                    const DropdownMenuItem<int?>(
                        value: null, child: Text('كل الفروع')),
                    ..._branches.map((b) => DropdownMenuItem<int?>(
                          value: b['IDbranch'] as int?,
                          child: Text(b['branchName'] ?? ''),
                        )),
                  ],
                  onChanged: (v) {
                    setState(() => _branchId = v);
                    _fetch();
                  },
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: DropdownButtonFormField<int?>(
                  value: _kindId,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'نوع الإيراد',
                    isDense: true,
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.all(Radius.circular(12))),
                  ),
                  items: [
                    const DropdownMenuItem<int?>(
                        value: null, child: Text('كل الأنواع')),
                    ..._kinds.map((k) => DropdownMenuItem<int?>(
                          value: k['ID'] as int?,
                          child: Text(k['incomeKind'] ?? ''),
                        )),
                  ],
                  onChanged: (v) {
                    setState(() => _kindId = v);
                    _fetch();
                  },
                ),
              ),
            ],
          ),
          if (_items.isNotEmpty) ...[
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _reviewAll,
                icon: const Icon(Icons.done_all_rounded, size: 19),
                label: Text('مراجعة كل المعروض (${_items.length})',
                    style: const TextStyle(fontWeight: FontWeight.bold)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: _green,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildEmpty() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.fact_check_rounded,
              size: 64, color: _green.withOpacity(0.5)),
          const SizedBox(height: 14),
          const Text('لا توجد إيرادات بانتظار المراجعة',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          const SizedBox(height: 6),
          const Text('كل الإيرادات المعروضة بالفلاتر الحالية تمت مراجعتها',
              style: TextStyle(fontSize: 13, color: Colors.grey)),
        ],
      ),
    );
  }

  Widget _buildCard(Map item, bool isDark) {
    final amount = (item['amount'] as num?)?.toDouble() ?? 0;
    final date = DateTime.tryParse((item['incomeDate'] ?? '').toString());
    final cardColor = isDark ? const Color(0xFF1E1E2E) : Colors.white;
    final subColor = isDark ? Colors.grey[400] : Colors.grey[600];
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(item['childName'] ?? 'بدون اسم',
                    style: const TextStyle(
                        fontSize: 16, fontWeight: FontWeight.bold)),
              ),
              Text('${_moneyFormat.format(amount)} ج.م',
                  style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: _navy)),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            '${item['kindName'] ?? ''} • ${item['branchName'] ?? ''}',
            style: TextStyle(fontSize: 13, color: subColor),
          ),
          const SizedBox(height: 4),
          Text(
            '${date != null ? _dateFormat.format(date) : ''}'
            '${(item['receiptNo'] ?? '').toString().isNotEmpty ? ' • إيصال ${item['receiptNo']}' : ''}'
            ' • سجّله: ${item['userAdd'] ?? ''}',
            style: TextStyle(fontSize: 12, color: subColor),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                flex: 2,
                child: ElevatedButton.icon(
                  onPressed: () => _reviewOne(item),
                  icon: const Icon(Icons.check_rounded, size: 18),
                  label: const Text('تمت المراجعة',
                      style: TextStyle(fontWeight: FontWeight.bold)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _green,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton(
                  onPressed: () => _editOne(item),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                  child: const Text('تعديل'),
                ),
              ),
              IconButton(
                onPressed: () => _deleteOne(item),
                icon: const Icon(Icons.delete_outline_rounded,
                    color: Colors.red),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════
// ورقة تعديل إيراد (تملك وحدات التحكم الخاصة بها)
// ═══════════════════════════════════════════════════════════════

class _EditIncomeSheet extends StatefulWidget {
  final Map item;
  final List<dynamic> kinds;
  const _EditIncomeSheet({required this.item, required this.kinds});

  @override
  State<_EditIncomeSheet> createState() => _EditIncomeSheetState();
}

class _EditIncomeSheetState extends State<_EditIncomeSheet> {
  late final TextEditingController _amountCtrl;
  late final TextEditingController _receiptCtrl;
  late final TextEditingController _notesCtrl;
  late int? _kindId;
  late DateTime _date;
  bool _saving = false;
  final _dateFormat = DateFormat('dd/MM/yyyy', 'ar_EG');

  @override
  void initState() {
    super.initState();
    _amountCtrl = TextEditingController(
        text: ((widget.item['amount'] as num?)?.toDouble() ?? 0).toString());
    _receiptCtrl =
        TextEditingController(text: (widget.item['receiptNo'] ?? '').toString());
    _notesCtrl =
        TextEditingController(text: (widget.item['notes'] ?? '').toString());
    _kindId = widget.item['kindId'] as int?;
    _date = DateTime.tryParse((widget.item['incomeDate'] ?? '').toString()) ??
        DateTime.now();
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    _receiptCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final amount = double.tryParse(_amountCtrl.text.trim());
    if (amount == null || amount <= 0 || _kindId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('أدخل مبلغًا صحيحًا واختر نوع الإيراد')),
      );
      return;
    }
    setState(() => _saving = true);
    final user =
        Provider.of<AuthProvider>(context, listen: false).user?.fullName ??
            'System';
    final result = await ApiService.updateIncome(
      id: widget.item['id'] as int,
      amount: amount,
      childId: widget.item['childId'] as int,
      branchId: widget.item['branchId'] as int,
      kindId: _kindId!,
      sessionId: widget.item['sessionId'] as int?,
      receiptNo: _receiptCtrl.text.trim().isEmpty ? null : _receiptCtrl.text.trim(),
      notes: _notesCtrl.text.trim().isEmpty ? null : _notesCtrl.text.trim(),
      payDate: DateTime(_date.year, _date.month, _date.day),
      useredit: user,
    );
    if (!mounted) return;
    setState(() => _saving = false);
    if (result['success'] == true) {
      Navigator.pop(context, true);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(result['message'] ?? 'فشل التعديل')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Provider.of<ThemeProvider>(context).isDark;
    return Container(
      padding: EdgeInsets.fromLTRB(
          24, 24, 24, MediaQuery.of(context).viewInsets.bottom + 24),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E1E2E) : Colors.white,
        borderRadius: const BorderRadius.only(
          topLeft: Radius.circular(30),
          topRight: Radius.circular(30),
        ),
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('تعديل إيراد — ${widget.item['childName'] ?? ''}',
                style:
                    const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 18),
            TextField(
              controller: _amountCtrl,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,2}')),
              ],
              decoration: const InputDecoration(
                labelText: 'المبلغ (ج.م)',
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.all(Radius.circular(12))),
              ),
            ),
            const SizedBox(height: 14),
            DropdownButtonFormField<int?>(
              value: _kindId,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'نوع الإيراد',
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.all(Radius.circular(12))),
              ),
              items: widget.kinds
                  .map((k) => DropdownMenuItem<int?>(
                        value: k['ID'] as int?,
                        child: Text(k['incomeKind'] ?? ''),
                      ))
                  .toList(),
              onChanged: (v) => setState(() => _kindId = v),
            ),
            const SizedBox(height: 14),
            InkWell(
              onTap: () async {
                final picked = await showDatePicker(
                  context: context,
                  initialDate: _date,
                  firstDate: DateTime(2020),
                  lastDate: DateTime(2100),
                );
                if (picked != null) setState(() => _date = picked);
              },
              child: InputDecorator(
                decoration: const InputDecoration(
                  labelText: 'تاريخ الدفع',
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.all(Radius.circular(12))),
                ),
                child: Text(_dateFormat.format(_date)),
              ),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _receiptCtrl,
              decoration: const InputDecoration(
                labelText: 'رقم الإيصال (اختياري)',
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.all(Radius.circular(12))),
              ),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _notesCtrl,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'ملحوظات',
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.all(Radius.circular(12))),
              ),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _saving ? null : _save,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF1B2A4A),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
                child: _saving
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: Colors.white))
                    : const Text('حفظ التعديل',
                        style: TextStyle(fontWeight: FontWeight.bold)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
