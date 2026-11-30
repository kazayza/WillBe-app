import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:fl_chart/fl_chart.dart';
import '../providers/debt_provider.dart';
import '../providers/children_provider.dart';
import '../providers/theme_provider.dart';

class AdvancedKPIScreen extends StatefulWidget {
  const AdvancedKPIScreen({super.key});

  @override
  State<AdvancedKPIScreen> createState() => _AdvancedKPIScreenState();
}

class _AdvancedKPIScreenState extends State<AdvancedKPIScreen> {
  int? _selectedSessionId;
  int _selectedMonth = -1; // -1 = تلقائي (أعلى شهر)
  final _debtorsKey = GlobalKey();

  // ═══════════════ لوحة الألوان — كحلي وذهبي ═══════════════
  static const _navy = Color(0xFF16233F);
  static const _navy2 = Color(0xFF22355C);
  static const _gold = Color(0xFFC9A227);
  static const _green = Color(0xFF159A66);
  static const _greenBright = Color(0xFF2ECC8F);
  static const _red = Color(0xFFC93B3B);
  static const _orange = Color(0xFFD97A06);
  static const _blue = Color(0xFF2F5DA8);

  static const _monthNames = [
    'يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو',
    'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر',
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _initData());
  }

  Future<void> _initData() async {
    final cp = Provider.of<ChildrenProvider>(context, listen: false);
    if (cp.sessions.isEmpty) await cp.fetchSessions();
    if (cp.branches.isEmpty) await cp.fetchBranches();

    if (cp.sessions.isNotEmpty) {
      final current = _pickCurrentSession(cp.sessions) ?? cp.sessions.first;
      setState(() => _selectedSessionId = current['IDSession']);
      _loadData();
    }
  }

  /// اختيار العام الدراسي الحالي تلقائيًا:
  /// العام يبدأ في سبتمبر، واسمه مكتوب بسنتين (الأصغر هي سنة البداية).
  Map<String, dynamic>? _pickCurrentSession(List sessions) {
    final now = DateTime.now();
    final startYear = now.month >= 9 ? now.year : now.year - 1;
    Map<String, dynamic>? fallback;
    int? fallbackYear;
    for (final s in sessions) {
      final name = s['Sessions']?.toString() ?? '';
      final years = RegExp(r'\d{4}')
          .allMatches(name)
          .map((m) => int.parse(m.group(0)!))
          .toList();
      if (years.isEmpty) continue;
      final start = years.reduce((a, b) => a < b ? a : b);
      if (start == startYear) return s as Map<String, dynamic>;
      if (start < startYear &&
          (fallbackYear == null || start > fallbackYear)) {
        fallbackYear = start;
        fallback = s as Map<String, dynamic>;
      }
    }
    return fallback;
  }

  Future<void> _loadData() async {
    if (_selectedSessionId != null) {
      await Provider.of<DebtProvider>(context, listen: false)
          .fetchAdvancedKPIs(_selectedSessionId!);
    }
  }

  double _safe(dynamic val) => double.tryParse(val?.toString() ?? '0') ?? 0.0;

  /// نسبة معروضة بسقف 100%
  double _rate(dynamic val) => _safe(val).clamp(0, 100).toDouble();

  String _rateText(dynamic val) {
    final r = _rate(val);
    return r == r.roundToDouble()
        ? r.toStringAsFixed(0)
        : r.toStringAsFixed(1);
  }

  /// أرقام كاملة بفواصل آلاف — بلا اختصارات K وM
  String _formatFull(dynamic amount) {
    final fixed = _safe(amount).toStringAsFixed(0);
    final neg = fixed.startsWith('-');
    final digits = neg ? fixed.substring(1) : fixed;
    final buf = StringBuffer();
    for (int i = 0; i < digits.length; i++) {
      buf.write(digits[i]);
      final rest = digits.length - i - 1;
      if (rest > 0 && rest % 3 == 0) buf.write(',');
    }
    return (neg ? '-' : '') + buf.toString();
  }

  Color _rateColor(dynamic val) {
    final r = _safe(val);
    if (r >= 85) return _green;
    if (r >= 60) return _orange;
    return _red;
  }

  @override
  Widget build(BuildContext context) {
    final dp = Provider.of<DebtProvider>(context);
    final cp = Provider.of<ChildrenProvider>(context);
    final isDark = Provider.of<ThemeProvider>(context).isDark;
    final data = dp.advancedKpiData;

    final bg = isDark ? const Color(0xFF0E1420) : const Color(0xFFF2F4F9);
    final surface = isDark ? const Color(0xFF1A2438) : Colors.white;
    final muted = isDark ? const Color(0xFF212D47) : const Color(0xFFEEF2F9);
    final text = isDark ? Colors.white : _navy;
    final sub = isDark ? const Color(0xFF9DB0CC) : const Color(0xFF5A6B8A);
    final border =
        isDark ? const Color(0xFF2A3A5C) : const Color(0xFFC9D3E4);

    String sessionName = 'العام المالي';
    for (final s in cp.sessions) {
      if (s['IDSession'] == _selectedSessionId) {
        sessionName = s['Sessions']?.toString() ?? sessionName;
        break;
      }
    }

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: _navy,
        foregroundColor: Colors.white,
        elevation: 0,
        title: const Text('مؤشرات أداء المديونيات',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
        actions: [
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 12),
            child: Center(
              child: PopupMenuButton<int>(
                tooltip: 'العام المالي',
                onSelected: (v) {
                  setState(() {
                    _selectedSessionId = v;
                    _selectedMonth = -1;
                  });
                  _loadData();
                },
                itemBuilder: (_) => cp.sessions
                    .map((s) => PopupMenuItem<int>(
                          value: s['IDSession'] as int,
                          child: Text(s['Sessions']?.toString() ?? ''),
                        ))
                    .toList(),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(sessionName,
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.w700)),
                      const Icon(Icons.arrow_drop_down_rounded,
                          color: Colors.white, size: 18),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _loadData,
        child: CustomScrollView(
          slivers: [
            // ═══════════ الفلاتر اللاصقة ═══════════
            SliverPersistentHeader(
              pinned: true,
              delegate: _FiltersDelegate(
                height: 104,
                bg: bg,
                child: _buildFilters(cp, dp, surface, muted, text, sub, border),
              ),
            ),

            // ═══════════ المحتوى ═══════════
            if (dp.isAdvancedKpiLoading)
              const SliverFillRemaining(
                child: Center(child: CircularProgressIndicator(color: _navy)),
              )
            else if (data == null)
              SliverFillRemaining(
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.analytics_outlined, size: 64, color: sub),
                      const SizedBox(height: 16),
                      Text('اختر العام المالي لعرض المؤشرات',
                          style: TextStyle(color: sub, fontSize: 16)),
                    ],
                  ),
                ),
              )
            else ...[
              SliverToBoxAdapter(
                  child: _buildHero(data, isDark)),
              if (_safe(data['general']?['overdueInstallments']) > 0)
                SliverToBoxAdapter(child: _buildAttention(data, isDark)),
              SliverToBoxAdapter(
                  child: _buildKpiGrid(data, surface, text, sub, isDark)),
              SliverToBoxAdapter(
                  child: _buildTypes(data, surface, text, sub, isDark)),
              SliverToBoxAdapter(
                  child: _buildBranches(data, surface, muted, text, sub)),
              SliverToBoxAdapter(
                  child: _buildMonthly(data, surface, muted, text, sub, isDark)),
              if (dp.advancedInsights.isNotEmpty) ...[
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
                    child: Text('التوصيات والتحليلات',
                        style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: text)),
                  ),
                ),
                SliverToBoxAdapter(
                    child: _buildInsights(dp.advancedInsights, isDark)),
              ],
              if ((data['topDebtors'] as List?)?.isNotEmpty ?? false)
                SliverToBoxAdapter(
                  child: _buildDebtors(data, surface, muted, text, sub),
                ),
              const SliverToBoxAdapter(child: SizedBox(height: 24)),
            ],
          ],
        ),
      ),
    );
  }

  // ═══════════════════════ الفلاتر ═══════════════════════
  Widget _buildFilters(ChildrenProvider cp, DebtProvider dp, Color surface,
      Color muted, Color text, Color sub, Color border) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
      child: Column(
        children: [
          // زر مقسّم: الكل / دراسة / باص
          Container(
            decoration: BoxDecoration(
              color: muted,
              borderRadius: BorderRadius.circular(999),
            ),
            padding: const EdgeInsets.all(3),
            child: Row(
              children: ['الكل', 'دراسة', 'باص'].map((label) {
                final selected = dp.kpiSelectedType == label;
                return Expanded(
                  child: GestureDetector(
                    onTap: () {
                      if (_selectedSessionId != null) {
                        dp.setKpiTypeFilter(label, _selectedSessionId!);
                      }
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 7),
                      decoration: BoxDecoration(
                        color: selected ? _navy : Colors.transparent,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(label,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: selected ? Colors.white : sub)),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 8),
          // شرائح الفروع
          SizedBox(
            height: 34,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                _branchChip(null, 'كل الفروع', dp, surface, text, sub, border),
                ...cp.branches.map((b) => _branchChip(b['IDbranch'] as int?,
                    b['branchName']?.toString() ?? '', dp, surface, text, sub,
                    border)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _branchChip(int? id, String label, DebtProvider dp, Color surface,
      Color text, Color sub, Color border) {
    final selected = dp.kpiSelectedBranchId == id;
    return Padding(
      padding: const EdgeInsetsDirectional.only(end: 8),
      child: GestureDetector(
        onTap: () {
          if (_selectedSessionId != null) {
            dp.setKpiBranchFilter(id, _selectedSessionId!);
          }
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 6),
          decoration: BoxDecoration(
            color: selected ? const Color(0xFFD8E4F7) : surface,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
                color: selected ? _navy : border, width: selected ? 1.5 : 1),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(label,
                  style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: selected ? _navy : sub)),
              if (selected) ...[
                const SizedBox(width: 4),
                const Icon(Icons.check_rounded, size: 14, color: _navy),
              ],
            ],
          ),
        ),
      ),
    );
  }

  // ═══════════════════════ بطاقة نسبة التحصيل ═══════════════════════
  Widget _buildHero(Map<String, dynamic> data, bool isDark) {
    final g = data['general'] as Map<String, dynamic>? ?? {};
    final rate = _safe(g['collectionRate']);
    final String status;
    final Color chipBg;
    final Color chipFg;
    if (rate >= 85) {
      status = 'أداء ممتاز';
      chipBg = _greenBright.withOpacity(0.22);
      chipFg = const Color(0xFF6FE3AE);
    } else if (rate >= 65) {
      status = 'أداء جيد';
      chipBg = _greenBright.withOpacity(0.22);
      chipFg = const Color(0xFF6FE3AE);
    } else if (rate >= 45) {
      status = 'يحتاج متابعة';
      chipBg = _orange.withOpacity(0.25);
      chipFg = const Color(0xFFF2B25C);
    } else {
      status = 'يحتاج تدخلًا';
      chipBg = _red.withOpacity(0.28);
      chipFg = const Color(0xFFFF9D9D);
    }

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 12),
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [_navy, _navy2, Color(0xFF2A4470)],
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
        ),
        borderRadius: BorderRadius.circular(32),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('نسبة التحصيل الإجمالية',
                  style: TextStyle(color: Color(0xFFA9BAD6), fontSize: 13)),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 11, vertical: 4),
                decoration: BoxDecoration(
                    color: chipBg, borderRadius: BorderRadius.circular(999)),
                child: Text(status,
                    style: TextStyle(
                        color: chipFg,
                        fontSize: 11,
                        fontWeight: FontWeight.w700)),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(_rateText(g['collectionRate']),
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 64,
                      fontWeight: FontWeight.w800,
                      height: 1.05)),
              const Text('%',
                  style: TextStyle(
                      color: _gold, fontSize: 30, fontWeight: FontWeight.w800)),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: Container(
              height: 10,
              color: Colors.white.withOpacity(0.14),
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: FractionallySizedBox(
                  widthFactor: _rate(g['collectionRate']) / 100,
                  child: Container(
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(colors: [_gold, _greenBright]),
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              _heroFigure('المطلوب', g['totalRequired'], Colors.white),
              _heroDivider(),
              _heroFigure('المحصّل', g['totalPaid'], const Color(0xFF6FE3AE)),
              _heroDivider(),
              _heroFigure('المتبقي', g['remaining'], const Color(0xFFF2B25C)),
            ],
          ),
          const SizedBox(height: 10),
          const Text('الأرقام بالجنيه المصري — كاملة بلا اختصار',
              style: TextStyle(color: Color(0xFF8498BC), fontSize: 11)),
        ],
      ),
    );
  }

  Widget _heroFigure(String label, dynamic value, Color color) {
    return Expanded(
      child: Column(
        children: [
          Text(label,
              style: const TextStyle(color: Color(0xFFA9BAD6), fontSize: 11)),
          const SizedBox(height: 3),
          Text(_formatFull(value),
              style: TextStyle(
                  color: color, fontSize: 15, fontWeight: FontWeight.w800)),
        ],
      ),
    );
  }

  Widget _heroDivider() => Container(
      width: 1, height: 34, color: Colors.white.withOpacity(0.15));

  // ═══════════════════════ شريط الانتباه ═══════════════════════
  Widget _buildAttention(Map<String, dynamic> data, bool isDark) {
    final g = data['general'] as Map<String, dynamic>? ?? {};
    final overdue = _safe(g['overdueInstallments']).toStringAsFixed(0);
    final avg = _safe(g['avgDaysLate']).toStringAsFixed(0);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: GestureDetector(
        onTap: () {
          final ctx = _debtorsKey.currentContext;
          if (ctx != null) {
            Scrollable.ensureVisible(ctx,
                duration: const Duration(milliseconds: 500),
                curve: Curves.easeInOut,
                alignment: 0.05);
          }
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF3A2C14) : const Color(0xFFFDEBD3),
            borderRadius: BorderRadius.circular(24),
          ),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: _orange,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(Icons.warning_amber_rounded,
                    color: Colors.white, size: 20),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Text.rich(
                  TextSpan(children: [
                    TextSpan(
                        text: '$overdue أقساط متأخرة',
                        style: const TextStyle(fontWeight: FontWeight.w800)),
                    TextSpan(text: ' • متوسط التأخير $avg يومًا'),
                  ]),
                  style: TextStyle(
                      fontSize: 13,
                      color: isDark ? Colors.white : _navy,
                      height: 1.5),
                ),
              ),
              const Text('عرض',
                  style: TextStyle(
                      fontSize: 12, fontWeight: FontWeight.w800, color: _orange)),
              const Icon(Icons.chevron_left_rounded, color: _orange, size: 18),
            ],
          ),
        ),
      ),
    );
  }

  // ═══════════════════════ بطاقات المؤشرات ═══════════════════════
  Widget _buildKpiGrid(Map<String, dynamic> data, Color surface, Color text,
      Color sub, bool isDark) {
    final g = data['general'] as Map<String, dynamic>? ?? {};
    final items = <(String, dynamic, IconData, Color, Color)>[
      (
        'إجمالي الطلاب',
        g['totalChildren'],
        Icons.groups_rounded,
        _blue,
        isDark ? const Color(0xFF22355C) : const Color(0xFFEAF0FB),
      ),
      (
        'مسددين بالكامل',
        g['paidFullCount'],
        Icons.check_circle_rounded,
        _green,
        isDark ? const Color(0xFF14382A) : const Color(0xFFE4F6EE),
      ),
      (
        'سداد جزئي',
        g['partialPayCount'],
        Icons.pie_chart_rounded,
        _orange,
        isDark ? const Color(0xFF3A2C14) : const Color(0xFFFDEBD3),
      ),
      (
        'أقساط قادمة',
        g['upcomingInstallments'],
        Icons.schedule_rounded,
        _blue,
        isDark ? const Color(0xFF22355C) : const Color(0xFFEAF0FB),
      ),
    ];
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: GridView.count(
        crossAxisCount: 2,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        childAspectRatio: 1.62,
        children: items.map((it) {
          return Container(
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(
              color: it.$5,
              borderRadius: BorderRadius.circular(24),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(_formatFull(it.$2),
                          style: TextStyle(
                              fontSize: 23,
                              fontWeight: FontWeight.w800,
                              color: it.$4)),
                      const SizedBox(height: 2),
                      Text(it.$1, style: TextStyle(fontSize: 12, color: sub)),
                    ],
                  ),
                ),
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: it.$4.withOpacity(0.16),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Icon(it.$3, size: 17, color: it.$4),
                ),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }

  // ═══════════════════════ مقارنة الاشتراكات ═══════════════════════
  Widget _buildTypes(Map<String, dynamic> data, Color surface, Color text,
      Color sub, bool isDark) {
    final types = (data['types'] as List?) ?? [];
    Map<String, dynamic>? study;
    Map<String, dynamic>? bus;
    for (final t in types) {
      final kind = t['Kind_subscrip']?.toString() ?? '';
      if (kind.contains('الدراسة')) {
        study = t as Map<String, dynamic>;
      } else if (kind.contains('الباص') || kind.contains('باص')) {
        bus = t as Map<String, dynamic>;
      }
    }
    final cards = <Widget>[];
    if (study != null) {
      cards.add(_typeCard('الدراسة', study, isDark));
    }
    if (bus != null) {
      cards.add(_typeCard('الباص', bus, isDark));
    }
    if (cards.isEmpty) return const SizedBox.shrink();

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
          color: surface, borderRadius: BorderRadius.circular(28)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('مقارنة الاشتراكات',
              style: TextStyle(
                  fontSize: 15, fontWeight: FontWeight.w800, color: text)),
          const SizedBox(height: 13),
          if (cards.length == 2)
            Row(children: [
              Expanded(child: cards[0]),
              const SizedBox(width: 10),
              Expanded(child: cards[1]),
            ])
          else
            cards[0],
        ],
      ),
    );
  }

  Widget _typeCard(String name, Map<String, dynamic> t, bool isDark) {
    final rate = _safe(t['collectionRate']);
    final color = _rateColor(rate);
    final remaining = _safe(t['totalRequired']) - _safe(t['totalPaid']);
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: color.withOpacity(isDark ? 0.14 : 0.07),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(name,
                  style: const TextStyle(
                      fontSize: 13, fontWeight: FontWeight.w700)),
              Text('${_rateText(rate)}%',
                  style: TextStyle(
                      fontSize: 20, fontWeight: FontWeight.w800, color: color)),
            ],
          ),
          const SizedBox(height: 9),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: _rate(rate) / 100,
              minHeight: 8,
              backgroundColor: color.withOpacity(0.15),
              valueColor: AlwaysStoppedAnimation(color),
            ),
          ),
          const SizedBox(height: 9),
          Text('محصّل ${_formatFull(t['totalPaid'])}',
              style: const TextStyle(fontSize: 11, color: Color(0xFF5A6B8A))),
          const SizedBox(height: 2),
          Text.rich(TextSpan(children: [
            const TextSpan(
                text: 'متبقي ',
                style: TextStyle(fontSize: 11, color: Color(0xFF5A6B8A))),
            TextSpan(
                text: _formatFull(remaining),
                style: const TextStyle(
                    fontSize: 11, fontWeight: FontWeight.w700, color: _orange)),
          ])),
        ],
      ),
    );
  }

  // ═══════════════════════ أداء الفروع ═══════════════════════
  Widget _buildBranches(Map<String, dynamic> data, Color surface, Color muted,
      Color text, Color sub) {
    final branches = [...((data['branches'] as List?) ?? [])];
    branches.sort(
        (a, b) => _safe(b['collectionRate']).compareTo(_safe(a['collectionRate'])));
    if (branches.isEmpty) return const SizedBox.shrink();

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
          color: surface, borderRadius: BorderRadius.circular(28)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('أداء الفروع',
              style: TextStyle(
                  fontSize: 15, fontWeight: FontWeight.w800, color: text)),
          const SizedBox(height: 6),
          ...branches.asMap().entries.map((e) {
            final b = e.value as Map<String, dynamic>;
            final rate = _safe(b['collectionRate']);
            final color = _rateColor(rate);
            final parts = <String>[
              if (b['studyRate'] != null)
                'دراسة ${_rateText(b['studyRate'])}%',
              if (b['busRate'] != null) 'باص ${_rateText(b['busRate'])}%',
              'متبقي ${_formatFull(b['remaining'])}',
              _safe(b['overdueChildren']) > 0
                  ? '${_formatFull(b['overdueChildren'])} متأخر'
                  : 'لا متأخرين',
            ];
            return Padding(
              padding: EdgeInsets.only(top: e.key == 0 ? 8 : 14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: e.key == 0 ? _navy : muted,
                      shape: BoxShape.circle,
                    ),
                    child: Center(
                      child: Text('${e.key + 1}',
                          style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 13,
                              color: e.key == 0 ? _gold : sub)),
                    ),
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(b['branchName']?.toString() ?? '',
                                style: const TextStyle(
                                    fontSize: 13, fontWeight: FontWeight.w700)),
                            Text('${_rateText(rate)}%',
                                style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w800,
                                    color: color)),
                          ],
                        ),
                        const SizedBox(height: 6),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(99),
                          child: LinearProgressIndicator(
                            value: _rate(rate) / 100,
                            minHeight: 8,
                            backgroundColor: muted,
                            valueColor: AlwaysStoppedAnimation(color),
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(parts.join(' • '),
                            style: TextStyle(fontSize: 11, color: sub)),
                      ],
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  // ═══════════════════════ التحصيل الشهري ═══════════════════════
  Widget _buildMonthly(Map<String, dynamic> data, Color surface, Color muted,
      Color text, Color sub, bool isDark) {
    final rows = (data['monthly'] as List?) ?? [];
    if (rows.isEmpty) return const SizedBox.shrink();

    double maxAmount = 0;
    int maxIdx = 0;
    for (int i = 0; i < rows.length; i++) {
      final a = _safe(rows[i]['totalAmount']);
      if (a > maxAmount) {
        maxAmount = a;
        maxIdx = i;
      }
    }
    final sel = (_selectedMonth >= 0 && _selectedMonth < rows.length)
        ? _selectedMonth
        : maxIdx;
    final selRow = rows[sel] as Map<String, dynamic>;
    final selMonth = _safe(selRow['payMonth']).toInt();
    final selName =
        (selMonth >= 1 && selMonth <= 12) ? _monthNames[selMonth - 1] : 'شهر';
    final selYear = selRow['payYear']?.toString() ?? '';
    final barColor = isDark ? const Color(0xFF3D5A8A) : const Color(0xFFB9CBE8);
    final selColor = isDark ? _gold : _navy;

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
          color: surface, borderRadius: BorderRadius.circular(28)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('التحصيل الشهري',
              style: TextStyle(
                  fontSize: 15, fontWeight: FontWeight.w800, color: text)),
          const SizedBox(height: 14),
          SizedBox(
            height: 185,
            child: BarChart(
              BarChartData(
                alignment: BarChartAlignment.spaceAround,
                maxY: maxAmount * 1.15,
                barTouchData: BarTouchData(
                  enabled: true,
                  handleBuiltInTouches: false,
                  touchTooltipData: BarTouchTooltipData(
                    getTooltipItem: (_, __, ___, ____) => null,
                  ),
                  touchCallback: (event, response) {
                    final idx = response?.spot?.touchedBarGroupIndex;
                    if (idx != null && idx >= 0) {
                      setState(() => _selectedMonth = idx);
                    }
                  },
                ),
                titlesData: FlTitlesData(
                  topTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false)),
                  rightTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false)),
                  leftTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false)),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 28,
                      getTitlesWidget: (value, meta) {
                        final i = value.toInt();
                        if (i < 0 || i >= rows.length) {
                          return const SizedBox.shrink();
                        }
                        final show = rows.length <= 10 ||
                            i % 2 == 0 ||
                            i == sel;
                        if (!show) return const SizedBox.shrink();
                        final m = _safe(rows[i]['payMonth']).toInt();
                        final name =
                            (m >= 1 && m <= 12) ? _monthNames[m - 1] : '';
                        return Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(name,
                              style: TextStyle(
                                  fontSize: 9,
                                  fontWeight: i == sel
                                      ? FontWeight.w800
                                      : FontWeight.normal,
                                  color: i == sel ? text : sub)),
                        );
                      },
                    ),
                  ),
                ),
                gridData: const FlGridData(show: false),
                borderData: FlBorderData(show: false),
                barGroups: rows.asMap().entries.map((e) {
                  return BarChartGroupData(
                    x: e.key,
                    barRods: [
                      BarChartRodData(
                        toY: _safe(e.value['totalAmount']),
                        width: rows.length > 12 ? 10 : 16,
                        color: e.key == sel ? selColor : barColor,
                        borderRadius: const BorderRadius.only(
                          topLeft: Radius.circular(5),
                          topRight: Radius.circular(5),
                        ),
                      ),
                    ],
                  );
                }).toList(),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            decoration: BoxDecoration(
                color: muted, borderRadius: BorderRadius.circular(16)),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('$selName $selYear',
                    style: const TextStyle(
                        fontSize: 12, fontWeight: FontWeight.w800)),
                Text(
                    'محصّل ${_formatFull(selRow['totalAmount'])} • ${_formatFull(selRow['childrenCount'])} طالب',
                    style: TextStyle(fontSize: 12, color: sub)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ═══════════════════════ التوصيات ═══════════════════════
  Widget _buildInsights(List<Map<String, dynamic>> insights, bool isDark) {
    (Color, Color, IconData) styleFor(String type) {
      switch (type) {
        case 'success':
          return (
            isDark ? const Color(0xFF14382A) : const Color(0xFFE4F6EE),
            _green,
            Icons.check_circle_rounded,
          );
        case 'warning':
          return (
            isDark ? const Color(0xFF3A2C14) : const Color(0xFFFDEBD3),
            _orange,
            Icons.warning_amber_rounded,
          );
        case 'danger':
          return (
            isDark ? const Color(0xFF3D1D1D) : const Color(0xFFFBE7E7),
            _red,
            Icons.priority_high_rounded,
          );
        default:
          return (
            isDark ? const Color(0xFF22355C) : const Color(0xFFEAF0FB),
            _blue,
            Icons.info_rounded,
          );
      }
    }

    return SizedBox(
      height: 148,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: insights.length,
        separatorBuilder: (_, __) => const SizedBox(width: 10),
        itemBuilder: (_, i) {
          final ins = insights[i];
          final (bg, color, icon) = styleFor(ins['type']?.toString() ?? 'info');
          return Container(
            width: MediaQuery.of(context).size.width * 0.76,
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(
                color: bg, borderRadius: BorderRadius.circular(24)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: color.withOpacity(0.18),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Icon(icon, size: 17, color: color),
                ),
                const SizedBox(height: 9),
                Text(ins['title']?.toString() ?? '',
                    style: const TextStyle(
                        fontSize: 13, fontWeight: FontWeight.w800)),
                const SizedBox(height: 4),
                Expanded(
                  child: Text(ins['text']?.toString() ?? '',
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: 12,
                          height: 1.6,
                          color: isDark
                              ? const Color(0xFFC7D2E6)
                              : const Color(0xFF41605A))),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  // ═══════════════════════ أكثر المتأخرين ═══════════════════════
  Widget _buildDebtors(Map<String, dynamic> data, Color surface, Color muted,
      Color text, Color sub) {
    final debtors = (data['topDebtors'] as List?) ?? [];
    return Container(
      key: _debtorsKey,
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
          color: surface, borderRadius: BorderRadius.circular(28)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('أكثر المتأخرين',
              style: TextStyle(
                  fontSize: 15, fontWeight: FontWeight.w800, color: text)),
          const SizedBox(height: 6),
          ...debtors.asMap().entries.map((e) {
            final d = e.value as Map<String, dynamic>;
            final name = d['FullNameArabic']?.toString() ?? '';
            final required = _safe(d['totalRequired']);
            final paid = _safe(d['totalPaid']);
            final remaining = required - paid;
            final paidPct =
                required > 0 ? (paid / required * 100).clamp(0, 100) : 0.0;
            final days = _safe(d['daysLate']);
            final (riskLabel, riskColor) = days > 60
                ? ('حرج', _red)
                : days > 30
                    ? ('متوسط', _orange)
                    : ('منخفض', const Color(0xFFB98A1C));
            final kind =
                (d['Kind_subscrip']?.toString() ?? '').contains('الدراسة')
                    ? 'دراسة'
                    : 'باص';
            return Container(
              padding: EdgeInsets.only(
                  top: e.key == 0 ? 8 : 12,
                  bottom: e.key == debtors.length - 1 ? 2 : 12),
              decoration: BoxDecoration(
                border: e.key == debtors.length - 1
                    ? null
                    : Border(bottom: BorderSide(color: muted)),
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: riskColor.withOpacity(0.13),
                          shape: BoxShape.circle,
                        ),
                        child: Center(
                          child: Text(name.isNotEmpty ? name[0] : '؟',
                              style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 14,
                                  color: riskColor)),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(name,
                                style: const TextStyle(
                                    fontSize: 13, fontWeight: FontWeight.w700)),
                            const SizedBox(height: 2),
                            Text(
                                '${d['branchName'] ?? ''} • $kind',
                                style: TextStyle(fontSize: 11, color: sub)),
                          ],
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text('${_formatFull(remaining)} ج.م',
                              style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w800,
                                  color: _red)),
                          const SizedBox(height: 4),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: riskColor.withOpacity(0.13),
                              borderRadius: BorderRadius.circular(99),
                            ),
                            child: Text(
                                '${days.toStringAsFixed(0)} يوم — $riskLabel',
                                style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    color: riskColor)),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 9),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(99),
                    child: LinearProgressIndicator(
                      value: paidPct / 100,
                      minHeight: 6,
                      backgroundColor: riskColor.withOpacity(0.13),
                      valueColor: AlwaysStoppedAnimation(riskColor),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: Text(
                        'سدد ${paidPct.toStringAsFixed(0)}% من إجمالي مستحقاته',
                        style: TextStyle(fontSize: 10, color: sub)),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }
}

/// إبقاء شريط الفلاتر ثابتًا أعلى الشاشة أثناء التمرير
class _FiltersDelegate extends SliverPersistentHeaderDelegate {
  final Widget child;
  final double height;
  final Color bg;

  _FiltersDelegate(
      {required this.child, required this.height, required this.bg});

  @override
  double get minExtent => height;

  @override
  double get maxExtent => height;

  @override
  Widget build(
      BuildContext context, double shrinkOffset, bool overlapsContent) {
    return Container(color: bg, child: child);
  }

  @override
  bool shouldRebuild(covariant _FiltersDelegate oldDelegate) => true;
}
