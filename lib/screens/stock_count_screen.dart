import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';
import '../providers/theme_provider.dart';
import '../services/checkin_service.dart';
import '../services/inventory_service.dart';

/// ═══════════════════════════════════════════════════════════════
/// ⚖️ الجرد والتسوية — عدّ فعلي لكل متغير في فرع، والفرق عن رصيد
///    النظام يُسوّى بحركة «تسوية» بسبب مكتوب إلزامي وموثّق.
///    التصميم بلغة شاشتي البصمة والملف: بطل متدرج وبطاقات ناعمة.
/// ═══════════════════════════════════════════════════════════════
const _teal = Color(0xFF0D9488);
const _tealDark = Color(0xFF0F766E);
const _tealDeep = Color(0xFF115E59);

class StockCountScreen extends StatefulWidget {
  const StockCountScreen({super.key});
  @override
  State<StockCountScreen> createState() => _StockCountScreenState();
}

class _StockCountScreenState extends State<StockCountScreen> {
  List<({int id, String name})> _branches = [];
  int? _branchId;
  List<InvItem> _items = [];
  Map<int, int> _systemQty = {}; // variantId -> رصيد النظام
  final Map<int, TextEditingController> _countCtrls = {};
  final _reasonCtrl = TextEditingController();
  bool _loading = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _init();
  }

  @override
  void dispose() {
    for (final c in _countCtrls.values) {
      c.dispose();
    }
    _reasonCtrl.dispose();
    super.dispose();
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
      if (_branches.isNotEmpty) _branchId = _branches.first.id;
    } catch (_) {}
    await _loadStock();
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _loadStock() async {
    if (_branchId == null) return;
    try {
      final s = await InventoryService.getStock(branchId: _branchId, includeZero: true);
      _systemQty = {for (final r in s.rows) r.variantId: r.qty};
      for (final item in _items) {
        for (final v in item.variants) {
          _countCtrls.putIfAbsent(v.id, () => TextEditingController());
          _countCtrls[v.id]!.text = '${_systemQty[v.id] ?? 0}';
        }
      }
      if (mounted) setState(() {});
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(InventoryService.errorMessage(e))));
      }
    }
  }

  int _counted(int variantId) =>
      int.tryParse(_countCtrls[variantId]?.text.trim() ?? '') ?? (_systemQty[variantId] ?? 0);

  int get _changedCount {
    var n = 0;
    for (final item in _items) {
      for (final v in item.variants) {
        if (_counted(v.id) != (_systemQty[v.id] ?? 0)) n++;
      }
    }
    return n;
  }

  Future<void> _save() async {
    if (_changedCount == 0) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('لا توجد فروق — كل الأعداد مطابقة')));
      return;
    }
    if (_reasonCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('سبب التسوية مطلوب — اكتبه قبل الحفظ')));
      return;
    }
    setState(() => _saving = true);
    final byName = Provider.of<AuthProvider>(context, listen: false).user?.fullName;
    var applied = 0;
    try {
      for (final item in _items) {
        for (final v in item.variants) {
          final counted = _counted(v.id);
          if (counted == (_systemQty[v.id] ?? 0)) continue;
          await InventoryService.adjustStock(
            branchId: _branchId!, variantId: v.id, countedQty: counted,
            reason: _reasonCtrl.text.trim(), byName: byName,
          );
          applied++;
        }
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('تمت تسوية $applied متغيرًا ووثّقت بالسبب')));
        _reasonCtrl.clear();
        await _loadStock();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(InventoryService.errorMessage(e))));
      }
    }
    if (mounted) setState(() => _saving = false);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Provider.of<ThemeProvider>(context).isDark;
    final bg = isDark ? const Color(0xFF0F0F1E) : const Color(0xFFF5F7FA);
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
                    const Text('الجرد والتسوية',
                        style: TextStyle(color: Colors.white, fontSize: 21, fontWeight: FontWeight.bold)),
                  ]),
                  const SizedBox(height: 6),
                  Text('عدّ ما في الفرع فعليًا — والفرق عن رصيد النظام يُسوّى بسبب موثّق',
                      style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontSize: 12)),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(14)),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<int>(
                        value: _branchId,
                        isExpanded: true,
                        dropdownColor: _tealDeep,
                        icon: const Icon(Icons.keyboard_arrow_down_rounded, color: Colors.white),
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                        items: _branches
                            .map((b) => DropdownMenuItem<int>(value: b.id, child: Text(b.name)))
                            .toList(),
                        onChanged: (v) {
                          setState(() => _branchId = v);
                          _loadStock();
                        },
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (_loading)
            const SliverFillRemaining(child: Center(child: CircularProgressIndicator(color: _teal)))
          else ...[
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                child: TextField(
                  controller: _reasonCtrl,
                  decoration: InputDecoration(
                    labelText: 'سبب التسوية (مطلوب عند وجود فروق)',
                    hintText: 'مثال: جرد شهري — قطعة تالفة — خطأ عدّ سابق',
                    prefixIcon: const Icon(Icons.edit_note_rounded, color: _teal),
                    filled: true,
                    fillColor: isDark ? const Color(0xFF1B1B2E) : Colors.white,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
                  ),
                  onChanged: (_) => setState(() {}),
                ),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 110),
              sliver: SliverList.builder(
                itemCount: _items.length,
                itemBuilder: (_, i) => _itemCard(_items[i], isDark),
              ),
            ),
          ],
        ],
      ),
      bottomNavigationBar: _loading
          ? null
          : Container(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 18),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF14142A) : Colors.white,
                boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.08), blurRadius: 16, offset: const Offset(0, -4))],
              ),
              child: SizedBox(
                height: 52,
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(backgroundColor: _teal),
                  onPressed: _saving ? null : _save,
                  icon: const Icon(Icons.fact_check_rounded, size: 19),
                  label: Text(_saving
                      ? 'جارٍ الحفظ...'
                      : _changedCount == 0
                          ? 'كل الأعداد مطابقة'
                          : 'حفظ التسوية ($_changedCount فروق)'),
                ),
              ),
            ),
    );
  }

  Widget _itemCard(InvItem item, bool isDark) {
    final variants = item.variants.where((v) => v.isActive).toList();
    if (variants.isEmpty) return const SizedBox.shrink();
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: _cardDeco(isDark),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(item.name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
          const SizedBox(height: 10),
          ...variants.map((v) {
            final system = _systemQty[v.id] ?? 0;
            final counted = _counted(v.id);
            final diff = counted - system;
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(v.label, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600)),
                      Text('رصيد النظام: $system',
                          style: TextStyle(fontSize: 11.5, color: isDark ? Colors.white54 : Colors.black45)),
                    ],
                  ),
                ),
                if (diff != 0)
                  Container(
                    margin: const EdgeInsets.only(left: 8),
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: (diff > 0 ? const Color(0xFF10B981) : const Color(0xFFEF4444)).withValues(alpha: 0.13),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(diff > 0 ? '+$diff' : '$diff',
                        style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: diff > 0 ? const Color(0xFF10B981) : const Color(0xFFEF4444))),
                  ),
                SizedBox(
                  width: 84,
                  child: TextField(
                    controller: _countCtrls[v.id],
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    textAlign: TextAlign.center,
                    decoration: InputDecoration(
                      labelText: 'العدّ الفعلي',
                      isDense: true,
                      filled: true,
                      fillColor: isDark ? const Color(0xFF252538) : const Color(0xFFF5F7FA),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
              ]),
            );
          }),
        ],
      ),
    );
  }
}
