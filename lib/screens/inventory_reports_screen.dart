import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../providers/theme_provider.dart';
import '../services/checkin_service.dart';
import '../services/inventory_service.dart';

/// ═══════════════════════════════════════════════════════════════
/// 📈 تقارير المخزون — مبيعات الأصناف في فترة (كمية وإيراد وعمليات
///    مجانية)، وسجل حركة أي متغير من دفتر الحركات كاملًا.
///    التصميم بلغة شاشتي البصمة والملف: بطل متدرج وبطاقات ناعمة.
/// ═══════════════════════════════════════════════════════════════
const _teal = Color(0xFF0D9488);
const _tealDark = Color(0xFF0F766E);
const _tealDeep = Color(0xFF115E59);

const _moveLabels = {
  'opening': 'رصيد افتتاحي',
  'purchase': 'شراء',
  'purchase_return': 'مرتجع شراء',
  'sale': 'بيع',
  'sale_return': 'مرتجع بيع',
  'transfer_out': 'تحويل صادر',
  'transfer_in': 'تحويل وارد',
  'adjust': 'تسوية جرد',
};

class InventoryReportsScreen extends StatefulWidget {
  const InventoryReportsScreen({super.key});
  @override
  State<InventoryReportsScreen> createState() => _InventoryReportsScreenState();
}

class _InventoryReportsScreenState extends State<InventoryReportsScreen> {
  List<({int id, String name})> _branches = [];
  int? _branchId;
  String _period = 'month'; // today / week / month / all
  List<Map<String, dynamic>> _sales = [];
  bool _loadingSales = true;

  List<InvItem> _items = [];
  int? _itemId;
  int? _variantId;
  List<Map<String, dynamic>> _moves = [];
  bool _loadingMoves = false;

  final _moneyFmt = NumberFormat('#,###', 'ar_EG');
  final _dateFmt = DateFormat('dd/MM/yyyy hh:mm a', 'ar_EG');

  InvItem? get _item {
    for (final i in _items) {
      if (i.id == _itemId) return i;
    }
    return null;
  }

  @override
  void initState() {
    super.initState();
    _init();
  }

  BoxDecoration _cardDeco(bool isDark) => BoxDecoration(
        color: isDark ? const Color(0xFF1B1B2E) : Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.05), blurRadius: 14, offset: const Offset(0, 6)),
        ],
      );

  Future<void> _init() async {
    try {
      final bs = await CheckinService.branchesSettings();
      _branches = bs.map((b) => (
            id: ((b['IDbranch'] ?? b['BranchID'] ?? b['branchId'] ?? b['ID']) as num).toInt(),
            name: (b['branchName'] ?? b['BranchName'] ?? b['Name'])?.toString() ?? '',
          )).toList();
      _items = (await InventoryService.getItems()).where((i) => i.isActive).toList();
    } catch (_) {}
    if (mounted) setState(() {});
    _loadSales();
  }

  (DateTime?, DateTime?) _range() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    return switch (_period) {
      'today' => (today, today),
      'week' => (today.subtract(const Duration(days: 6)), today),
      'month' => (DateTime(now.year, now.month, 1), today),
      _ => (null, null),
    };
  }

  Future<void> _loadSales() async {
    setState(() => _loadingSales = true);
    try {
      final (from, to) = _range();
      final rows = await InventoryService.itemSalesReport(from: from, to: to, branchId: _branchId);
      if (mounted) setState(() { _sales = rows; _loadingSales = false; });
    } catch (e) {
      if (mounted) {
        setState(() => _loadingSales = false);
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(InventoryService.errorMessage(e))));
      }
    }
  }

  Future<void> _loadMoves() async {
    if (_variantId == null) return;
    setState(() => _loadingMoves = true);
    try {
      final rows = await InventoryService.getMovements(_variantId!, branchId: _branchId);
      if (mounted) setState(() { _moves = rows; _loadingMoves = false; });
    } catch (e) {
      if (mounted) {
        setState(() => _loadingMoves = false);
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(InventoryService.errorMessage(e))));
      }
    }
  }

  Widget _glassStat(String value, String label, IconData icon) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
        decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(16)),
        child: Column(children: [
          Icon(icon, color: Colors.white, size: 18),
          const SizedBox(height: 4),
          Text(value, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14.5), overflow: TextOverflow.ellipsis),
          Text(label, style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontSize: 9.5), overflow: TextOverflow.ellipsis),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Provider.of<ThemeProvider>(context).isDark;
    final bg = isDark ? const Color(0xFF0F0F1E) : const Color(0xFFF5F7FA);
    final totalRevenue = _sales.fold<double>(0, (a, r) => a + ((r['Revenue'] as num?)?.toDouble() ?? 0));
    final totalQty = _sales.fold<int>(0, (a, r) => a + ((r['QtySold'] as num?)?.toInt() ?? 0));
    final totalFree = _sales.fold<int>(0, (a, r) => a + ((r['FreeOps'] as num?)?.toInt() ?? 0));

    return Scaffold(
      backgroundColor: bg,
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
                    const Text('تقارير المخزون',
                        style: TextStyle(color: Colors.white, fontSize: 21, fontWeight: FontWeight.bold)),
                  ]),
                  const SizedBox(height: 14),
                  Row(children: [
                    _glassStat('${_moneyFmt.format(totalRevenue)} ج.م', 'إيراد المبيعات', Icons.payments_rounded),
                    const SizedBox(width: 10),
                    _glassStat('$totalQty', 'قطعة مباعة', Icons.shopping_bag_rounded),
                    const SizedBox(width: 10),
                    _glassStat('$totalFree', 'عملية مجانية', Icons.card_giftcard_rounded),
                  ]),
                ],
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    Expanded(
                      child: Wrap(
                        spacing: 8,
                        children: [
                          ('today', 'اليوم'),
                          ('week', 'آخر ٧ أيام'),
                          ('month', 'هذا الشهر'),
                          ('all', 'الكل'),
                        ].map((f) {
                          final sel = _period == f.$1;
                          return ChoiceChip(
                            label: Text(f.$2),
                            selected: sel,
                            selectedColor: _teal,
                            labelStyle: TextStyle(color: sel ? Colors.white : null, fontWeight: FontWeight.w600),
                            onSelected: (_) {
                              setState(() => _period = f.$1);
                              _loadSales();
                            },
                          );
                        }).toList(),
                      ),
                    ),
                  ]),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<int?>(
                    value: _branchId,
                    decoration: InputDecoration(
                      labelText: 'الفرع',
                      isDense: true,
                      filled: true,
                      fillColor: isDark ? const Color(0xFF1B1B2E) : Colors.white,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
                    ),
                    items: [
                      const DropdownMenuItem<int?>(value: null, child: Text('كل الفروع')),
                      ..._branches.map((b) => DropdownMenuItem<int?>(value: b.id, child: Text(b.name))),
                    ],
                    onChanged: (v) {
                      setState(() => _branchId = v);
                      _loadSales();
                      _loadMoves();
                    },
                  ),
                  const SizedBox(height: 18),
                  const Text('مبيعات الأصناف', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                ],
              ),
            ),
          ),
          if (_loadingSales)
            const SliverToBoxAdapter(
                child: Padding(padding: EdgeInsets.all(32), child: Center(child: CircularProgressIndicator(color: _teal))))
          else if (_sales.isEmpty)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: Center(
                  child: Text('لا مبيعات مرتبطة بالمخزون في هذه الفترة',
                      style: TextStyle(color: isDark ? Colors.white54 : Colors.black45)),
                ),
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
              sliver: SliverList.builder(
                itemCount: _sales.length,
                itemBuilder: (_, i) {
                  final r = _sales[i];
                  final free = (r['FreeOps'] as num?)?.toInt() ?? 0;
                  return Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(14),
                    decoration: _cardDeco(isDark),
                    child: Row(children: [
                      Container(
                        padding: const EdgeInsets.all(9),
                        decoration: BoxDecoration(color: _teal.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(12)),
                        child: const Icon(Icons.shopping_bag_rounded, color: _teal, size: 19),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('${r['ItemName']} — ${r['VariantLabel']}',
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5)),
                            Text('الكمية ${(r['QtySold'] as num?)?.toInt() ?? 0} • عمليات ${(r['Operations'] as num?)?.toInt() ?? 0}${free > 0 ? ' • منها $free مجانية' : ''}',
                                style: TextStyle(fontSize: 11.5, color: isDark ? Colors.white54 : Colors.black45)),
                          ],
                        ),
                      ),
                      Text('${_moneyFmt.format((r['Revenue'] as num?)?.toDouble() ?? 0)} ج.م',
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5, color: _tealDark)),
                    ]),
                  );
                },
              ),
            ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('سجل حركة صنف', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<int>(
                    value: _itemId,
                    decoration: InputDecoration(
                      labelText: 'الصنف',
                      isDense: true,
                      filled: true,
                      fillColor: isDark ? const Color(0xFF1B1B2E) : Colors.white,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
                    ),
                    items: _items.map((i) => DropdownMenuItem<int>(value: i.id, child: Text(i.name))).toList(),
                    onChanged: (v) {
                      setState(() {
                        _itemId = v;
                        final actives = _item?.variants.where((x) => x.isActive).toList() ?? [];
                        _variantId = actives.isNotEmpty ? actives.first.id : null;
                      });
                      _loadMoves();
                    },
                  ),
                  const SizedBox(height: 10),
                  if (_item != null)
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: _item!.variants.where((v) => v.isActive).map((v) {
                        final sel = _variantId == v.id;
                        return ChoiceChip(
                          label: Text(v.label),
                          selected: sel,
                          selectedColor: _teal,
                          labelStyle: TextStyle(color: sel ? Colors.white : null, fontWeight: FontWeight.w600),
                          onSelected: (_) {
                            setState(() => _variantId = v.id);
                            _loadMoves();
                          },
                        );
                      }).toList(),
                    ),
                ],
              ),
            ),
          ),
          if (_loadingMoves)
            const SliverToBoxAdapter(
                child: Padding(padding: EdgeInsets.all(28), child: Center(child: CircularProgressIndicator(color: _teal))))
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 30),
              sliver: SliverList.builder(
                itemCount: _moves.length,
                itemBuilder: (_, i) {
                  final m = _moves[i];
                  final qty = (m['QtyChange'] as num?)?.toInt() ?? 0;
                  final type = m['MovementType']?.toString() ?? '';
                  final date = DateTime.tryParse(m['CreatedAt']?.toString() ?? '');
                  return Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                    decoration: _cardDeco(isDark),
                    child: Row(children: [
                      Container(
                        width: 52,
                        alignment: Alignment.center,
                        padding: const EdgeInsets.symmetric(vertical: 5),
                        decoration: BoxDecoration(
                          color: (qty >= 0 ? const Color(0xFF10B981) : const Color(0xFFEF4444)).withValues(alpha: 0.13),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(qty > 0 ? '+$qty' : '$qty',
                            style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: qty >= 0 ? const Color(0xFF10B981) : const Color(0xFFEF4444))),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(_moveLabels[type] ?? type,
                                style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                            Text(
                              '${date != null ? _dateFmt.format(date) : ''}${(m['Notes']?.toString() ?? '').isNotEmpty ? ' • ${m['Notes']}' : ''}${(m['CreatedBy']?.toString() ?? '').isNotEmpty ? ' • ${m['CreatedBy']}' : ''}',
                              style: TextStyle(fontSize: 11, color: isDark ? Colors.white54 : Colors.black45),
                            ),
                          ],
                        ),
                      ),
                    ]),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}
