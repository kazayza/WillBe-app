import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';
import '../providers/theme_provider.dart';
import '../services/checkin_service.dart';
import '../services/inventory_service.dart';

/// ═══════════════════════════════════════════════════════════════
/// 🔁 تحويلات المخزون — إرسال بين الفروع بخطوتين: خصم من المرسل
///    وحالة «في الطريق»، ثم استلام المستلم بالعدد الواصل فعليًا
///    وأي عجز يظهر موثّقًا. التصميم بلغة شاشتي البصمة والملف.
/// ═══════════════════════════════════════════════════════════════
const _teal = Color(0xFF0D9488);
const _tealDark = Color(0xFF0F766E);
const _tealDeep = Color(0xFF115E59);

class TransfersScreen extends StatefulWidget {
  const TransfersScreen({super.key});
  @override
  State<TransfersScreen> createState() => _TransfersScreenState();
}

class _TransfersScreenState extends State<TransfersScreen> {
  List<TransferRow> _rows = [];
  bool _loading = true;
  String _filter = 'all'; // all / sent / received / received_short
  final _dateFmt = DateFormat('dd/MM/yyyy hh:mm a', 'ar_EG');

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
      final rows = await InventoryService.getTransfers();
      if (mounted) setState(() { _rows = rows; _loading = false; });
    } catch (e) {
      if (mounted) {
        setState(() => _loading = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(InventoryService.errorMessage(e))));
      }
    }
  }

  String? get _myName =>
      Provider.of<AuthProvider>(context, listen: false).user?.fullName;

  Future<void> _openCreate() async {
    final done = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => CreateTransferScreen(byName: _myName)),
    );
    if (done == true) _load();
  }

  Future<void> _receive(TransferRow t) async {
    final ctrl = TextEditingController(text: '${t.qtySent}');
    final qty = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('استلام التحويل'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${t.itemName} — ${t.variantLabel}'),
            Text('من ${t.fromBranchName} • المرسل ${t.qtySent}',
                style: const TextStyle(fontSize: 12.5, color: Colors.grey)),
            const SizedBox(height: 14),
            TextField(
              controller: ctrl,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: const InputDecoration(
                labelText: 'العدد الواصل فعليًا', border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 8),
            const Text('إن وصل أقل من المرسل يُسجّل الفرق عجزًا موثّقًا للمراجعة',
                style: TextStyle(fontSize: 11.5, color: Colors.grey)),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, int.tryParse(ctrl.text) ?? -1),
            child: const Text('تأكيد الاستلام'),
          ),
        ],
      ),
    );
    if (qty == null || qty < 0 || !mounted) return;
    try {
      final msg = await InventoryService.receiveTransfer(t.id, qty, _myName);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
        _load();
      }
    } catch (e) {
      if (mounted) {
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
    final shown = _rows.where((t) => _filter == 'all' || t.status == _filter).toList();
    final pending = _rows.where((t) => t.isPending).toList();
    final inTransitQty = pending.fold<int>(0, (a, t) => a + t.qtySent);

    return Scaffold(
      backgroundColor: bg,
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: _teal,
        onPressed: _openCreate,
        icon: const Icon(Icons.swap_horiz_rounded, color: Colors.white),
        label: const Text('تحويل جديد', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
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
                    const Text('تحويلات المخزون',
                        style: TextStyle(color: Colors.white, fontSize: 21, fontWeight: FontWeight.bold)),
                  ]),
                  const SizedBox(height: 14),
                  Row(children: [
                    _glassStat('${_rows.length}', 'تحويل', Icons.swap_horiz_rounded),
                    const SizedBox(width: 10),
                    _glassStat('${pending.length}', 'بانتظار الاستلام', Icons.schedule_rounded),
                    const SizedBox(width: 10),
                    _glassStat('$inTransitQty', 'قطعة في الطريق', Icons.local_shipping_rounded),
                  ]),
                ],
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
              child: Wrap(
                spacing: 8,
                children: [
                  ('all', 'الكل'),
                  ('sent', 'بانتظار الاستلام'),
                  ('received', 'تم الاستلام'),
                  ('received_short', 'بعجز'),
                ].map((f) {
                  final sel = _filter == f.$1;
                  return ChoiceChip(
                    label: Text(f.$2),
                    selected: sel,
                    selectedColor: _teal,
                    labelStyle: TextStyle(color: sel ? Colors.white : null, fontWeight: FontWeight.w600),
                    onSelected: (_) => setState(() => _filter = f.$1),
                  );
                }).toList(),
              ),
            ),
          ),
          if (_loading)
            const SliverFillRemaining(child: Center(child: CircularProgressIndicator(color: _teal)))
          else if (shown.isEmpty)
            SliverFillRemaining(
              child: Center(
                child: Text('لا توجد تحويلات',
                    style: TextStyle(color: isDark ? Colors.white54 : Colors.black45, fontSize: 15)),
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 90),
              sliver: SliverList.builder(
                itemCount: shown.length,
                itemBuilder: (_, i) => _transferCard(shown[i], isDark),
              ),
            ),
        ],
      ),
    );
  }

  Widget _transferCard(TransferRow t, bool isDark) {
    final (statusText, statusColor) = switch (t.status) {
      'sent' => ('في الطريق — بانتظار الاستلام', const Color(0xFFF59E0B)),
      'received' => ('تم الاستلام كاملًا', const Color(0xFF10B981)),
      _ => ('تم الاستلام بعجز ${(t.qtySent - (t.qtyReceived ?? 0))}', const Color(0xFFEF4444)),
    };
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: _cardDeco(isDark),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Container(
              padding: const EdgeInsets.all(9),
              decoration: BoxDecoration(color: _teal.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(12)),
              child: const Icon(Icons.swap_horiz_rounded, color: _teal, size: 19),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text('${t.itemName} — ${t.variantLabel}',
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14.5)),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
              decoration: BoxDecoration(color: statusColor.withValues(alpha: 0.13), borderRadius: BorderRadius.circular(16)),
              child: Text(statusText,
                  style: TextStyle(color: statusColor, fontSize: 10.5, fontWeight: FontWeight.bold)),
            ),
          ]),
          const SizedBox(height: 10),
          Text('${t.fromBranchName} ← ${t.toBranchName} • الكمية ${t.qtySent}${t.qtyReceived != null ? ' • وصل ${t.qtyReceived}' : ''}',
              style: TextStyle(fontSize: 12.5, color: isDark ? Colors.white70 : Colors.black54)),
          const SizedBox(height: 4),
          Text('أرسل ${t.sentBy ?? ''} • ${t.sentAt != null ? _dateFmt.format(t.sentAt!) : ''}',
              style: TextStyle(fontSize: 11.5, color: isDark ? Colors.white38 : Colors.black38)),
          if (t.isPending) ...[
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: _teal),
                onPressed: () => _receive(t),
                icon: const Icon(Icons.download_done_rounded, size: 18),
                label: const Text('استلام في الفرع المستلم'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// شاشة إنشاء تحويل: مصدر ووجهة وصنف ومتغير وكمية لا تتجاوز المتاح.
class CreateTransferScreen extends StatefulWidget {
  final String? byName;
  const CreateTransferScreen({super.key, this.byName});
  @override
  State<CreateTransferScreen> createState() => _CreateTransferScreenState();
}

class _CreateTransferScreenState extends State<CreateTransferScreen> {
  List<({int id, String name})> _branches = [];
  List<InvItem> _items = [];
  int? _fromId;
  int? _toId;
  int? _itemId;
  int? _variantId;
  int _qty = 1;
  Map<int, int> _stock = {};
  bool _loading = true;
  bool _saving = false;
  final _notesCtrl = TextEditingController();
  final _qtyCtrl = TextEditingController(text: '1');

  void _setQty(int v) {
    _qty = v < 1 ? 1 : v;
    _qtyCtrl.text = '$_qty';
  }

  InvItem? get _item {
    for (final i in _items) {
      if (i.id == _itemId) return i;
    }
    return null;
  }

  int get _available => _variantId != null ? (_stock[_variantId] ?? 0) : 0;

  @override
  void initState() {
    super.initState();
    _init();
  }

  @override
  void dispose() {
    _notesCtrl.dispose();
    _qtyCtrl.dispose();
    super.dispose();
  }

  Future<void> _init() async {
    try {
      final bs = await CheckinService.branchesSettings();
      _branches = bs.map((b) => (
            id: ((b['IDbranch'] ?? b['BranchID'] ?? b['branchId'] ?? b['ID']) as num).toInt(),
            name: (b['branchName'] ?? b['BranchName'] ?? b['Name'])?.toString() ?? '',
          )).toList();
      _items = (await InventoryService.getItems()).where((i) => i.isActive).toList();
      if (_branches.isNotEmpty) _fromId = _branches.first.id;
      if (_branches.length > 1) _toId = _branches[1].id;
    } catch (_) {}
    if (mounted) setState(() => _loading = false);
    _refreshStock();
  }

  Future<void> _refreshStock() async {
    if (_fromId == null) return;
    try {
      final s = await InventoryService.getStock(branchId: _fromId, includeZero: true);
      if (mounted) setState(() => _stock = {for (final r in s.rows) r.variantId: r.qty});
    } catch (_) {}
  }

  Future<void> _save() async {
    if (_fromId == null || _toId == null || _variantId == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('اختر الفرعين والصنف ومتغيره')));
      return;
    }
    if (_fromId == _toId) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('لا يمكن التحويل لنفس الفرع')));
      return;
    }
    if (_qty < 1 || _qty > _available) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('الكمية لا تتجاوز المتاح ($_available)')));
      return;
    }
    setState(() => _saving = true);
    try {
      await InventoryService.createTransfer(
        variantId: _variantId!, fromBranchId: _fromId!, toBranchId: _toId!,
        qty: _qty, byName: widget.byName,
        notes: _notesCtrl.text.trim().isEmpty ? null : _notesCtrl.text.trim(),
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم إرسال التحويل — بانتظار الاستلام')));
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(InventoryService.errorMessage(e))));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Provider.of<ThemeProvider>(context).isDark;
    final bg = isDark ? const Color(0xFF0F0F1E) : const Color(0xFFF5F7FA);
    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        title: const Text('تحويل جديد'),
        backgroundColor: _teal,
        foregroundColor: Colors.white,
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: _teal))
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    Expanded(child: _branchField('من فرع (المصدر)', _fromId, (v) {
                      setState(() { _fromId = v; _setQty(1); });
                      _refreshStock();
                    })),
                    const SizedBox(width: 12),
                    Expanded(child: _branchField('إلى فرع (الوجهة)', _toId, (v) => setState(() => _toId = v))),
                  ]),
                  const SizedBox(height: 14),
                  DropdownButtonFormField<int>(
                    value: _itemId,
                    decoration: const InputDecoration(labelText: 'الصنف', border: OutlineInputBorder(), isDense: true),
                    items: _items.map((i) => DropdownMenuItem<int>(value: i.id, child: Text(i.name))).toList(),
                    onChanged: (v) {
                      setState(() {
                        _itemId = v;
                        final actives = _item?.variants.where((x) => x.isActive).toList() ?? [];
                        _variantId = actives.isNotEmpty ? actives.first.id : null;
                        _setQty(1);
                      });
                    },
                  ),
                  const SizedBox(height: 12),
                  if (_item != null)
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: _item!.variants.where((v) => v.isActive).map((v) {
                        final sel = _variantId == v.id;
                        return GestureDetector(
                          onTap: () => setState(() { _variantId = v.id; _setQty(1); }),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            decoration: BoxDecoration(
                              color: sel ? _teal : (isDark ? Colors.grey[800] : Colors.white),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(color: sel ? _teal : Colors.grey[400]!),
                            ),
                            child: Text('${v.label} • متاح ${_stock[v.id] ?? 0}',
                                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: sel ? Colors.white : null)),
                          ),
                        );
                      }).toList(),
                    ),
                  const SizedBox(height: 16),
                  Row(children: [
                    const Text('الكمية', style: TextStyle(fontWeight: FontWeight.w600)),
                    const SizedBox(width: 10),
                    IconButton(
                      onPressed: _qty > 1 ? () => setState(() => _setQty(_qty - 1)) : null,
                      icon: const Icon(Icons.remove_circle_outline_rounded),
                    ),
                    SizedBox(
                      width: 86,
                      child: TextField(
                        controller: _qtyCtrl,
                        textAlign: TextAlign.center,
                        keyboardType: TextInputType.number,
                        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                        decoration: const InputDecoration(isDense: true, border: OutlineInputBorder()),
                        onChanged: (v) {
                          final n = int.tryParse(v);
                          if (n != null && n > 0) setState(() => _qty = n);
                        },
                        onTapOutside: (_) {
                          if (_qtyCtrl.text.isEmpty || (int.tryParse(_qtyCtrl.text) ?? 0) < 1) {
                            _qtyCtrl.text = '$_qty';
                          }
                        },
                      ),
                    ),
                    IconButton(
                      onPressed: _qty < _available ? () => setState(() => _setQty(_qty + 1)) : null,
                      icon: const Icon(Icons.add_circle_outline_rounded),
                    ),
                    const Spacer(),
                    Text('المتاح $_available',
                        style: TextStyle(color: isDark ? Colors.white54 : Colors.black45, fontSize: 12.5)),
                  ]),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _notesCtrl,
                    decoration: const InputDecoration(labelText: 'ملاحظات (اختياري)', border: OutlineInputBorder(), isDense: true),
                  ),
                  const SizedBox(height: 24),
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(backgroundColor: _teal),
                      onPressed: _saving ? null : _save,
                      icon: const Icon(Icons.send_rounded, size: 19),
                      label: Text(_saving ? 'جارٍ الإرسال...' : 'إرسال التحويل'),
                    ),
                  ),
                ],
              ),
            ),
    );
  }

  Widget _branchField(String label, int? value, ValueChanged<int?> onChanged) {
    return DropdownButtonFormField<int>(
      value: value,
      decoration: InputDecoration(labelText: label, border: const OutlineInputBorder(), isDense: true),
      items: _branches.map((b) => DropdownMenuItem<int>(value: b.id, child: Text(b.name, overflow: TextOverflow.ellipsis))).toList(),
      onChanged: onChanged,
    );
  }
}
