import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../providers/theme_provider.dart';
import '../services/checkin_service.dart';
import '../services/inventory_service.dart';

/// ═══════════════════════════════════════════════════════════════
/// 🧾 فاتورة شراء جديدة — مورد وفرع مخزون وأسطر (صنف ومتغير وكمية
///    وتكلفة وحدة). عند الحفظ تدخل البضاعة مخزون الفرع ويصبح
///    إجمالي الفاتورة دينًا على حساب المورد.
/// ═══════════════════════════════════════════════════════════════
const _teal = Color(0xFF0D9488);
const _tealDark = Color(0xFF0F766E);
const _tealDeep = Color(0xFF115E59);

class _PurchaseLine {
  int? itemId;
  int? variantId;
  int qty = 1;
  final costCtrl = TextEditingController();
  final qtyCtrl = TextEditingController(text: '1');
  void setQty(int v) {
    qty = v < 1 ? 1 : v;
    qtyCtrl.text = '$qty';
  }

  void dispose() {
    costCtrl.dispose();
    qtyCtrl.dispose();
  }
}

class PurchaseFormScreen extends StatefulWidget {
  final int? supplierId;
  final String? byName;
  const PurchaseFormScreen({super.key, this.supplierId, this.byName});
  @override
  State<PurchaseFormScreen> createState() => _PurchaseFormScreenState();
}

class _PurchaseFormScreenState extends State<PurchaseFormScreen> {
  List<SupplierRow> _suppliers = [];
  List<({int id, String name})> _branches = [];
  List<InvItem> _items = [];
  int? _supplierId;
  int? _branchId;
  DateTime _date = DateTime.now();
  final _notesCtrl = TextEditingController();
  final List<_PurchaseLine> _lines = [_PurchaseLine()];
  bool _loading = true;
  bool _saving = false;
  final _dateFmt = DateFormat('dd/MM/yyyy', 'ar_EG');

  @override
  void initState() {
    super.initState();
    _supplierId = widget.supplierId;
    _init();
  }

  @override
  void dispose() {
    _notesCtrl.dispose();
    for (final l in _lines) l.dispose();
    super.dispose();
  }

  Future<void> _init() async {
    try {
      _suppliers = await InventoryService.getSuppliers();
      final bs = await CheckinService.branchesSettings();
      _branches = bs.map((b) => (
            id: ((b['IDbranch'] ?? b['BranchID'] ?? b['branchId'] ?? b['ID']) as num).toInt(),
            name: (b['branchName'] ?? b['BranchName'] ?? b['Name'])?.toString() ?? '',
          )).toList();
      _items = (await InventoryService.getItems()).where((i) => i.isActive).toList();
      if (_branchId == null && _branches.isNotEmpty) _branchId = _branches.first.id;
      _supplierId ??= _suppliers.isNotEmpty ? _suppliers.first.id : null;
    } catch (_) {}
    if (mounted) setState(() => _loading = false);
  }

  double get _total => _lines.fold(0, (t, l) => t + l.qty * (double.tryParse(l.costCtrl.text) ?? 0));

  InvItem? _itemOf(_PurchaseLine l) {
    for (final i in _items) {
      if (i.id == l.itemId) return i;
    }
    return null;
  }

  Future<void> _save() async {
    if (_supplierId == null) { _err('اختر المورد'); return; }
    if (_branchId == null) { _err('اختر فرع المخزون'); return; }
    final lines = <({int variantId, int qty, double unitCost})>[];
    for (final l in _lines) {
      if (l.variantId == null) { _err('كل سطر يحتاج صنفًا ومتغيرًا'); return; }
      final cost = double.tryParse(l.costCtrl.text) ?? -1;
      if (cost < 0) { _err('أدخل تكلفة الوحدة لكل سطر'); return; }
      lines.add((variantId: l.variantId!, qty: l.qty, unitCost: cost));
    }
    if (lines.isEmpty) { _err('أضف سطرًا واحدًا على الأقل'); return; }
    setState(() => _saving = true);
    try {
      final r = await InventoryService.createPurchase(
        supplierId: _supplierId!,
        branchId: _branchId!,
        date: _date,
        notes: _notesCtrl.text.trim().isEmpty ? null : _notesCtrl.text.trim(),
        lines: lines,
        byName: widget.byName,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('تم حفظ فاتورة الشراء ${r.purchaseId} بإجمالي ${r.total.toStringAsFixed(0)} ج.م ✅')));
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        _err(InventoryService.errorMessage(e));
      }
    }
  }

  void _err(String m) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
  }

  Widget _glassStat(String value, String label, IconData icon) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 11),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.white.withValues(alpha: 0.25)),
        ),
        child: Column(
          children: [
            Icon(icon, color: Colors.white, size: 18),
            const SizedBox(height: 5),
            Text(value, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15), maxLines: 1, overflow: TextOverflow.ellipsis),
            const SizedBox(height: 2),
            Text(label, style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontSize: 11)),
          ],
        ),
      ),
    );
  }

  Widget _summaryRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(children: [
        Text(label, style: TextStyle(color: Colors.white.withValues(alpha: 0.9), fontSize: 13)),
        const Spacer(),
        Text(value, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 13.5)),
      ]),
    );
  }

  BoxDecoration _cardDeco(bool isDark) => BoxDecoration(
        color: isDark ? const Color(0xFF1B1B2E) : Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.05), blurRadius: 14, offset: const Offset(0, 6)),
        ],
      );

  @override
  Widget build(BuildContext context) {
    final isDark = Provider.of<ThemeProvider>(context).isDark;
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
                    const Text('فاتورة شراء جديدة',
                        style: TextStyle(color: Colors.white, fontSize: 21, fontWeight: FontWeight.bold)),
                  ]),
                  const SizedBox(height: 12),
                  Row(children: [
                    _glassStat('${_lines.length}', 'سطر', Icons.list_alt_rounded),
                    const SizedBox(width: 10),
                    _glassStat('${_lines.fold<int>(0, (t, l) => t + l.qty)}', 'قطعة', Icons.inventory_2_rounded),
                    const SizedBox(width: 10),
                    _glassStat(_total.toStringAsFixed(0), 'الإجمالي (ج.م)', Icons.payments_rounded),
                  ]),
                ],
              ),
            ),
          ),
          if (_loading)
            const SliverFillRemaining(child: Center(child: CircularProgressIndicator(color: _teal)))
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 110),
              sliver: SliverList.list(
                children: [
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: _cardDeco(isDark),
                    child: Column(
                      children: [
                        DropdownButtonFormField<int>(
                          value: _supplierId,
                          decoration: const InputDecoration(labelText: 'المورد *', border: OutlineInputBorder()),
                          items: _suppliers.map((s) => DropdownMenuItem(value: s.id, child: Text(s.name))).toList(),
                          onChanged: (v) => setState(() => _supplierId = v),
                        ),
                        const SizedBox(height: 12),
                        DropdownButtonFormField<int>(
                          value: _branchId,
                          decoration: const InputDecoration(labelText: 'تدخل مخزون فرع *', border: OutlineInputBorder()),
                          items: _branches.map((b) => DropdownMenuItem(value: b.id, child: Text(b.name))).toList(),
                          onChanged: (v) => setState(() => _branchId = v),
                        ),
                        const SizedBox(height: 12),
                        InkWell(
                          onTap: () async {
                            final d = await showDatePicker(
                              context: context,
                              initialDate: _date,
                              firstDate: DateTime(2020),
                              lastDate: DateTime(2100),
                            );
                            if (d != null) setState(() => _date = d);
                          },
                          child: InputDecorator(
                            decoration: const InputDecoration(labelText: 'تاريخ الفاتورة', border: OutlineInputBorder()),
                            child: Text(_dateFmt.format(_date)),
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _notesCtrl,
                          decoration: const InputDecoration(labelText: 'ملاحظات (اختياري)', border: OutlineInputBorder()),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  ..._lines.asMap().entries.map((e) => _lineCard(e.key, e.value, isDark)),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(colors: [_teal, _tealDark]),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Column(
                      children: [
                        _summaryRow('عدد الأسطر', '${_lines.length}'),
                        _summaryRow('إجمالي القطع', '${_lines.fold<int>(0, (t, l) => t + l.qty)}'),
                        const Divider(color: Colors.white38, height: 18),
                        Row(children: [
                          const Text('إجمالي الفاتورة',
                              style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15)),
                          const Spacer(),
                          Text('${_total.toStringAsFixed(0)} ج.م',
                              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18)),
                        ]),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: () => setState(() => _lines.add(_PurchaseLine())),
                    icon: const Icon(Icons.add_rounded),
                    label: const Text('إضافة سطر'),
                  ),
                ],
              ),
            ),
        ],
      ),
      bottomNavigationBar: Container(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 18),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF141422) : Colors.white,
          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.08), blurRadius: 12, offset: const Offset(0, -3))],
        ),
        child: Row(children: [
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('إجمالي الفاتورة', style: TextStyle(fontSize: 11.5, color: isDark ? Colors.white54 : Colors.black45)),
              Text('${_total.toStringAsFixed(0)} ج.م',
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: _tealDark)),
            ],
          ),
          const SizedBox(width: 14),
          Expanded(
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: _teal,
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
              onPressed: _saving ? null : _save,
              icon: _saving
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                  : const Icon(Icons.save_rounded, size: 19),
              label: const Text('حفظ الفاتورة ودخول المخزون', style: TextStyle(fontWeight: FontWeight.bold)),
            ),
          ),
        ]),
      ),
    );
  }

  Widget _lineCard(int index, _PurchaseLine line, bool isDark) {
    final item = _itemOf(line);
    final variants = item?.variants.where((v) => v.isActive).toList() ?? [];
    final lineTotal = line.qty * (double.tryParse(line.costCtrl.text) ?? 0);
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: _cardDeco(isDark),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Container(
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(color: _teal.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(10)),
              child: const Icon(Icons.receipt_long_rounded, color: _teal, size: 16),
            ),
            const SizedBox(width: 8),
            Text('سطر ${index + 1}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5)),
            const Spacer(),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(color: _teal.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(16)),
              child: Text('${lineTotal.toStringAsFixed(0)} ج.م',
                  style: const TextStyle(color: _tealDark, fontWeight: FontWeight.bold, fontSize: 12.5)),
            ),
            if (_lines.length > 1)
              IconButton(
                icon: const Icon(Icons.delete_outline_rounded, color: Color(0xFFEF4444), size: 20),
                onPressed: () => setState(() {
                  line.dispose();
                  _lines.removeAt(index);
                }),
              ),
          ]),
          const SizedBox(height: 10),
          DropdownButtonFormField<int>(
            value: line.itemId,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'الصنف', border: OutlineInputBorder(), isDense: true),
            items: _items.map((i) => DropdownMenuItem(value: i.id, child: Text(i.name, overflow: TextOverflow.ellipsis))).toList(),
            onChanged: (v) => setState(() {
              line.itemId = v;
              final vs = _items.where((i) => i.id == v).first.variants.where((x) => x.isActive).toList();
              line.variantId = vs.isNotEmpty ? vs.first.id : null;
            }),
          ),
          if (item != null) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: variants.map((v) {
                final sel = line.variantId == v.id;
                return ChoiceChip(
                  label: Text(v.label),
                  selected: sel,
                  selectedColor: _teal,
                  labelStyle: TextStyle(color: sel ? Colors.white : null, fontWeight: FontWeight.w600),
                  onSelected: (_) => setState(() => line.variantId = v.id),
                );
              }).toList(),
            ),
          ],
          const SizedBox(height: 12),
          Row(children: [
            const Text('الكمية', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
            const SizedBox(width: 8),
            IconButton(
              onPressed: line.qty > 1 ? () => setState(() => line.setQty(line.qty - 1)) : null,
              icon: const Icon(Icons.remove_circle_outline_rounded),
            ),
            SizedBox(
              width: 86,
              child: TextField(
                controller: line.qtyCtrl,
                textAlign: TextAlign.center,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                decoration: const InputDecoration(isDense: true, border: OutlineInputBorder()),
                onChanged: (v) {
                  final n = int.tryParse(v);
                  if (n != null && n > 0) setState(() => line.qty = n);
                },
                onTapOutside: (_) {
                  if (line.qtyCtrl.text.isEmpty ||
                      (int.tryParse(line.qtyCtrl.text) ?? 0) < 1) {
                    line.setQty(line.qty);
                  }
                },
              ),
            ),
            IconButton(
              onPressed: () => setState(() => line.setQty(line.qty + 1)),
              icon: const Icon(Icons.add_circle_outline_rounded),
            ),
            const Spacer(),
            SizedBox(
              width: 120,
              child: TextField(
                controller: line.costCtrl,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,2}'))],
                decoration: const InputDecoration(labelText: 'تكلفة الوحدة', suffixText: 'ج.م', border: OutlineInputBorder(), isDense: true),
                onChanged: (_) => setState(() {}),
              ),
            ),
          ]),
        ],
      ),
    );
  }
}
