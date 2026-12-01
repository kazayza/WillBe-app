import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';
import '../providers/theme_provider.dart';
import '../services/checkin_service.dart';
import '../services/inventory_service.dart';

/// ═══════════════════════════════════════════════════════════════
/// 🧮 الجرد الافتتاحي — عدّ ما هو موجود فعليًا الآن في كل فرع
///    وكتابته مرة واحدة كنقطة بداية للمخزون. يمكن تصحيحه بإعادة
///    كتابته ما دام الصنف لم تحدث له حركات شراء أو بيع بعد.
///    التصميم بلغة شاشة البصمة وملف الموظف: بطل متدرج وبطاقات ناعمة.
/// ═══════════════════════════════════════════════════════════════
const _teal = Color(0xFF0D9488);
const _tealDark = Color(0xFF0F766E);
const _tealDeep = Color(0xFF115E59);

class OpeningStockScreen extends StatefulWidget {
  const OpeningStockScreen({super.key});
  @override
  State<OpeningStockScreen> createState() => _OpeningStockScreenState();
}

class _OpeningStockScreenState extends State<OpeningStockScreen> {
  List<({int id, String name})> _branches = [];
  List<InvItem> _items = [];
  int? _branchId;
  int? _itemId;
  final Map<int, TextEditingController> _qty = {};
  bool _loading = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _init();
  }

  @override
  void dispose() {
    for (final c in _qty.values) { c.dispose(); }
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
      _items = await InventoryService.getItems();
      // الفرع الافتراضي: شمس الابداع (المخزن الرئيسي)
      _branchId = _branches.isNotEmpty ? _branches.first.id : null;
    } catch (_) {}
    if (mounted) setState(() => _loading = false);
    if (_itemId != null) _prefill();
  }

  InvItem? get _item => _items.where((i) => i.id == _itemId).firstOrNull;

  int get _totalCounted => _qty.values.fold(0, (s, c) => s + (int.tryParse(c.text.trim()) ?? 0));

  /// تعبئة الحقول بالرصيد الحالي للفرع المختار (للمراجعة قبل الحفظ)
  Future<void> _prefill() async {
    final item = _item;
    if (item == null || _branchId == null) return;
    try {
      final s = await InventoryService.getStock(branchId: _branchId, includeZero: true);
      final byVariant = {for (final r in s.rows) r.variantId: r.qty};
      if (!mounted) return;
      setState(() {
        for (final c in _qty.values) { c.dispose(); }
        _qty.clear();
        for (final v in item.variants.where((v) => v.isActive)) {
          _qty[v.id] = TextEditingController(text: (byVariant[v.id] ?? 0).toString());
        }
      });
    } catch (_) {}
  }

  void _step(int variantId, int delta) {
    final c = _qty[variantId];
    if (c == null) return;
    final cur = int.tryParse(c.text.trim()) ?? 0;
    final next = (cur + delta).clamp(0, 9999);
    setState(() => c.text = next.toString());
  }

  Future<void> _save() async {
    final item = _item;
    if (item == null || _branchId == null) return;
    final lines = <({int variantId, int qty})>[];
    for (final v in item.variants.where((v) => v.isActive)) {
      final q = int.tryParse(_qty[v.id]?.text.trim() ?? '') ?? 0;
      lines.add((variantId: v.id, qty: q));
    }
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('تأكيد الجرد الافتتاحي'),
        content: Text('سيُحفظ العدد الحالي لصنف «${item.name}» في الفرع المختار كنقطة بداية (إجمالي $_totalCounted ${item.unit}). الخانات الفارغة تُحسب صفرًا.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('رجوع')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('حفظ الجرد')),
        ],
      ),
    );
    if (confirm != true) return;
    setState(() => _saving = true);
    try {
      final user = Provider.of<AuthProvider>(context, listen: false).user;
      await InventoryService.postOpening(_branchId!, lines, user?.fullName);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم حفظ الجرد الافتتاحي بنجاح')));
        _prefill();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(InventoryService.errorMessage(e))));
      }
    }
    if (mounted) setState(() => _saving = false);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Provider.of<ThemeProvider>(context).isDark;
    final bg = isDark ? const Color(0xFF0F0F1E) : const Color(0xFFF5F7FA);
    final item = _item;
    return Scaffold(
      backgroundColor: bg,
      bottomNavigationBar: item == null
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: _teal,
                    padding: const EdgeInsets.symmetric(vertical: 15),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  ),
                  onPressed: _saving ? null : _save,
                  icon: _saving
                      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                      : const Icon(Icons.save_rounded),
                  label: Text('حفظ الجرد الافتتاحي — الإجمالي $_totalCounted', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                ),
              ),
            ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : CustomScrollView(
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
                        SafeArea(
                          bottom: false,
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(20, 16, 20, 22),
                            child: Row(children: [
                              Container(
                                width: 52, height: 52,
                                decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.18), borderRadius: BorderRadius.circular(16)),
                                child: const Icon(Icons.fact_check_rounded, color: Colors.white, size: 28),
                              ),
                              const SizedBox(width: 13),
                              const Expanded(
                                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                  Text('الجرد الافتتاحي', style: TextStyle(color: Colors.white, fontSize: 23, fontWeight: FontWeight.bold)),
                                  Text('نقطة بداية المخزون — عدّ ما على الرف فعليًا',
                                      style: TextStyle(color: Colors.white70, fontSize: 11.5)),
                                ]),
                              ),
                            ]),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 30),
                  sliver: SliverList.list(children: [
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(color: Colors.amber.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(16)),
                      child: const Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Icon(Icons.lightbulb_rounded, color: Color(0xFF92400E), size: 19),
                        SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'عدّ ما هو موجود فعليًا على الرف الآن واكتبه هنا مرة واحدة لكل صنف وفرع. المخزن الرئيسي في فرع شمس الابداع — وعدّ كل فرع على حدة إن كان فيه بضاعة.',
                            style: TextStyle(fontSize: 12.5, height: 1.6),
                          ),
                        ),
                      ]),
                    ),
                    const SizedBox(height: 14),
                    Container(
                      decoration: _cardDeco(isDark),
                      padding: const EdgeInsets.fromLTRB(14, 6, 14, 6),
                      child: Column(children: [
                        DropdownButtonFormField<int>(
                          initialValue: _branchId,
                          decoration: const InputDecoration(labelText: 'الفرع', border: InputBorder.none, icon: Icon(Icons.store_rounded, color: _tealDark)),
                          items: _branches.map((b) => DropdownMenuItem(value: b.id, child: Text(b.name))).toList(),
                          onChanged: (v) { setState(() => _branchId = v); _prefill(); },
                        ),
                        const Divider(height: 6),
                        DropdownButtonFormField<int>(
                          initialValue: _itemId,
                          decoration: const InputDecoration(labelText: 'الصنف', border: InputBorder.none, icon: Icon(Icons.checkroom_rounded, color: _tealDark)),
                          items: _items.where((i) => i.isActive).map((i) => DropdownMenuItem(value: i.id, child: Text(i.name))).toList(),
                          onChanged: (v) { setState(() => _itemId = v); _prefill(); },
                        ),
                      ]),
                    ),
                    if (item != null) ...[
                      const SizedBox(height: 16),
                      const Text('العدد الموجود فعليًا لكل متغير:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                      const SizedBox(height: 10),
                      Container(
                        decoration: _cardDeco(isDark),
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                        child: Column(children: [
                          for (final v in item.variants.where((v) => v.isActive)) ...[
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 7),
                              child: Row(children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                                  decoration: BoxDecoration(color: _teal.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(10)),
                                  child: Text(v.label, style: const TextStyle(fontWeight: FontWeight.bold, color: _tealDark, fontSize: 14)),
                                ),
                                const Spacer(),
                                _stepBtn(Icons.remove, () => _step(v.id, -1)),
                                SizedBox(
                                  width: 62,
                                  child: TextField(
                                    controller: _qty[v.id],
                                    keyboardType: TextInputType.number,
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                                    decoration: const InputDecoration(border: InputBorder.none, hintText: '0'),
                                    onChanged: (_) => setState(() {}),
                                  ),
                                ),
                                _stepBtn(Icons.add, () => _step(v.id, 1)),
                                const SizedBox(width: 6),
                                Text(item.unit, style: const TextStyle(color: Colors.grey, fontSize: 12)),
                              ]),
                            ),
                            if (v != item.variants.where((v) => v.isActive).last) const Divider(height: 4),
                          ],
                        ]),
                      ),
                    ],
                  ]),
                ),
              ],
            ),
    );
  }

  Widget _stepBtn(IconData icon, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        width: 34, height: 34,
        decoration: BoxDecoration(color: _teal.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(10)),
        child: Icon(icon, color: _tealDark, size: 19),
      ),
    );
  }
}
