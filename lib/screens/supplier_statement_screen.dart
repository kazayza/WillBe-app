import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../providers/theme_provider.dart';
import '../services/checkin_service.dart';
import '../services/inventory_service.dart';
import 'purchase_form_screen.dart';
import 'purchase_detail_screen.dart';

/// ═══════════════════════════════════════════════════════════════
/// 📒 كشف حساب مورد — فواتير الشراء بأسطرها ومدفوعها وباقيها،
///    وسجل زمني (فاتورة + / دفعة −) برصيد جارٍ، مع تسجيل دفعة
///    جديدة تنشئ مصروفًا حقيقيًا مرتبطًا بالمورد تلقائيًا.
/// ═══════════════════════════════════════════════════════════════
const _teal = Color(0xFF0D9488);
const _tealDark = Color(0xFF0F766E);
const _tealDeep = Color(0xFF115E59);

class SupplierStatementScreen extends StatefulWidget {
  final SupplierRow supplier;
  final String? byName;
  const SupplierStatementScreen({super.key, required this.supplier, this.byName});
  @override
  State<SupplierStatementScreen> createState() => _SupplierStatementScreenState();
}

class _SupplierStatementScreenState extends State<SupplierStatementScreen> {
  Map<String, dynamic>? _statement;
  List<PurchaseRow> _purchases = [];
  bool _loading = true;
  final _dateFmt = DateFormat('dd/MM/yyyy', 'ar_EG');

  @override
  void initState() {
    super.initState();
    _load();
  }

  BoxDecoration _cardDeco(bool isDark) => BoxDecoration(
        color: isDark ? const Color(0xFF1B1B2E) : Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.05), blurRadius: 14, offset: const Offset(0, 6)),
        ],
      );

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final st = await InventoryService.supplierStatement(widget.supplier.id);
      final ps = await InventoryService.getPurchases(supplierId: widget.supplier.id);
      if (mounted) setState(() { _statement = st; _purchases = ps; _loading = false; });
    } catch (e) {
      if (mounted) {
        setState(() => _loading = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(InventoryService.errorMessage(e))));
      }
    }
  }

  Future<void> _newPurchase() async {
    final done = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => PurchaseFormScreen(supplierId: widget.supplier.id, byName: widget.byName)),
    );
    if (done == true) _load();
  }

  Future<void> _pay() async {
    // فروع الدفع + فواتير مفتوحة للربط الاختياري
    List<({int id, String name})> branches = [];
    try {
      final bs = await CheckinService.branchesSettings();
      branches = bs.map((b) => (
            id: ((b['IDbranch'] ?? b['BranchID'] ?? b['branchId'] ?? b['ID']) as num).toInt(),
            name: (b['branchName'] ?? b['BranchName'] ?? b['Name'])?.toString() ?? '',
          )).toList();
    } catch (_) {}
    if (!mounted) return;
    final amountCtrl = TextEditingController();
    int? branchId = branches.isNotEmpty ? branches.first.id : null;
    int? purchaseId;
    final openPurchases = _purchases.where((p) => p.remaining > 0).toList();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: Text('دفعة لـ ${widget.supplier.name}'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: amountCtrl,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,2}'))],
                  decoration: const InputDecoration(labelText: 'مبلغ الدفعة (ج.م) *', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<int>(
                  value: branchId,
                  decoration: const InputDecoration(labelText: 'فرع الدفع', border: OutlineInputBorder()),
                  items: branches.map((b) => DropdownMenuItem(value: b.id, child: Text(b.name))).toList(),
                  onChanged: (v) => setDlg(() => branchId = v),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<int?>(
                  value: purchaseId,
                  decoration: const InputDecoration(labelText: 'تخصيص لفاتورة (اختياري)', border: OutlineInputBorder()),
                  items: [
                    const DropdownMenuItem<int?>(value: null, child: Text('دفعة عامة على الحساب')),
                    ...openPurchases.map((p) => DropdownMenuItem<int?>(
                          value: p.id,
                          child: Text('فاتورة ${p.id} — باقي ${p.remaining.toStringAsFixed(0)} ج.م'),
                        )),
                  ],
                  onChanged: (v) => setDlg(() => purchaseId = v),
                ),
                const SizedBox(height: 8),
                const Text('ستُسجَّل الدفعة مصروفًا حقيقيًا في شاشة المصروفات مرتبطًا بهذا المورد',
                    style: TextStyle(fontSize: 11.5, color: Colors.grey)),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: _teal),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('تسجيل الدفعة'),
            ),
          ],
        ),
      ),
    );
    if (ok != true) return;
    final amount = double.tryParse(amountCtrl.text) ?? 0;
    if (amount <= 0 || branchId == null) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('أدخل مبلغًا صحيحًا واختر فرع الدفع')));
      return;
    }
    try {
      await InventoryService.paySupplier(widget.supplier.id,
          amount: amount, purchaseId: purchaseId, branchId: branchId!, byName: widget.byName);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم تسجيل الدفعة ✅')));
        _load();
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(InventoryService.errorMessage(e))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Provider.of<ThemeProvider>(context).isDark;
    final totals = (_statement?['totals'] as Map?)?.cast<String, dynamic>() ?? {};
    final remaining = (totals['remaining'] as num?)?.toDouble() ?? widget.supplier.remaining;
    final totalPurchases = (totals['totalPurchases'] as num?)?.toDouble() ?? 0;
    final totalPaid = (totals['totalPaid'] as num?)?.toDouble() ?? 0;
    final rows = ((_statement?['rows'] as List?) ?? [])
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList()
        .reversed
        .toList();
    return Scaffold(
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          SliverToBoxAdapter(
            child: Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(colors: [_teal, _tealDark, _tealDeep], begin: Alignment.topRight, end: Alignment.bottomLeft),
                borderRadius: BorderRadius.only(bottomLeft: Radius.circular(30), bottomRight: Radius.circular(30)),
              ),
              padding: const EdgeInsets.fromLTRB(20, 52, 20, 22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white, size: 19),
                    ),
                    Expanded(
                      child: Text('كشف حساب — ${widget.supplier.name}',
                          style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold),
                          maxLines: 1, overflow: TextOverflow.ellipsis),
                    ),
                  ]),
                  const SizedBox(height: 12),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: Colors.white.withValues(alpha: 0.25)),
                    ),
                    child: Column(
                      children: [
                        Text(remaining > 0 ? 'الباقي عليك لهذا المورد' : 'لا مديونية على هذا المورد',
                            style: TextStyle(color: Colors.white.withValues(alpha: 0.9), fontSize: 12.5)),
                        const SizedBox(height: 4),
                        Text('${remaining.toStringAsFixed(0)} ج.م',
                            style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.bold)),
                        const SizedBox(height: 6),
                        Text('مشتريات ${totalPurchases.toStringAsFixed(0)} • مدفوع ${totalPaid.toStringAsFixed(0)}',
                            style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontSize: 12)),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(children: [
                    Expanded(
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(backgroundColor: Colors.white, foregroundColor: _tealDeep),
                        onPressed: _newPurchase,
                        icon: const Icon(Icons.add_shopping_cart_rounded, size: 18),
                        label: const Text('فاتورة شراء', style: TextStyle(fontWeight: FontWeight.bold)),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(backgroundColor: Colors.white.withValues(alpha: 0.22), foregroundColor: Colors.white),
                        onPressed: _pay,
                        icon: const Icon(Icons.payments_rounded, size: 18),
                        label: const Text('تسجيل دفعة', style: TextStyle(fontWeight: FontWeight.bold)),
                      ),
                    ),
                  ]),
                ],
              ),
            ),
          ),
          if (_loading)
            const SliverFillRemaining(child: Center(child: CircularProgressIndicator(color: _teal)))
          else ...[
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 18, 16, 6),
                child: Text('فواتير الشراء (${_purchases.length})',
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              ),
            ),
            if (_purchases.isEmpty)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  child: Text('لا توجد فواتير بعد', style: TextStyle(color: isDark ? Colors.white54 : Colors.black45)),
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
                sliver: SliverList.builder(
                  itemCount: _purchases.length,
                  itemBuilder: (_, i) => _purchaseCard(_purchases[i], isDark),
                ),
              ),
            SliverToBoxAdapter(
              child: const Padding(
                padding: EdgeInsets.fromLTRB(16, 16, 16, 6),
                child: Text('سجل الحساب', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              ),
            ),
            if (rows.isEmpty)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  child: Text('لا حركات بعد', style: TextStyle(color: isDark ? Colors.white54 : Colors.black45)),
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 30),
                sliver: SliverList.builder(
                  itemCount: rows.length,
                  itemBuilder: (_, i) => _statementRow(rows[i], isDark),
                ),
              ),
          ],
        ],
      ),
    );
  }

  Widget _purchaseCard(PurchaseRow p, bool isDark) {
    final progress = p.total > 0 ? (p.paid / p.total).clamp(0.0, 1.0) : 0.0;
    final settled = p.remaining <= 0;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: _cardDeco(isDark),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () {
            final payments = ((_statement?['rows'] as List?) ?? [])
                .map((e) => Map<String, dynamic>.from(e as Map))
                .where((r) => r['Type'] == 'payment' && r['PurchaseID'] == p.id)
                .toList();
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => PurchaseDetailScreen(
                  purchase: p,
                  supplierName: widget.supplier.name,
                  payments: payments,
                ),
              ),
            );
          },
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
          Row(children: [
            Container(
              padding: const EdgeInsets.all(9),
              decoration: BoxDecoration(color: _teal.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(12)),
              child: const Icon(Icons.receipt_rounded, color: _teal, size: 19),
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('فاتورة شراء ${p.id}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14.5)),
                Text(p.date != null ? _dateFmt.format(p.date!) : '',
                    style: TextStyle(fontSize: 11.5, color: isDark ? Colors.white54 : Colors.black45)),
              ],
            ),
            const Spacer(),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
              decoration: BoxDecoration(
                color: (settled ? const Color(0xFF10B981) : const Color(0xFFEF4444)).withValues(alpha: 0.13),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Text(settled ? 'مسددة بالكامل' : 'باقٍ ${p.remaining.toStringAsFixed(0)} ج.م',
                  style: TextStyle(color: settled ? const Color(0xFF059669) : const Color(0xFFDC2626), fontSize: 10.5, fontWeight: FontWeight.bold)),
            ),
          ]),
          const SizedBox(height: 12),
          ...p.lines.map((l) => Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(children: [
                  Expanded(
                    child: Text('${l.itemName} — ${l.variantLabel}',
                        style: TextStyle(fontSize: 12.5, color: isDark ? Colors.white70 : Colors.black87)),
                  ),
                  Text('${l.qty} × ${l.unitCost.toStringAsFixed(0)}',
                      style: TextStyle(fontSize: 12, color: isDark ? Colors.white54 : Colors.black45)),
                  const SizedBox(width: 10),
                  SizedBox(
                    width: 74,
                    child: Text('${(l.qty * l.unitCost).toStringAsFixed(0)} ج.م',
                        textAlign: TextAlign.left,
                        style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold)),
                  ),
                ]),
              )),
          const Divider(height: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 7,
              backgroundColor: _teal.withValues(alpha: 0.15),
              valueColor: const AlwaysStoppedAnimation(_teal),
            ),
          ),
          const SizedBox(height: 6),
          Row(children: [
            Text('الإجمالي ${p.total.toStringAsFixed(0)}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
            const Spacer(),
            Text('مدفوع ${p.paid.toStringAsFixed(0)}', style: const TextStyle(fontSize: 12, color: Color(0xFF10B981), fontWeight: FontWeight.w600)),
            const SizedBox(width: 10),
            Text('باقٍ ${p.remaining.toStringAsFixed(0)}',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: p.remaining > 0 ? const Color(0xFFEF4444) : const Color(0xFF10B981))),
          ]),
          if (p.notes != null && p.notes!.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(p.notes!, style: TextStyle(fontSize: 11.5, color: isDark ? Colors.white38 : Colors.black38)),
            ),
          const SizedBox(height: 8),
          Row(children: [
            Icon(Icons.open_in_full_rounded, size: 13, color: isDark ? Colors.white38 : Colors.black38),
            const SizedBox(width: 5),
            Text('اضغط لعرض الفاتورة كاملة ودفعاتها',
                style: TextStyle(fontSize: 11.5, color: isDark ? Colors.white38 : Colors.black38)),
          ]),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _statementRow(Map<String, dynamic> r, bool isDark) {
    final isPurchase = r['Type'] == 'purchase';
    final signed = (r['Signed'] as num?)?.toDouble() ?? 0;
    final balance = (r['Balance'] as num?)?.toDouble() ?? 0;
    final date = r['RowDate'] != null ? DateTime.tryParse(r['RowDate'].toString()) : null;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: _cardDeco(isDark),
      child: Row(children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: (isPurchase ? const Color(0xFFEF4444) : const Color(0xFF10B981)).withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(isPurchase ? Icons.shopping_cart_rounded : Icons.payments_rounded,
              size: 17, color: isPurchase ? const Color(0xFFEF4444) : const Color(0xFF10B981)),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(isPurchase ? 'فاتورة شراء ${r['RefID']}' : 'دفعة — مصروف ${r['RefID']}',
                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
              Text(date != null ? _dateFmt.format(date) : '',
                  style: TextStyle(fontSize: 11.5, color: isDark ? Colors.white38 : Colors.black38)),
            ],
          ),
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text('${signed >= 0 ? '+' : '−'}${signed.abs().toStringAsFixed(0)} ج.م',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13,
                    color: isPurchase ? const Color(0xFFEF4444) : const Color(0xFF10B981))),
            Text('الرصيد ${balance.toStringAsFixed(0)}',
                style: TextStyle(fontSize: 11, color: isDark ? Colors.white54 : Colors.black45)),
          ],
        ),
      ]),
    );
  }
}
