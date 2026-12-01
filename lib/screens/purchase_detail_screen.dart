import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../providers/theme_provider.dart';
import '../services/checkin_service.dart';
import '../services/inventory_service.dart';

/// ═══════════════════════════════════════════════════════════════
/// 🧾 تفاصيل فاتورة شراء — وثيقة ورقية كاملة: ترويسة وبيانات
///    وجدول بنود مخطط وإجماليات وسجل دفعات، في بطاقة واحدة.
/// ═══════════════════════════════════════════════════════════════
const _teal = Color(0xFF0D9488);
const _tealDark = Color(0xFF0F766E);
const _tealDeep = Color(0xFF115E59);

class PurchaseDetailScreen extends StatefulWidget {
  final PurchaseRow purchase;
  final String supplierName;
  final List<Map<String, dynamic>> payments;
  const PurchaseDetailScreen({
    super.key,
    required this.purchase,
    required this.supplierName,
    required this.payments,
  });
  @override
  State<PurchaseDetailScreen> createState() => _PurchaseDetailScreenState();
}

class _PurchaseDetailScreenState extends State<PurchaseDetailScreen> {
  String? _branchName;
  final _dateFmt = DateFormat('dd/MM/yyyy', 'ar_EG');

  @override
  void initState() {
    super.initState();
    _loadBranch();
  }

  Future<void> _loadBranch() async {
    try {
      final bs = await CheckinService.branchesSettings();
      for (final b in bs) {
        final id = ((b['IDbranch'] ?? b['BranchID'] ?? b['branchId'] ?? b['ID']) as num?)?.toInt();
        if (id == widget.purchase.branchId) {
          if (mounted) {
            setState(() => _branchName =
                (b['branchName'] ?? b['BranchName'] ?? b['Name'])?.toString());
          }
          break;
        }
      }
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Provider.of<ThemeProvider>(context).isDark;
    final p = widget.purchase;
    final settled = p.remaining <= 0;
    final progress = p.total > 0 ? (p.paid / p.total).clamp(0.0, 1.0) : 0.0;
    final totalQty = p.lines.fold<int>(0, (t, l) => t + l.qty);
    final paperColor = isDark ? const Color(0xFF1B1B2E) : Colors.white;
    final faint = isDark ? Colors.white54 : Colors.black54;

    return Scaffold(
      backgroundColor: isDark ? null : const Color(0xFFF1F5F9),
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          // ── الترويسة ──
          SliverToBoxAdapter(
            child: Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(colors: [_teal, _tealDark, _tealDeep], begin: Alignment.topRight, end: Alignment.bottomLeft),
                borderRadius: BorderRadius.only(bottomLeft: Radius.circular(30), bottomRight: Radius.circular(30)),
              ),
              padding: const EdgeInsets.fromLTRB(20, 52, 20, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white, size: 19),
                    ),
                    const Text('فاتورة شراء',
                        style: TextStyle(color: Colors.white, fontSize: 21, fontWeight: FontWeight.bold)),
                    const Spacer(),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
                      decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.2), borderRadius: BorderRadius.circular(16)),
                      child: Text(settled ? 'مسددة بالكامل' : 'باقٍ ${p.remaining.toStringAsFixed(0)} ج.م',
                          style: const TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.bold)),
                    ),
                  ]),
                  const SizedBox(height: 4),
                  Padding(
                    padding: const EdgeInsets.only(right: 12),
                    child: Text('المورد: ${widget.supplierName} • رقم ${p.id}',
                        style: TextStyle(color: Colors.white.withValues(alpha: 0.9), fontSize: 13.5)),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: Colors.white.withValues(alpha: 0.25)),
                    ),
                    child: Row(children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('إجمالي الفاتورة', style: TextStyle(color: Colors.white.withValues(alpha: 0.9), fontSize: 12)),
                            Text('${p.total.toStringAsFixed(0)} ج.م',
                                style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.bold)),
                          ],
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text('سددت ${(progress * 100).round()}٪',
                              style: const TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.bold)),
                          const SizedBox(height: 6),
                          SizedBox(
                            width: 110,
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: LinearProgressIndicator(
                                value: progress,
                                minHeight: 7,
                                backgroundColor: Colors.white.withValues(alpha: 0.25),
                                valueColor: const AlwaysStoppedAnimation(Colors.white),
                              ),
                            ),
                          ),
                          const SizedBox(height: 5),
                          Text('مدفوع ${p.paid.toStringAsFixed(0)} • باقٍ ${p.remaining.toStringAsFixed(0)}',
                              style: TextStyle(color: Colors.white.withValues(alpha: 0.9), fontSize: 11.5)),
                        ],
                      ),
                    ]),
                  ),
                ],
              ),
            ),
          ),
          // ── الوثيقة الورقية ──
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 30),
            sliver: SliverList.list(
              children: [
                Container(
                  decoration: BoxDecoration(
                    color: paperColor,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.06)),
                    boxShadow: [
                      BoxShadow(color: Colors.black.withValues(alpha: isDark ? 0.3 : 0.08), blurRadius: 18, offset: const Offset(0, 8)),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // شريط علوي ملوّن
                      Container(
                        height: 6,
                        decoration: const BoxDecoration(
                          gradient: LinearGradient(colors: [_teal, _tealDark, _tealDeep]),
                          borderRadius: BorderRadius.only(topLeft: Radius.circular(18), topRight: Radius.circular(18)),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // ترويسة الوثيقة
                            Row(children: [
                              Container(
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: _teal.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(13),
                                ),
                                child: const Icon(Icons.receipt_long_rounded, color: _tealDark, size: 24),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text('فاتورة شراء رقم ${p.id}',
                                        style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800)),
                                    Text(
                                        'بتاريخ ${p.date != null ? _dateFmt.format(p.date!) : '—'} • من ${widget.supplierName}',
                                        style: TextStyle(fontSize: 12, color: faint)),
                                  ],
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                                decoration: BoxDecoration(
                                  color: (settled ? const Color(0xFF10B981) : const Color(0xFFF59E0B)).withValues(alpha: 0.13),
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: Text(settled ? 'مسددة' : 'مستحقة جزئيًا',
                                    style: TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.bold,
                                        color: settled ? const Color(0xFF059669) : const Color(0xFFD97706))),
                              ),
                            ]),
                            _dashed(isDark),
                            // بيانات الوثيقة
                            _metaRow(Icons.storefront_rounded, 'المورد', widget.supplierName, isDark),
                            _metaRow(Icons.warehouse_rounded, 'دخلت مخزون فرع', _branchName ?? 'فرع ${p.branchId}', isDark),
                            _metaRow(Icons.list_alt_rounded, 'عدد الأسطر', '${p.lines.length}', isDark),
                            _metaRow(Icons.inventory_2_rounded, 'إجمالي القطع', '$totalQty', isDark),
                            if (p.notes != null && p.notes!.isNotEmpty)
                              _metaRow(Icons.notes_rounded, 'ملاحظات', p.notes!, isDark),
                            _dashed(isDark),
                            // جدول البنود
                            const Row(children: [
                              Icon(Icons.shopping_basket_rounded, color: _teal, size: 18),
                              SizedBox(width: 8),
                              Text('بنود الفاتورة', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                            ]),
                            const SizedBox(height: 10),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                              decoration: BoxDecoration(
                                color: isDark ? Colors.white.withValues(alpha: 0.06) : const Color(0xFFF1F5F9),
                                borderRadius: BorderRadius.circular(9),
                              ),
                              child: const Row(children: [
                                Expanded(child: Text('الصنف', style: TextStyle(fontSize: 11.5, color: Colors.grey, fontWeight: FontWeight.bold))),
                                SizedBox(width: 46, child: Text('كمية', textAlign: TextAlign.center, style: TextStyle(fontSize: 11.5, color: Colors.grey, fontWeight: FontWeight.bold))),
                                SizedBox(width: 58, child: Text('تكلفة', textAlign: TextAlign.center, style: TextStyle(fontSize: 11.5, color: Colors.grey, fontWeight: FontWeight.bold))),
                                SizedBox(width: 74, child: Text('الإجمالي', textAlign: TextAlign.left, style: TextStyle(fontSize: 11.5, color: Colors.grey, fontWeight: FontWeight.bold))),
                              ]),
                            ),
                            const SizedBox(height: 4),
                            ...p.lines.asMap().entries.map((e) {
                              final l = e.value;
                              final zebra = e.key.isOdd;
                              return Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                                decoration: BoxDecoration(
                                  color: zebra
                                      ? (isDark ? Colors.white.withValues(alpha: 0.03) : const Color(0xFFF8FAFC))
                                      : Colors.transparent,
                                  borderRadius: BorderRadius.circular(9),
                                ),
                                child: Row(children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(l.itemName, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                                        Text(l.variantLabel, style: TextStyle(fontSize: 11.5, color: faint)),
                                      ],
                                    ),
                                  ),
                                  SizedBox(width: 46, child: Text('${l.qty}', textAlign: TextAlign.center, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600))),
                                  SizedBox(width: 58, child: Text(l.unitCost.toStringAsFixed(0), textAlign: TextAlign.center, style: const TextStyle(fontSize: 13))),
                                  SizedBox(
                                    width: 74,
                                    child: Text('${(l.qty * l.unitCost).toStringAsFixed(0)} ج.م',
                                        textAlign: TextAlign.left,
                                        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
                                  ),
                                ]),
                              );
                            }),
                            _dashed(isDark),
                            // الإجماليات
                            _totalRow('إجمالي الفاتورة', p.total, isDark),
                            _totalRow('المدفوع للمورد', p.paid, isDark, color: const Color(0xFF059669)),
                            const SizedBox(height: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                              decoration: BoxDecoration(
                                color: (settled ? const Color(0xFF10B981) : const Color(0xFFF59E0B)).withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Row(children: [
                                Text(settled ? 'الحساب مسدد بالكامل' : 'المتبقي على الحضانة',
                                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800)),
                                const Spacer(),
                                Text('${p.remaining.toStringAsFixed(0)} ج.م',
                                    style: TextStyle(
                                        fontSize: 17,
                                        fontWeight: FontWeight.w800,
                                        color: settled ? const Color(0xFF059669) : const Color(0xFFD97706))),
                              ]),
                            ),
                            _dashed(isDark),
                            // سجل الدفعات
                            const Row(children: [
                              Icon(Icons.payments_rounded, color: _teal, size: 18),
                              SizedBox(width: 8),
                              Text('سجل الدفعات المخصصة', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                            ]),
                            const SizedBox(height: 10),
                            if (widget.payments.isEmpty)
                              Text('لا توجد دفعات مخصصة لهذه الفاتورة حتى الآن — قد توجد دفعات عامة على حساب المورد في كشف حسابه.',
                                  style: TextStyle(fontSize: 12.5, height: 1.6, color: faint))
                            else
                              ...widget.payments.map((pay) {
                                final d = pay['RowDate'] != null ? DateTime.tryParse(pay['RowDate'].toString()) : null;
                                final amt = (pay['Amount'] as num?)?.toDouble() ?? 0;
                                return Padding(
                                  padding: const EdgeInsets.only(bottom: 9),
                                  child: Row(children: [
                                    Container(
                                      padding: const EdgeInsets.all(7),
                                      decoration: BoxDecoration(color: const Color(0xFF10B981).withValues(alpha: 0.12), borderRadius: BorderRadius.circular(10)),
                                      child: const Icon(Icons.payments_rounded, size: 15, color: Color(0xFF10B981)),
                                    ),
                                    const SizedBox(width: 9),
                                    Expanded(
                                      child: Text('دفعة — مصروف ${pay['RefID']}',
                                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                                    ),
                                    Column(
                                      crossAxisAlignment: CrossAxisAlignment.end,
                                      children: [
                                        Text('${amt.toStringAsFixed(0)} ج.م',
                                            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Color(0xFF059669))),
                                        Text(d != null ? _dateFmt.format(d) : '',
                                            style: TextStyle(fontSize: 11, color: faint)),
                                      ],
                                    ),
                                  ]),
                                );
                              }),
                            const SizedBox(height: 14),
                            // تذييل الوثيقة
                            Center(child: _barcode(isDark)),
                            const SizedBox(height: 7),
                            Center(
                              child: Text('WillBe • إدارة المشتريات والمخزون',
                                  style: TextStyle(fontSize: 11, color: faint, letterSpacing: 0.4)),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _dashed(bool isDark) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 13),
      child: Row(
        children: List.generate(
          36,
          (_) => Expanded(
            child: Container(
              height: 1.2,
              margin: const EdgeInsets.symmetric(horizontal: 2.2),
              color: isDark ? Colors.white24 : Colors.black12,
            ),
          ),
        ),
      ),
    );
  }

  Widget _barcode(bool isDark) {
    const widths = [2.0, 1.0, 3.0, 1.0, 1.0, 2.0, 1.0, 4.0, 1.0, 2.0, 2.0, 1.0, 3.0, 1.0, 2.0, 1.0, 1.0, 3.0, 2.0, 1.0, 4.0, 1.0, 2.0, 1.0, 3.0, 1.0, 2.0, 2.0, 1.0, 3.0];
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        for (int i = 0; i < widths.length; i++) ...[
          Container(width: widths[i], height: 30, color: isDark ? Colors.white38 : Colors.black45),
          const SizedBox(width: 2),
        ],
      ],
    );
  }

  Widget _totalRow(String label, double value, bool isDark, {Color? color}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(children: [
        Text(label, style: TextStyle(fontSize: 13.5, color: isDark ? Colors.white70 : Colors.black87)),
        const Spacer(),
        Text('${value.toStringAsFixed(0)} ج.م',
            style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.bold, color: color)),
      ]),
    );
  }

  Widget _metaRow(IconData icon, String label, String value, bool isDark) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(children: [
        Icon(icon, size: 17, color: _teal),
        const SizedBox(width: 9),
        Text(label, style: TextStyle(fontSize: 13, color: isDark ? Colors.white54 : Colors.black54)),
        const Spacer(),
        Flexible(
          child: Text(value,
              textAlign: TextAlign.left,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
        ),
      ]),
    );
  }
}
