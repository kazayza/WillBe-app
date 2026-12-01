import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';
import '../providers/theme_provider.dart';
import '../services/inventory_service.dart';

/// ═══════════════════════════════════════════════════════════════
/// 🧒 مستحقات الأصناف — مبيعات الأصناف التي دفع ولي الأمر جزءًا
///    من ثمنها: لكل بيع إجماليه ومدفوعه وباقيه، وزر سداد يسجّل
///    إيرادًا مرتبطًا بالبيع دون مساس بالمخزون مرة ثانية.
/// ═══════════════════════════════════════════════════════════════
const _teal = Color(0xFF0D9488);
const _tealDark = Color(0xFF0F766E);
const _tealDeep = Color(0xFF115E59);

class ItemSalesScreen extends StatefulWidget {
  const ItemSalesScreen({super.key});
  @override
  State<ItemSalesScreen> createState() => _ItemSalesScreenState();
}

class _ItemSalesScreenState extends State<ItemSalesScreen> {
  List<ItemSaleRow> _rows = [];
  bool _loading = true;
  bool _openOnly = true;
  String _query = '';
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

  String _norm(String t) => t
      .toLowerCase()
      .replaceAll(RegExp(r'[ً-ٰٟ]'), '')
      .replaceAll(RegExp(r'[أإآٱ]'), 'ا')
      .replaceAll('ؤ', 'و')
      .replaceAll('ئ', 'ي')
      .replaceAll('ة', 'ه')
      .replaceAll('ى', 'ي')
      .trim();

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final rows = await InventoryService.getItemSales(openOnly: _openOnly);
      if (mounted) setState(() { _rows = rows; _loading = false; });
    } catch (e) {
      if (mounted) {
        setState(() => _loading = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(InventoryService.errorMessage(e))));
      }
    }
  }

  String? get _myName => Provider.of<AuthProvider>(context, listen: false).user?.fullName;

  Future<void> _pay(ItemSaleRow s) async {
    final amountCtrl = TextEditingController(text: s.remaining.toStringAsFixed(0));
    final receiptCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('سداد باقي — ${s.childName}'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('${s.itemName} — ${s.variantLabel} • الكمية ${s.qty}',
                  style: const TextStyle(fontWeight: FontWeight.w600)),
              const SizedBox(height: 4),
              Text('الإجمالي ${s.total.toStringAsFixed(0)} • مدفوع ${s.paid.toStringAsFixed(0)} • الباقي ${s.remaining.toStringAsFixed(0)} ج.م',
                  style: const TextStyle(fontSize: 12.5, color: Colors.grey)),
              const SizedBox(height: 14),
              TextField(
                controller: amountCtrl,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,2}'))],
                decoration: const InputDecoration(labelText: 'مبلغ السداد (ج.م) *', border: OutlineInputBorder()),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: receiptCtrl,
                decoration: const InputDecoration(labelText: 'رقم الإيصال (اختياري)', border: OutlineInputBorder()),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: _teal),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('تسجيل السداد'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final amount = double.tryParse(amountCtrl.text) ?? 0;
    if (amount <= 0) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('أدخل مبلغًا صحيحًا')));
      return;
    }
    try {
      final remaining = await InventoryService.payItemSale(s.id,
          amount: amount,
          userAdd: _myName,
          receiptNo: receiptCtrl.text.trim().isEmpty ? null : receiptCtrl.text.trim());
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(remaining > 0
                ? 'تم السداد ✅ — الباقي الآن ${remaining.toStringAsFixed(0)} ج.م'
                : 'تم سداد كامل الباقي ✅')));
        _load();
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(InventoryService.errorMessage(e))));
    }
  }

  Widget _glassStat(String value, String label, IconData icon) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.white.withValues(alpha: 0.25)),
        ),
        child: Column(
          children: [
            Icon(icon, color: Colors.white, size: 19),
            const SizedBox(height: 6),
            Text(value, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15.5), maxLines: 1, overflow: TextOverflow.ellipsis),
            const SizedBox(height: 2),
            Text(label, style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontSize: 11), textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Provider.of<ThemeProvider>(context).isDark;
    final shown = _query.isEmpty
        ? _rows
        : _rows.where((r) => _norm(r.childName).contains(_norm(_query)) || _norm(r.itemName).contains(_norm(_query))).toList();
    final totalDue = _rows.fold<double>(0, (t, r) => t + r.remaining);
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
                    const Text('مستحقات الأصناف',
                        style: TextStyle(color: Colors.white, fontSize: 21, fontWeight: FontWeight.bold)),
                  ]),
                  const SizedBox(height: 14),
                  Row(children: [
                    _glassStat('${_rows.length}', 'عملية بيع', Icons.shopping_bag_rounded),
                    const SizedBox(width: 10),
                    _glassStat(totalDue.toStringAsFixed(0), 'إجمالي المستحق (ج.م)', Icons.account_balance_wallet_rounded),
                  ]),
                ],
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
              child: Column(
                children: [
                  TextField(
                    decoration: InputDecoration(
                      hintText: 'ابحث باسم الطفل أو الصنف',
                      prefixIcon: const Icon(Icons.search_rounded),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                      isDense: true,
                    ),
                    onChanged: (v) => setState(() => _query = v),
                  ),
                  const SizedBox(height: 10),
                  Row(children: [
                    ChoiceChip(
                      label: const Text('المستحقة فقط'),
                      selected: _openOnly,
                      selectedColor: _teal,
                      labelStyle: TextStyle(color: _openOnly ? Colors.white : null, fontWeight: FontWeight.w600),
                      onSelected: (_) { if (!_openOnly) { setState(() => _openOnly = true); _load(); } },
                    ),
                    const SizedBox(width: 8),
                    ChoiceChip(
                      label: const Text('الكل'),
                      selected: !_openOnly,
                      selectedColor: _teal,
                      labelStyle: TextStyle(color: !_openOnly ? Colors.white : null, fontWeight: FontWeight.w600),
                      onSelected: (_) { if (_openOnly) { setState(() => _openOnly = false); _load(); } },
                    ),
                  ]),
                ],
              ),
            ),
          ),
          if (_loading)
            const SliverFillRemaining(child: Center(child: CircularProgressIndicator(color: _teal)))
          else if (shown.isEmpty)
            SliverFillRemaining(
              child: Center(
                child: Text(_openOnly ? 'لا توجد مستحقات مفتوحة — الكل مسدد' : 'لا توجد مبيعات أصناف بعد',
                    style: TextStyle(color: isDark ? Colors.white54 : Colors.black45, fontSize: 15)),
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 30),
              sliver: SliverList.builder(
                itemCount: shown.length,
                itemBuilder: (_, i) => _saleCard(shown[i], isDark),
              ),
            ),
        ],
      ),
    );
  }

  Widget _saleCard(ItemSaleRow s, bool isDark) {
    final settled = s.remaining <= 0;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: _cardDeco(isDark),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            CircleAvatar(
              radius: 19,
              backgroundColor: _teal.withValues(alpha: 0.14),
              child: Text(s.childName.isNotEmpty ? s.childName.characters.first : '؟',
                  style: const TextStyle(color: _tealDark, fontWeight: FontWeight.bold, fontSize: 15)),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(s.childName, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14.5)),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
              decoration: BoxDecoration(
                color: (settled ? const Color(0xFF10B981) : const Color(0xFFF59E0B)).withValues(alpha: 0.13),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Text(settled ? 'مسدد بالكامل' : 'باقٍ ${s.remaining.toStringAsFixed(0)} ج.م',
                  style: TextStyle(color: settled ? const Color(0xFF059669) : const Color(0xFFB45309), fontSize: 10.5, fontWeight: FontWeight.bold)),
            ),
          ]),
          const SizedBox(height: 9),
          Text('${s.itemName} — ${s.variantLabel} • الكمية ${s.qty} × ${s.unitPrice.toStringAsFixed(0)}',
              style: TextStyle(fontSize: 12.5, color: isDark ? Colors.white70 : Colors.black87)),
          const SizedBox(height: 4),
          Text('الإجمالي ${s.total.toStringAsFixed(0)} • مدفوع ${s.paid.toStringAsFixed(0)}${s.createdAt != null ? ' • ${_dateFmt.format(s.createdAt!)}' : ''}${s.isFree ? ' • أول مرة مجانًا' : ''}',
              style: TextStyle(fontSize: 11.5, color: isDark ? Colors.white38 : Colors.black38)),
          if (s.total > 0) ...[
            const SizedBox(height: 10),
            Row(children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: (s.paid / s.total).clamp(0.0, 1.0),
                    minHeight: 6,
                    backgroundColor: isDark ? Colors.white10 : const Color(0xFFE2E8F0),
                    valueColor: AlwaysStoppedAnimation(settled ? const Color(0xFF10B981) : _teal),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Text('دفع ${(s.paid / s.total * 100).toStringAsFixed(0)}٪',
                  style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: isDark ? Colors.white54 : Colors.black54)),
            ]),
          ],
          if (!settled) ...[
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: _teal),
                onPressed: () => _pay(s),
                icon: const Icon(Icons.payments_rounded, size: 18),
                label: const Text('سداد الباقي'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
