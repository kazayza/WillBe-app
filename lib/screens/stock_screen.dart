import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/theme_provider.dart';
import '../services/checkin_service.dart';
import '../services/inventory_service.dart';

/// ═══════════════════════════════════════════════════════════════
/// 📊 المخزون الحالي — رصيد كل متغير في كل فرع، مع تنبيه قرب
///    النفاد، وإجمالي القطع وقيمة المخزون بآخر تكلفة شراء.
///    التصميم بلغة شاشة البصمة وملف الموظف: بطل متدرج وبطاقات ناعمة.
/// ═══════════════════════════════════════════════════════════════
const _teal = Color(0xFF0D9488);
const _tealDark = Color(0xFF0F766E);
const _tealDeep = Color(0xFF115E59);

class StockScreen extends StatefulWidget {
  const StockScreen({super.key});
  @override
  State<StockScreen> createState() => _StockScreenState();
}

class _StockScreenState extends State<StockScreen> {
  List<({int id, String name})> _branches = [];
  int? _branchId; // null = كل الفروع
  bool _includeZero = false;
  String _query = '';
  List<StockRow> _rows = [];
  int _totalQty = 0;
  double _totalValue = 0;
  bool _loading = true;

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
    } catch (_) {}
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final s = await InventoryService.getStock(branchId: _branchId, includeZero: _includeZero);
      if (mounted) {
        setState(() {
          _rows = s.rows;
          _totalQty = s.totalQty;
          _totalValue = s.totalValue;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _loading = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(InventoryService.errorMessage(e))));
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
    final shown = _rows.where((r) => _query.isEmpty || r.itemName.contains(_query) || r.variantLabel.contains(_query)).toList();
    final groups = <int, List<StockRow>>{};
    final names = <int, String>{};
    for (final r in shown) {
      groups.putIfAbsent(r.itemId, () => []).add(r);
      names[r.itemId] = r.itemName;
    }
    final lowCount = _rows.where((r) => r.low).length;
    final outCount = _rows.where((r) => r.out).length;

    return Scaffold(
      backgroundColor: bg,
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          SliverToBoxAdapter(
            child: Container(
              width: double.infinity,
              decoration: const BoxDecoration(
                gradient: LinearGradient(colors: [_teal, _tealDark, _tealDeep], begin: Alignment.topRight, end: Alignment.bottomLeft),
                borderRadius: BorderRadius.only(bottomLeft: Radius.circular(28), bottomRight: Radius.circular(28)),
              ),
              child: Stack(
                children: [
                  Positioned(top: -34, left: -20, child: Container(width: 130, height: 130, decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white.withValues(alpha: 0.07)))),
                  Positioned(bottom: -46, right: 30, child: Container(width: 110, height: 110, decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white.withValues(alpha: 0.05)))),
                  SafeArea(
                    bottom: false,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 16, 20, 22),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Row(children: [
                          Container(
                            width: 52, height: 52,
                            decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.18), borderRadius: BorderRadius.circular(16)),
                            child: const Icon(Icons.inventory_rounded, color: Colors.white, size: 28),
                          ),
                          const SizedBox(width: 13),
                          const Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text('المخزون الحالي', style: TextStyle(color: Colors.white, fontSize: 23, fontWeight: FontWeight.bold)),
                              Text('ما تبقى فعليًا من كل صنف ومقاس في كل فرع',
                                  style: TextStyle(color: Colors.white70, fontSize: 11.5)),
                            ]),
                          ),
                        ]),
                        const SizedBox(height: 16),
                        Row(children: [
                          _glassStat('$_totalQty', 'إجمالي القطع', Icons.inventory_2_rounded),
                          const SizedBox(width: 8),
                          _glassStat('${_totalValue.toStringAsFixed(0)} ج', 'قيمة المخزون', Icons.payments_rounded),
                          const SizedBox(width: 8),
                          _glassStat('$lowCount', 'قارب النفاد', Icons.warning_amber_rounded),
                          const SizedBox(width: 8),
                          _glassStat('$outCount', 'نفد', Icons.error_outline_rounded),
                        ]),
                      ]),
                    ),
                  ),
                ],
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
              child: Container(
                decoration: _cardDeco(isDark),
                padding: const EdgeInsets.fromLTRB(14, 10, 14, 4),
                child: Column(children: [
                  Row(children: [
                    Expanded(
                      child: DropdownButtonFormField<int?>(
                        initialValue: _branchId,
                        decoration: const InputDecoration(labelText: 'الفرع', border: InputBorder.none, icon: Icon(Icons.store_rounded, color: _tealDark)),
                        items: [
                          const DropdownMenuItem<int?>(value: null, child: Text('كل الفروع')),
                          ..._branches.map((b) => DropdownMenuItem<int?>(value: b.id, child: Text(b.name))),
                        ],
                        onChanged: (v) { setState(() => _branchId = v); _load(); },
                      ),
                    ),
                  ]),
                  const Divider(height: 8),
                  TextField(
                    onChanged: (v) => setState(() => _query = v.trim()),
                    decoration: const InputDecoration(
                      hintText: 'ابحث باسم الصنف أو المقاس...',
                      prefixIcon: Icon(Icons.search, color: _tealDark),
                      border: InputBorder.none,
                    ),
                  ),
                  const Divider(height: 8),
                  Material(
                    color: Colors.transparent,
                    child: SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                      title: const Text('إظهار المقاسات الصفرية', style: TextStyle(fontSize: 13.5)),
                      value: _includeZero,
                      activeThumbColor: _teal,
                      onChanged: (v) { setState(() => _includeZero = v); _load(); },
                    ),
                  ),
                ]),
              ),
            ),
          ),
          if (_loading)
            const SliverFillRemaining(child: Center(child: CircularProgressIndicator()))
          else if (groups.isEmpty)
            const SliverFillRemaining(
              child: Center(child: Text('لا توجد أرصدة بعد — ابدأ بالجرد الافتتاحي', textAlign: TextAlign.center)),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 30),
              sliver: SliverList.builder(
                itemCount: groups.length,
                itemBuilder: (context, idx) {
                  final itemId = groups.keys.elementAt(idx);
                  final rows = groups[itemId]!;
                  final itemTotal = rows.fold(0, (s, r) => s + r.qty);
                  return Container(
                    margin: const EdgeInsets.only(bottom: 11),
                    decoration: _cardDeco(isDark),
                    padding: const EdgeInsets.all(15),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        Container(
                          width: 40, height: 40,
                          decoration: BoxDecoration(color: _teal.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(12)),
                          child: const Icon(Icons.checkroom_rounded, color: _tealDark, size: 21),
                        ),
                        const SizedBox(width: 10),
                        Expanded(child: Text(names[itemId]!, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15))),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(color: _teal.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(20)),
                          child: Text('الإجمالي $itemTotal', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: _tealDark)),
                        ),
                      ]),
                      const Divider(height: 20),
                      ...rows.map((r) => Padding(
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            child: Row(children: [
                              Text('مقاس/نوع ${r.variantLabel}', style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600)),
                              if (r.freeFirst) ...[
                                const SizedBox(width: 6),
                                const Icon(Icons.card_giftcard_rounded, size: 15, color: Colors.amber),
                              ],
                              const Spacer(),
                              _qtyPill(r),
                            ]),
                          )),
                    ]),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }

  Widget _qtyPill(StockRow r) {
    if (r.out) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 4),
        decoration: BoxDecoration(color: Colors.red.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(20)),
        child: const Text('نفد', style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold, fontSize: 12.5)),
      );
    }
    if (r.low) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 4),
        decoration: BoxDecoration(color: Colors.orange.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(20)),
        child: Text('${r.qty} — قارب النفاد', style: const TextStyle(color: Colors.deepOrange, fontWeight: FontWeight.bold, fontSize: 12.5)),
      );
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 4),
      decoration: BoxDecoration(color: Colors.green.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(20)),
      child: Text('${r.qty} متوفر', style: const TextStyle(color: Colors.green, fontWeight: FontWeight.bold, fontSize: 12.5)),
    );
  }
}
