import 'package:flutter/material.dart';

import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';
import '../providers/theme_provider.dart';
import '../services/inventory_service.dart';
import 'supplier_statement_screen.dart';

/// ═══════════════════════════════════════════════════════════════
/// 🧾 الموردون والمشتريات — لكل مورد: إجمالي ما اشتريت منه، وما
///    دفعته، والباقي عليك (مديونيتك). التصميم بلغة شاشتي البصمة
///    والملف: بطل متدرج بدرجات التركوازي وبطاقات ناعمة الظل.
/// ═══════════════════════════════════════════════════════════════
const _teal = Color(0xFF0D9488);
const _tealDark = Color(0xFF0F766E);
const _tealDeep = Color(0xFF115E59);

class SuppliersScreen extends StatefulWidget {
  const SuppliersScreen({super.key});
  @override
  State<SuppliersScreen> createState() => _SuppliersScreenState();
}

class _SuppliersScreenState extends State<SuppliersScreen> {
  List<SupplierRow> _rows = [];
  bool _loading = true;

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
      final rows = await InventoryService.getSuppliers();
      if (mounted) setState(() { _rows = rows; _loading = false; });
    } catch (e) {
      if (mounted) {
        setState(() => _loading = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(InventoryService.errorMessage(e))));
      }
    }
  }

  String? get _myName => Provider.of<AuthProvider>(context, listen: false).user?.fullName;

  Future<void> _openStatement(SupplierRow s) async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => SupplierStatementScreen(supplier: s, byName: _myName)),
    );
    _load();
  }

  Future<void> _supplierDialog({SupplierRow? existing}) async {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final phoneCtrl = TextEditingController(text: existing?.phone ?? '');
    final notesCtrl = TextEditingController(text: existing?.notes ?? '');
    bool active = existing?.isActive ?? true;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: Text(existing == null ? 'مورد جديد' : 'تعديل المورد'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'اسم المورد *', border: OutlineInputBorder())),
                const SizedBox(height: 12),
                TextField(controller: phoneCtrl, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'الهاتف', border: OutlineInputBorder())),
                const SizedBox(height: 12),
                TextField(controller: notesCtrl, decoration: const InputDecoration(labelText: 'ملاحظات', border: OutlineInputBorder())),
                if (existing != null)
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('مورد نشط'),
                    value: active,
                    activeThumbColor: _teal,
                    onChanged: (v) => setDlg(() => active = v),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: _teal),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('حفظ'),
            ),
          ],
        ),
      ),
    );
    if (ok != true) return;
    if (nameCtrl.text.trim().isEmpty) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('اسم المورد مطلوب')));
      return;
    }
    try {
      if (existing == null) {
        await InventoryService.createSupplier(
            name: nameCtrl.text.trim(),
            phone: phoneCtrl.text.trim().isEmpty ? null : phoneCtrl.text.trim(),
            notes: notesCtrl.text.trim().isEmpty ? null : notesCtrl.text.trim());
      } else {
        await InventoryService.updateSupplier(existing.id,
            name: nameCtrl.text.trim(),
            phone: phoneCtrl.text.trim().isEmpty ? null : phoneCtrl.text.trim(),
            notes: notesCtrl.text.trim().isEmpty ? null : notesCtrl.text.trim(),
            isActive: active);
      }
      _load();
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
    final totalDebt = _rows.where((s) => s.isActive).fold<double>(0, (t, s) => t + (s.remaining > 0 ? s.remaining : 0));
    final debtors = _rows.where((s) => s.remaining > 0).length;
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: _teal,
        onPressed: () => _supplierDialog(),
        icon: const Icon(Icons.add_rounded, color: Colors.white),
        label: const Text('مورد جديد', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
      ),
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
                    const Text('الموردون والمشتريات',
                        style: TextStyle(color: Colors.white, fontSize: 21, fontWeight: FontWeight.bold)),
                  ]),
                  const SizedBox(height: 14),
                  Row(children: [
                    _glassStat('${_rows.length}', 'مورد', Icons.local_shipping_rounded),
                    const SizedBox(width: 10),
                    _glassStat('$debtors', 'عليك لهم باقٍ', Icons.schedule_rounded),
                    const SizedBox(width: 10),
                    _glassStat(totalDebt.toStringAsFixed(0), 'إجمالي المديونية (ج.م)', Icons.account_balance_wallet_rounded),
                  ]),
                ],
              ),
            ),
          ),
          if (_loading)
            const SliverFillRemaining(child: Center(child: CircularProgressIndicator(color: _teal)))
          else if (_rows.isEmpty)
            SliverFillRemaining(
              child: Center(
                child: Text('لا يوجد موردون بعد — أضف أول مورد من الزر بالأسفل',
                    style: TextStyle(color: isDark ? Colors.white54 : Colors.black45, fontSize: 15)),
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 90),
              sliver: SliverList.builder(
                itemCount: _rows.length,
                itemBuilder: (_, i) => _supplierCard(_rows[i], isDark),
              ),
            ),
        ],
      ),
    );
  }

  Widget _supplierCard(SupplierRow s, bool isDark) {
    final hasDebt = s.remaining > 0;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: _cardDeco(isDark),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () => _openStatement(s),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  CircleAvatar(
                    radius: 20,
                    backgroundColor: _teal.withValues(alpha: 0.14),
                    child: Text(s.name.isNotEmpty ? s.name.characters.first : '؟',
                        style: const TextStyle(color: _tealDark, fontWeight: FontWeight.bold, fontSize: 16)),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(s.name,
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: s.isActive ? null : Colors.grey)),
                  ),
                  if (!s.isActive)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                      decoration: BoxDecoration(color: Colors.grey.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(16)),
                      child: const Text('موقوف', style: TextStyle(color: Colors.grey, fontSize: 10.5, fontWeight: FontWeight.bold)),
                    ),
                  IconButton(
                    icon: const Icon(Icons.edit_outlined, size: 19),
                    onPressed: () => _supplierDialog(existing: s),
                  ),
                ]),
                if (s.phone != null && s.phone!.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(s.phone!, style: TextStyle(fontSize: 12, color: isDark ? Colors.white54 : Colors.black45)),
                  ),
                const SizedBox(height: 10),
                Row(children: [
                  Expanded(child: _miniStat('مشتريات', s.totalPurchases.toStringAsFixed(0), isDark)),
                  Expanded(child: _miniStat('مدفوع', s.totalPaid.toStringAsFixed(0), isDark)),
                  Expanded(
                    child: _miniStat('الباقي عليك', s.remaining.toStringAsFixed(0), isDark,
                        color: hasDebt ? const Color(0xFFEF4444) : const Color(0xFF10B981)),
                  ),
                ]),
                if (s.totalPurchases > 0) ...[
                  const SizedBox(height: 10),
                  Row(children: [
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: LinearProgressIndicator(
                          value: (s.totalPaid / s.totalPurchases).clamp(0.0, 1.0),
                          minHeight: 6,
                          backgroundColor: isDark ? Colors.white10 : const Color(0xFFE2E8F0),
                          valueColor: AlwaysStoppedAnimation(hasDebt ? _teal : const Color(0xFF10B981)),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text('سددت ${(s.totalPaid / s.totalPurchases * 100).toStringAsFixed(0)}٪',
                        style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: isDark ? Colors.white54 : Colors.black54)),
                  ]),
                ],
                const SizedBox(height: 6),
                Row(children: [
                  Icon(Icons.receipt_long_rounded, size: 14, color: isDark ? Colors.white38 : Colors.black38),
                  const SizedBox(width: 5),
                  Text('اضغط لفتح كشف الحساب والفواتير والدفعات',
                      style: TextStyle(fontSize: 11.5, color: isDark ? Colors.white38 : Colors.black38)),
                ]),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _miniStat(String label, String value, bool isDark, {Color? color}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: TextStyle(fontSize: 11, color: isDark ? Colors.white54 : Colors.black45)),
        const SizedBox(height: 2),
        Text('$value ج.م',
            style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold, color: color)),
      ],
    );
  }
}
