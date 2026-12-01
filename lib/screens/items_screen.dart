import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/theme_provider.dart';
import '../services/inventory_service.dart';

/// ═══════════════════════════════════════════════════════════════
/// 📦 الأصناف — تعريف أصناف المخزن (زي، كتب، كراسات) ومتغيراتها
///    (مقاس/مرحلة — تسمية حرة لكل صنف)، وربط الصنف بنوع إيراد للبيع،
///    وسعر بيع افتراضي، وقاعدة «أول مرة مجانًا» لأصناف مثل شانل بوك.
///    التصميم بلغة شاشة البصمة وملف الموظف: بطل متدرج وبطاقات ناعمة.
/// ═══════════════════════════════════════════════════════════════
const _teal = Color(0xFF0D9488);
const _tealDark = Color(0xFF0F766E);
const _tealDeep = Color(0xFF115E59);

BoxDecoration _cardDeco(bool isDark) => BoxDecoration(
      color: isDark ? const Color(0xFF1B1B2E) : Colors.white,
      borderRadius: BorderRadius.circular(20),
      boxShadow: [
        BoxShadow(color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.05), blurRadius: 14, offset: const Offset(0, 6)),
      ],
    );

/// بطل متدرج بزخارف دائرية — لغة شاشة البصمة
Widget _hero({required Widget child, double bottomPad = 22}) {
  return Container(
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
          child: Padding(padding: EdgeInsets.fromLTRB(20, 16, 20, bottomPad), child: child),
        ),
      ],
    ),
  );
}

Widget _glassStat(String value, String label, IconData icon) {
  return Expanded(
    child: Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
      decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(16)),
      child: Column(children: [
        Icon(icon, color: Colors.white, size: 19),
        const SizedBox(height: 4),
        Text(value, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15.5), overflow: TextOverflow.ellipsis),
        Text(label, style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontSize: 10), overflow: TextOverflow.ellipsis),
      ]),
    ),
  );
}

class ItemsScreen extends StatefulWidget {
  const ItemsScreen({super.key});
  @override
  State<ItemsScreen> createState() => _ItemsScreenState();
}

class _ItemsScreenState extends State<ItemsScreen> {
  List<InvItem> _items = [];
  bool _loading = true;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final items = await InventoryService.getItems();
      if (mounted) setState(() { _items = items; _loading = false; });
    } catch (e) {
      if (mounted) {
        setState(() => _loading = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(InventoryService.errorMessage(e))));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Provider.of<ThemeProvider>(context).isDark;
    final bg = isDark ? const Color(0xFF0F0F1E) : const Color(0xFFF5F7FA);
    final shown = _items.where((i) => _query.isEmpty || i.name.contains(_query)).toList();
    final totalVariants = _items.fold(0, (s, i) => s + i.variants.where((v) => v.isActive).length);
    final freeCount = _items.where((i) => i.freeFirst).length;
    return Scaffold(
      backgroundColor: bg,
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: _teal,
        onPressed: () async {
          final done = await _editItem(context, null);
          if (done == true) _load();
        },
        icon: const Icon(Icons.add, color: Colors.white),
        label: const Text('صنف جديد', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
      ),
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          SliverToBoxAdapter(
            child: _hero(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Container(
                    width: 52, height: 52,
                    decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.18), borderRadius: BorderRadius.circular(16)),
                    child: const Icon(Icons.warehouse_rounded, color: Colors.white, size: 28),
                  ),
                  const SizedBox(width: 13),
                  const Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('الأصناف', style: TextStyle(color: Colors.white, fontSize: 23, fontWeight: FontWeight.bold)),
                      Text('أصناف المخزن ومتغيراتها — مقاسات الزي ومراحل الكتب',
                          style: TextStyle(color: Colors.white70, fontSize: 11.5)),
                    ]),
                  ),
                ]),
                const SizedBox(height: 16),
                Row(children: [
                  _glassStat('${_items.length}', 'صنف', Icons.inventory_2_rounded),
                  const SizedBox(width: 9),
                  _glassStat('$totalVariants', 'متغير نشط', Icons.label_rounded),
                  const SizedBox(width: 9),
                  _glassStat('$freeCount', 'أول مرة مجانًا', Icons.card_giftcard_rounded),
                ]),
              ]),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
              child: Container(
                decoration: _cardDeco(isDark),
                child: TextField(
                  onChanged: (v) => setState(() => _query = v.trim()),
                  decoration: const InputDecoration(
                    hintText: 'ابحث باسم الصنف...',
                    prefixIcon: Icon(Icons.search, color: _tealDark),
                    border: InputBorder.none,
                    contentPadding: EdgeInsets.symmetric(vertical: 14),
                  ),
                ),
              ),
            ),
          ),
          if (_loading)
            const SliverFillRemaining(child: Center(child: CircularProgressIndicator()))
          else if (shown.isEmpty)
            const SliverFillRemaining(child: Center(child: Text('لا توجد أصناف — أضف أول صنف من الزر بالأسفل')))
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 90),
              sliver: SliverList.builder(
                itemCount: shown.length,
                itemBuilder: (context, idx) {
                  final item = shown[idx];
                  final activeVars = item.variants.where((v) => v.isActive).length;
                  return Container(
                    margin: const EdgeInsets.only(bottom: 11),
                    decoration: _cardDeco(isDark),
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(20),
                        onTap: () async {
                          await Navigator.push(context, MaterialPageRoute(builder: (_) => ItemDetailScreen(itemId: item.id)));
                          _load();
                        },
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Row(children: [
                            Container(
                              width: 48, height: 48,
                              decoration: BoxDecoration(color: _teal.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(14)),
                              child: Icon(item.freeFirst ? Icons.card_giftcard_rounded : Icons.checkroom_rounded, color: _tealDark, size: 24),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Text(item.name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                                const SizedBox(height: 3),
                                Text(
                                  item.kindName != null ? 'نوع الإيراد: ${item.kindName}' : 'غير مرتبط بنوع إيراد',
                                  style: TextStyle(fontSize: 11.5, color: item.kindName != null ? Colors.grey : Colors.orange),
                                ),
                                const SizedBox(height: 7),
                                Wrap(spacing: 6, runSpacing: 4, children: [
                                  _pill('$activeVars متغير', Icons.label_rounded, _tealDark, _teal.withValues(alpha: 0.10)),
                                  _pill('البيع ${item.price.toStringAsFixed(0)} ج', Icons.payments_rounded, const Color(0xFF6D28D9), const Color(0xFF6D28D9).withValues(alpha: 0.10)),
                                  if (item.freeFirst)
                                    _pill('أول مرة مجانًا', Icons.card_giftcard_rounded, const Color(0xFF92400E), Colors.amber.withValues(alpha: 0.16)),
                                  if (!item.isActive)
                                    _pill('معطّل', Icons.block_rounded, Colors.red, Colors.red.withValues(alpha: 0.10)),
                                ]),
                              ]),
                            ),
                            const Icon(Icons.chevron_left, color: Colors.grey),
                          ]),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }

  static Widget _pill(String text, IconData icon, Color color, Color bgColor) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
      decoration: BoxDecoration(color: bgColor, borderRadius: BorderRadius.circular(20)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 12.5, color: color),
        const SizedBox(width: 4),
        Text(text, style: TextStyle(fontSize: 11, color: color, fontWeight: FontWeight.bold)),
      ]),
    );
  }
}

/// حوار إضافة/تعديل بيانات الصنف الأساسية — يُستخدم من القائمة والتفاصيل
Future<bool?> _editItem(BuildContext context, InvItem? item) async {
  final nameC = TextEditingController(text: item?.name ?? '');
  final unitC = TextEditingController(text: item?.unit ?? 'قطعة');
  final priceC = TextEditingController(text: item == null ? '' : item.price.toStringAsFixed(0));
  final alertC = TextEditingController(text: item?.minAlert.toString() ?? '5');
  int? kindId = item?.kindId;
  bool freeFirst = item?.freeFirst ?? false;
  bool active = item?.isActive ?? true;
  List<({int id, String name})> kinds = [];
  try { kinds = await InventoryService.getIncomeKinds(); } catch (_) {}
  if (!context.mounted) return null;
  return showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setLocal) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(item == null ? 'صنف جديد' : 'تعديل الصنف'),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: nameC, decoration: const InputDecoration(labelText: 'اسم الصنف *')),
            const SizedBox(height: 10),
            DropdownButtonFormField<int?>(
              initialValue: kindId,
              decoration: const InputDecoration(labelText: 'نوع الإيراد المرتبط (للبيع)'),
              items: [
                const DropdownMenuItem<int?>(value: null, child: Text('بدون ربط')),
                ...kinds.map((k) => DropdownMenuItem<int?>(value: k.id, child: Text(k.name))),
              ],
              onChanged: (v) => setLocal(() => kindId = v),
            ),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(child: TextField(controller: priceC, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'سعر البيع الافتراضي'))),
              const SizedBox(width: 10),
              Expanded(child: TextField(controller: alertC, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'حد تنبيه النفاد'))),
            ]),
            const SizedBox(height: 10),
            TextField(controller: unitC, decoration: const InputDecoration(labelText: 'الوحدة')),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('أول مرة مجانًا لكل طفل', style: TextStyle(fontSize: 14)),
              subtitle: const Text('مثل كراسة شانل بوك — تُسلّم مجانًا أول مرة ثم بسعرها', style: TextStyle(fontSize: 11.5)),
              value: freeFirst,
              onChanged: (v) => setLocal(() => freeFirst = v),
            ),
            if (item != null)
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('الصنف مفعّل', style: TextStyle(fontSize: 14)),
                value: active,
                onChanged: (v) => setLocal(() => active = v),
              ),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: _teal),
            onPressed: () async {
              if (nameC.text.trim().isEmpty) return;
              final body = {
                'name': nameC.text.trim(),
                'incomeKindId': kindId,
                'unitName': unitC.text.trim().isEmpty ? 'قطعة' : unitC.text.trim(),
                'defaultPrice': double.tryParse(priceC.text.trim()) ?? 0,
                'minAlert': int.tryParse(alertC.text.trim()) ?? 5,
                'freeFirstPerChild': freeFirst,
                'isActive': active,
              };
              try {
                if (item == null) {
                  await InventoryService.createItem(body);
                } else {
                  await InventoryService.updateItem(item.id, body);
                }
                if (ctx.mounted) Navigator.pop(ctx, true);
              } catch (e) {
                if (ctx.mounted) {
                  ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(content: Text(InventoryService.errorMessage(e))));
                }
              }
            },
            child: const Text('حفظ'),
          ),
        ],
      ),
    ),
  );
}

/// ═══════════════════════════════════════════════════════════════
/// 📄 تفاصيل الصنف ومتغيراته
/// ═══════════════════════════════════════════════════════════════
class ItemDetailScreen extends StatefulWidget {
  final int itemId;
  const ItemDetailScreen({super.key, required this.itemId});
  @override
  State<ItemDetailScreen> createState() => _ItemDetailScreenState();
}

class _ItemDetailScreenState extends State<ItemDetailScreen> {
  InvItem? _item;
  bool _loading = true;
  final _variantC = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _variantC.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final items = await InventoryService.getItems();
      if (mounted) {
        setState(() {
          _item = items.where((i) => i.id == widget.itemId).firstOrNull;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _addVariant(String label) async {
    final l = label.trim();
    if (l.isEmpty || _item == null) return;
    try {
      await InventoryService.addVariant(_item!.id, l);
      _variantC.clear();
      _load();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(InventoryService.errorMessage(e))));
    }
  }

  Future<void> _bulk(List<String> labels, String labelAr) async {
    if (_item == null) return;
    try {
      final added = await InventoryService.bulkVariants(_item!.id, labels);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('أُضيف $added متغير من $labelAr')));
      }
      _load();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(InventoryService.errorMessage(e))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Provider.of<ThemeProvider>(context).isDark;
    final bg = isDark ? const Color(0xFF0F0F1E) : const Color(0xFFF5F7FA);
    final item = _item;
    return Scaffold(
      backgroundColor: bg,
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : item == null
              ? const Center(child: Text('الصنف غير موجود'))
              : CustomScrollView(
                  physics: const BouncingScrollPhysics(),
                  slivers: [
                    SliverToBoxAdapter(
                      child: _hero(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Row(children: [
                            IconButton(
                              onPressed: () => Navigator.pop(context),
                              icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white, size: 20),
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(item.name, style: const TextStyle(color: Colors.white, fontSize: 21, fontWeight: FontWeight.bold)),
                            ),
                            IconButton(
                              onPressed: () async {
                                final done = await _editItem(context, item);
                                if (done == true) _load();
                              },
                              icon: Container(
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.18), borderRadius: BorderRadius.circular(12)),
                                child: const Icon(Icons.edit_rounded, color: Colors.white, size: 19),
                              ),
                            ),
                          ]),
                          const SizedBox(height: 6),
                          Text(
                            item.kindName != null ? 'يُباع من نوع الإيراد: ${item.kindName}' : 'غير مرتبط بنوع إيراد — اربطه من زر التعديل ليظهر عند البيع',
                            style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontSize: 12),
                          ),
                          const SizedBox(height: 15),
                          Row(children: [
                            _glassStat('${item.price.toStringAsFixed(0)} ج', 'سعر البيع', Icons.payments_rounded),
                            const SizedBox(width: 9),
                            _glassStat('${item.variants.where((v) => v.isActive).length}', 'متغير نشط', Icons.label_rounded),
                            const SizedBox(width: 9),
                            _glassStat('${item.minAlert}', 'حد التنبيه', Icons.warning_amber_rounded),
                          ]),
                        ]),
                      ),
                    ),
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 30),
                      sliver: SliverList.list(children: [
                        Container(
                          decoration: _cardDeco(isDark),
                          padding: const EdgeInsets.all(16),
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            _row('الوحدة', item.unit),
                            _row('أول مرة مجانًا لكل طفل', item.freeFirst ? 'نعم — مثل شانل بوك' : 'لا'),
                            _row('الحالة', item.isActive ? 'مفعّل' : 'معطّل'),
                          ]),
                        ),
                        const SizedBox(height: 18),
                        const Text('المتغيرات (مقاس / مرحلة / لون)', style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.bold)),
                        const SizedBox(height: 4),
                        const Text('لكل متغير رصيد مستقل في كل فرع. أضف متغيرًا في أي وقت، وعطّل ما لم تعد تستخدمه دون حذف تاريخه.',
                            style: TextStyle(fontSize: 12, color: Colors.grey)),
                        const SizedBox(height: 11),
                        Wrap(spacing: 8, runSpacing: 8, children: [
                          ActionChip(
                            avatar: const Icon(Icons.straighten_rounded, size: 17),
                            label: const Text('مقاسات الزي الزوجية 2–14'),
                            onPressed: () => _bulk(['2', '4', '6', '8', '10', '12', '14'], 'مقاسات الزي'),
                          ),
                          ActionChip(
                            avatar: const Icon(Icons.school_rounded, size: 17),
                            label: const Text('مراحل الكتب'),
                            onPressed: () => _bulk(['Pre KG', 'Kinder', 'KG1', 'KG2', 'Jouniors'], 'المراحل'),
                          ),
                        ]),
                        const SizedBox(height: 12),
                        Container(
                          decoration: _cardDeco(isDark),
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                          child: Row(children: [
                            Expanded(
                              child: TextField(
                                controller: _variantC,
                                decoration: const InputDecoration(hintText: 'متغير جديد — مثال: 8 أو KG1 أو أحمر', border: InputBorder.none),
                                onSubmitted: _addVariant,
                              ),
                            ),
                            FilledButton(
                              style: FilledButton.styleFrom(backgroundColor: _teal),
                              onPressed: () => _addVariant(_variantC.text),
                              child: const Text('إضافة'),
                            ),
                          ]),
                        ),
                        const SizedBox(height: 12),
                        ...item.variants.map((v) => Container(
                              margin: const EdgeInsets.only(bottom: 9),
                              decoration: _cardDeco(isDark),
                              child: Material(
                                color: Colors.transparent,
                                child: ListTile(
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                                  leading: Container(
                                    width: 40, height: 40,
                                    decoration: BoxDecoration(
                                      color: (v.isActive ? _teal : Colors.grey).withValues(alpha: 0.12),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Icon(Icons.label_rounded, color: v.isActive ? _tealDark : Colors.grey, size: 20),
                                  ),
                                  title: Text(v.label, style: TextStyle(color: v.isActive ? null : Colors.grey, fontWeight: FontWeight.bold, fontSize: 15)),
                                  subtitle: Text(v.isActive ? 'نشط — له رصيد مستقل' : 'معطّل — محفوظ بتاريخه'),
                                  trailing: Switch(
                                    value: v.isActive,
                                    activeThumbColor: _teal,
                                    onChanged: (val) async {
                                      await InventoryService.updateVariant(v.id, isActive: val);
                                      _load();
                                    },
                                  ),
                                ),
                              ),
                            )),
                      ]),
                    ),
                  ],
                ),
    );
  }

  Widget _row(String k, String v) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4.5),
        child: Row(children: [
          SizedBox(width: 140, child: Text(k, style: const TextStyle(color: Colors.grey, fontSize: 13))),
          Expanded(child: Text(v, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5))),
        ]),
      );
}
