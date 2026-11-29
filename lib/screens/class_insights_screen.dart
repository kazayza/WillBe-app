import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../services/api_service.dart';
import 'class_details_screen.dart';

// ============================================================
// لوحة مؤشرات الفصول والأنواع — النسخة الاحترافية
// رسوم بيانية حقيقية: عداد دائري للإشغال العام، ومخطط دائري
// لتوزيع الأطفال على الأنواع، وأعمدة مجمعة (أطفال مقابل سعة)
// لكل نوع، وأعمدة لأطفال الفروع، مع تفاصيل قابلة للتوسيع
// وتنبيهات عملية. الصلاحية: الإدارة فقط.
// ============================================================
class ClassInsightsScreen extends StatefulWidget {
  final int initialBranchId;
  final List<dynamic> branches;

  const ClassInsightsScreen({
    super.key,
    required this.initialBranchId,
    required this.branches,
  });

  @override
  State<ClassInsightsScreen> createState() => _ClassInsightsScreenState();
}

class _ClassInsightsScreenState extends State<ClassInsightsScreen> {
  static const Color _primary = Color(0xFF6366F1);

  // لوحة ألوان الأنواع بترتيب القائمة، وتدور عند زيادة الأنواع
  static const List<Color> _palette = [
    Color(0xFFF59E0B), // Kinder
    Color(0xFF06B6D4), // Pre KG
    Color(0xFF6366F1), // KG1
    Color(0xFF8B5CF6), // KG2
    Color(0xFFEC4899), // Jouniors
    Color(0xFF10B981),
    Color(0xFFF97316),
    Color(0xFF3B82F6),
    Color(0xFFEF4444),
    Color(0xFF14B8A6),
  ];
  static const Color _noTypeColor = Color(0xFF9CA3AF);

  int? _selectedBranchId; // null تعني كل الفروع
  bool _isLoading = true;
  String? _error;

  List<dynamic> _levels = [];
  List<Map<String, dynamic>> _classes = [];
  final Map<int, List<Map<String, dynamic>>> _classesByBranch = {};
  final Map<int, int> _unassignedByBranch = {};

  @override
  void initState() {
    super.initState();
    _selectedBranchId = widget.initialBranchId;
    _load();
  }

  List<int> get _targetBranchIds {
    if (_selectedBranchId != null) return [_selectedBranchId!];
    return widget.branches
        .map((b) => (b['IDbranch'] as num?)?.toInt())
        .whereType<int>()
        .toList();
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final levels = await ApiService.getClassLevels();
      final byBranch = <int, List<Map<String, dynamic>>>{};
      final unassigned = <int, int>{};
      for (final branchId in _targetBranchIds) {
        final list = await ApiService.getClassesDashboard(branchId);
        byBranch[branchId] = list.map((c) {
          final m = Map<String, dynamic>.from(c as Map);
          m['_branchId'] = branchId;
          return m;
        }).toList();
        final un = await ApiService.getUnassignedChildren(branchId,
            activityKind: 'دراسة');
        unassigned[branchId] = un.length;
      }
      if (!mounted) return;
      setState(() {
        _levels = levels;
        _classesByBranch
          ..clear()
          ..addAll(byBranch);
        _unassignedByBranch
          ..clear()
          ..addAll(unassigned);
        _classes = byBranch.values.expand((e) => e).toList();
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString().replaceAll('Exception: ', '');
        _isLoading = false;
      });
    }
  }

  // ---------- حسابات وألوان ----------
  int _childrenOf(Map<String, dynamic> cls) =>
      (cls['CurrentStudentCount'] as num?)?.toInt() ?? 0;

  int _capacityOf(Map<String, dynamic> cls) =>
      (cls['Capacity'] as num?)?.toInt() ?? 0;

  int get _totalChildren => _classes.fold(0, (s, c) => s + _childrenOf(c));
  int get _totalCapacity => _classes.fold(0, (s, c) => s + _capacityOf(c));
  int get _totalUnassigned =>
      _unassignedByBranch.values.fold(0, (s, n) => s + n);
  int get _fullClasses =>
      _classes.where((c) => _capacityOf(c) - _childrenOf(c) <= 0).length;

  double _occupancy(int children, int capacity) =>
      capacity <= 0 ? 0 : (children / capacity).clamp(0.0, 1.0);

  Color _occupancyColor(double ratio) {
    if (ratio >= 1.0) return Colors.red;
    if (ratio >= 0.85) return Colors.orange;
    return Colors.green;
  }

  Color _levelColor(int? levelId) {
    if (levelId == null) return _noTypeColor;
    for (int i = 0; i < _levels.length; i++) {
      if ((_levels[i]['LevelID'] as num?)?.toInt() == levelId) {
        return _palette[i % _palette.length];
      }
    }
    return _noTypeColor;
  }

  // مجموعات الأنواع: كل نوع بفصوله، ثم «بدون نوع» إن وجدت فصول
  List<Map<String, dynamic>> get _levelGroups {
    final groups = <Map<String, dynamic>>[];
    for (final level in _levels) {
      final levelId = (level['LevelID'] as num?)?.toInt();
      groups.add({
        'id': levelId,
        'name': level['LevelName']?.toString() ?? '',
        'color': _levelColor(levelId),
        'classes': _classes.where((c) => c['LevelID'] == levelId).toList(),
      });
    }
    final noType = _classes.where((c) => c['LevelID'] == null).toList();
    if (noType.isNotEmpty) {
      groups.add({
        'id': null,
        'name': 'بدون نوع',
        'color': _noTypeColor,
        'classes': noType,
      });
    }
    return groups;
  }

  int _groupChildren(Map<String, dynamic> g) => (g['classes'] as List)
      .fold(0, (s, c) => s + _childrenOf(c as Map<String, dynamic>));

  int _groupCapacity(Map<String, dynamic> g) => (g['classes'] as List)
      .fold(0, (s, c) => s + _capacityOf(c as Map<String, dynamic>));

  String _branchName(int branchId) {
    for (final b in widget.branches) {
      if ((b['IDbranch'] as num?)?.toInt() == branchId) {
        return b['branchName']?.toString() ?? 'فرع $branchId';
      }
    }
    return 'فرع $branchId';
  }

  void _openClass(Map<String, dynamic> cls) {
    final branchId = (cls['_branchId'] as num?)?.toInt() ?? _selectedBranchId;
    if (branchId == null) return;
    final data = Map<String, dynamic>.from(cls)..remove('_branchId');
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) =>
            ClassDetailsScreen(classData: data, branchId: branchId),
      ),
    ).then((_) => _load());
  }

  BoxDecoration _cardDecoration(bool isDark) {
    return BoxDecoration(
      color: isDark ? const Color(0xFF252836) : Colors.white,
      borderRadius: BorderRadius.circular(20),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withOpacity(isDark ? 0.25 : 0.06),
          blurRadius: 12,
          offset: const Offset(0, 4),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final auth = Provider.of<AuthProvider>(context, listen: false);
    final isAdmin = auth.user?.isAdmin ?? false;

    return Scaffold(
      appBar: AppBar(
        title: const Text("لوحة مؤشرات الفصول"),
        backgroundColor: _primary,
        foregroundColor: Colors.white,
      ),
      body: !isAdmin
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  "هذه اللوحة متاحة للإدارة فقط",
                  style: TextStyle(fontSize: 16),
                  textAlign: TextAlign.center,
                ),
              ),
            )
          : Column(
              children: [
                _buildBranchChips(isDark),
                Expanded(
                  child: _isLoading
                      ? const Center(child: CircularProgressIndicator())
                      : _error != null
                          ? _buildError()
                          : RefreshIndicator(
                              onRefresh: _load,
                              child: ListView(
                                padding: const EdgeInsets.all(16),
                                children: [
                                  _buildHeroGauge(isDark),
                                  const SizedBox(height: 16),
                                  _buildKpis(isDark),
                                  const SizedBox(height: 20),
                                  _buildSectionTitle(
                                      Icons.pie_chart_rounded,
                                      "توزيع الأطفال على الأنواع"),
                                  _buildDonutCard(isDark),
                                  const SizedBox(height: 20),
                                  _buildSectionTitle(Icons.bar_chart_rounded,
                                      "الأطفال مقابل السعة لكل نوع"),
                                  _buildBarsCard(isDark),
                                  const SizedBox(height: 20),
                                  _buildSectionTitle(Icons.layers_rounded,
                                      "تفاصيل الأنواع وفصولها"),
                                  ..._buildLevelCards(isDark),
                                  const SizedBox(height: 20),
                                  _buildSectionTitle(
                                      Icons.notifications_active_rounded,
                                      "تنبيهات"),
                                  ..._buildAlerts(isDark),
                                  if (_selectedBranchId == null) ...[
                                    const SizedBox(height: 20),
                                    _buildSectionTitle(
                                        Icons.compare_arrows_rounded,
                                        "مقارنة الفروع"),
                                    _buildBranchChartCard(isDark),
                                    const SizedBox(height: 12),
                                    ..._buildBranchRows(isDark),
                                  ],
                                  const SizedBox(height: 12),
                                ],
                              ),
                            ),
                ),
              ],
            ),
    );
  }

  Widget _buildError() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, size: 48, color: Colors.red),
            const SizedBox(height: 12),
            Text(_error!, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: _load,
              child: const Text("إعادة المحاولة"),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBranchChips(bool isDark) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            _branchChip(null, "كل الفروع", isDark),
            ...widget.branches.map((b) {
              final id = (b['IDbranch'] as num?)?.toInt();
              if (id == null) return const SizedBox.shrink();
              return _branchChip(
                  id, b['branchName']?.toString() ?? 'فرع $id', isDark);
            }),
          ],
        ),
      ),
    );
  }

  Widget _branchChip(int? branchId, String label, bool isDark) {
    final selected = _selectedBranchId == branchId;
    return Padding(
      padding: const EdgeInsets.only(left: 8),
      child: ChoiceChip(
        label: Text(label),
        selected: selected,
        selectedColor: _primary,
        labelStyle: TextStyle(
          color: selected
              ? Colors.white
              : (isDark ? Colors.white70 : Colors.black87),
          fontWeight: selected ? FontWeight.bold : FontWeight.normal,
        ),
        onSelected: (_) {
          setState(() => _selectedBranchId = branchId);
          _load();
        },
      ),
    );
  }

  Widget _buildSectionTitle(IconData icon, String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(7),
            decoration: BoxDecoration(
              color: _primary.withOpacity(0.12),
              borderRadius: BorderRadius.circular(9),
            ),
            child: Icon(icon, color: _primary, size: 18),
          ),
          const SizedBox(width: 10),
          Text(
            title,
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
  }

  // ---------- بطاقة العداد الدائري ----------
  Widget _buildHeroGauge(bool isDark) {
    final ratio = _occupancy(_totalChildren, _totalCapacity);
    final remaining = _totalCapacity - _totalChildren;
    final scopeLabel = _selectedBranchId == null
        ? "كل الفروع"
        : _branchName(_selectedBranchId!);

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF6366F1), Color(0xFF8B5CF6)],
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
        ),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: _primary.withOpacity(0.35),
            blurRadius: 16,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        children: [
          SizedBox(
            width: 132,
            height: 132,
            child: Stack(
              alignment: Alignment.center,
              children: [
                PieChart(
                  PieChartData(
                    startDegreeOffset: -90,
                    sectionsSpace: 0,
                    centerSpaceRadius: 46,
                    sections: [
                      PieChartSectionData(
                        value: _totalChildren.toDouble(),
                        color: Colors.white,
                        showTitle: false,
                        radius: 13,
                      ),
                      PieChartSectionData(
                        // عند غياب أي بيانات نرسم حلقة التتبع بقيمة رمزية
                        value: remaining > 0
                            ? remaining.toDouble()
                            : (_totalChildren > 0 ? 0 : 1),
                        color: Colors.white.withOpacity(0.25),
                        showTitle: false,
                        radius: 13,
                      ),
                    ],
                  ),
                ),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      "${(ratio * 100).round()}%",
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 26,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const Text(
                      "الإشغال العام",
                      style: TextStyle(color: Colors.white70, fontSize: 11),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 18),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  scopeLabel,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 12),
                _heroStat("الأطفال المسكنون", "$_totalChildren"),
                _heroStat("السعة الكلية", "$_totalCapacity"),
                _heroStat("مقاعد متاحة", "$remaining"),
                _heroStat("الفصول النشطة", "${_classes.length}"),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _heroStat(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 7),
      child: Row(
        children: [
          const Icon(Icons.circle, size: 7, color: Colors.white54),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              label,
              style: const TextStyle(color: Colors.white70, fontSize: 13),
            ),
          ),
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 15,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  // ---------- بطاقات المؤشرات ----------
  Widget _buildKpis(bool isDark) {
    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      crossAxisSpacing: 12,
      mainAxisSpacing: 12,
      childAspectRatio: 1.55,
      children: [
        _kpiCard(isDark, Icons.meeting_room_rounded, const Color(0xFF6366F1),
            "الفصول النشطة", "${_classes.length}", "في النطاق الحالي"),
        _kpiCard(isDark, Icons.child_care_rounded, const Color(0xFF06B6D4),
            "الأطفال المسكنون", "$_totalChildren", "من سعة $_totalCapacity"),
        _kpiCard(isDark, Icons.person_add_alt_rounded,
            const Color(0xFFF59E0B), "غير المسكنين", "$_totalUnassigned",
            "لنشاط الدراسة"),
        _kpiCard(isDark, Icons.block_rounded, const Color(0xFFEF4444),
            "فصول ممتلئة", "$_fullClasses", "تحتاج متابعة عند القبول"),
      ],
    );
  }

  Widget _kpiCard(bool isDark, IconData icon, Color color, String label,
      String value, String sub) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: _cardDecoration(isDark),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  color: color.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Icon(icon, color: color, size: 18),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 13,
                    color: isDark ? Colors.white70 : Colors.grey[700],
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            value,
            style: const TextStyle(fontSize: 23, fontWeight: FontWeight.bold),
          ),
          Text(
            sub,
            style: TextStyle(
              fontSize: 11,
              color: isDark ? Colors.white54 : Colors.grey[600],
            ),
          ),
        ],
      ),
    );
  }

  // ---------- المخطط الدائري: توزيع الأطفال ----------
  Widget _buildDonutCard(bool isDark) {
    final groups =
        _levelGroups.where((g) => _groupChildren(g) > 0).toList();
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: _cardDecoration(isDark),
      child: groups.isEmpty
          ? const Padding(
              padding: EdgeInsets.all(12),
              child: Text("لا يوجد أطفال مسكنون في النطاق الحالي بعد"),
            )
          : Column(
              children: [
                SizedBox(
                  height: 190,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      PieChart(
                        PieChartData(
                          startDegreeOffset: -90,
                          sectionsSpace: 3,
                          centerSpaceRadius: 52,
                          sections: groups.map((g) {
                            final children = _groupChildren(g);
                            final pct = _totalChildren <= 0
                                ? 0
                                : (children / _totalChildren * 100).round();
                            return PieChartSectionData(
                              value: children.toDouble(),
                              color: g['color'] as Color,
                              radius: 30,
                              title: "$pct%",
                              titleStyle: const TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            "$_totalChildren",
                            style: const TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            "طفل مسكن",
                            style: TextStyle(
                              fontSize: 11,
                              color:
                                  isDark ? Colors.white54 : Colors.grey[600],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 14,
                  runSpacing: 8,
                  children: groups.map((g) {
                    final children = _groupChildren(g);
                    return Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 11,
                          height: 11,
                          decoration: BoxDecoration(
                            color: g['color'] as Color,
                            borderRadius: BorderRadius.circular(3),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          "${g['name']}: $children",
                          style: const TextStyle(fontSize: 12.5),
                        ),
                      ],
                    );
                  }).toList(),
                ),
              ],
            ),
    );
  }

  // ---------- أعمدة مجمعة: أطفال مقابل سعة ----------
  Widget _buildBarsCard(bool isDark) {
    final groups = _levelGroups;
    final maxVal = groups.fold<int>(
      0,
      (m, g) {
        final c = _groupCapacity(g);
        final k = _groupChildren(g);
        return [m, c, k].reduce((a, b) => a > b ? a : b);
      },
    );
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: _cardDecoration(isDark),
      child: groups.isEmpty
          ? const Text("لا توجد أنواع معرفة بعد")
          : Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    _legendDot(
                        isDark ? Colors.white24 : const Color(0xFFD1D5DB),
                        "السعة"),
                    const SizedBox(width: 18),
                    _legendDot(_primary, "الأطفال (بألوان الأنواع في الدائري)"),
                  ],
                ),
                const SizedBox(height: 16),
                SizedBox(
                  height: 220,
                  child: BarChart(
                    BarChartData(
                      maxY: maxVal <= 0 ? 10 : maxVal * 1.18,
                      alignment: BarChartAlignment.spaceAround,
                      gridData: FlGridData(
                        show: true,
                        drawVerticalLine: false,
                        getDrawingHorizontalLine: (value) => FlLine(
                          color: isDark ? Colors.white10 : Colors.grey[200]!,
                          strokeWidth: 1,
                        ),
                      ),
                      borderData: FlBorderData(show: false),
                      titlesData: FlTitlesData(
                        topTitles: const AxisTitles(
                          sideTitles: SideTitles(showTitles: false),
                        ),
                        rightTitles: const AxisTitles(
                          sideTitles: SideTitles(showTitles: false),
                        ),
                        leftTitles: AxisTitles(
                          sideTitles: SideTitles(
                            showTitles: true,
                            reservedSize: 34,
                            getTitlesWidget: (value, meta) =>
                                SideTitleWidget(
                              meta: meta,
                              child: Text(
                                value.toInt().toString(),
                                style: TextStyle(
                                  fontSize: 10,
                                  color: isDark
                                      ? Colors.white54
                                      : Colors.grey[600],
                                ),
                              ),
                            ),
                          ),
                        ),
                        bottomTitles: AxisTitles(
                          sideTitles: SideTitles(
                            showTitles: true,
                            reservedSize: 30,
                            getTitlesWidget: (value, meta) {
                              final i = value.toInt();
                              if (i < 0 || i >= groups.length) {
                                return const SizedBox.shrink();
                              }
                              return SideTitleWidget(
                                meta: meta,
                                child: Padding(
                                  padding: const EdgeInsets.only(top: 6),
                                  child: Text(
                                    groups[i]['name'] as String,
                                    style: const TextStyle(fontSize: 10.5),
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                      barGroups: [
                        for (int i = 0; i < groups.length; i++)
                          BarChartGroupData(
                            x: i,
                            barsSpace: 3,
                            barRods: [
                              BarChartRodData(
                                toY: _groupCapacity(groups[i]).toDouble(),
                                width: 11,
                                color: isDark
                                    ? Colors.white24
                                    : const Color(0xFFD1D5DB),
                                borderRadius: const BorderRadius.vertical(
                                    top: Radius.circular(4)),
                              ),
                              BarChartRodData(
                                toY: _groupChildren(groups[i]).toDouble(),
                                width: 11,
                                color: groups[i]['color'] as Color,
                                borderRadius: const BorderRadius.vertical(
                                    top: Radius.circular(4)),
                              ),
                            ],
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
    );
  }

  Widget _legendDot(Color color, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 11,
          height: 11,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(3),
          ),
        ),
        const SizedBox(width: 6),
        Text(label, style: const TextStyle(fontSize: 12)),
      ],
    );
  }


  // ---------- تفاصيل الأنواع وفصولها ----------
  List<Widget> _buildLevelCards(bool isDark) {
    final cards = <Widget>[];
    for (final g in _levelGroups) {
      cards.add(_levelCard(isDark, g));
      cards.add(const SizedBox(height: 12));
    }
    if (cards.isEmpty) {
      cards.add(const Text("لا توجد أنواع معرفة بعد"));
    }
    return cards;
  }

  Widget _levelCard(bool isDark, Map<String, dynamic> g) {
    final group = (g['classes'] as List).cast<Map<String, dynamic>>();
    final children = _groupChildren(g);
    final capacity = _groupCapacity(g);
    final ratio = _occupancy(children, capacity);
    final color = g['color'] as Color;

    return Container(
      decoration: _cardDecoration(isDark),
      child: ExpansionTile(
        shape: const Border(),
        leading: Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        title: Row(
          children: [
            Expanded(
              child: Text(
                g['name'] as String,
                style:
                    const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
            ),
            Text(
              "${group.length} فصل",
              style: TextStyle(
                fontSize: 13,
                color: isDark ? Colors.white70 : Colors.grey[700],
              ),
            ),
          ],
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                "الأطفال: $children من سعة $capacity — الإشغال ${(ratio * 100).round()}%",
                style: TextStyle(
                  fontSize: 13,
                  color: isDark ? Colors.white70 : Colors.grey[700],
                ),
              ),
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(
                  value: ratio,
                  minHeight: 8,
                  backgroundColor: isDark ? Colors.white12 : Colors.grey[200],
                  valueColor:
                      AlwaysStoppedAnimation<Color>(_occupancyColor(ratio)),
                ),
              ),
            ],
          ),
        ),
        children: group.isEmpty
            ? [
                const Padding(
                  padding: EdgeInsets.all(16),
                  child: Text("لا توجد فصول من هذا النوع في النطاق الحالي"),
                ),
              ]
            : group.map((cls) => _classRow(isDark, cls)).toList(),
      ),
    );
  }

  Widget _classRow(bool isDark, Map<String, dynamic> cls) {
    final children = _childrenOf(cls);
    final capacity = _capacityOf(cls);
    final remaining = capacity - children;
    return ListTile(
      dense: true,
      title: Text(cls['ClassName']?.toString() ?? ''),
      subtitle: Text(
        cls['TeachersNames'] != null &&
                cls['TeachersNames'].toString().isNotEmpty
            ? "المدرسون: ${cls['TeachersNames']}"
            : "بلا مدرس مسند",
      ),
      trailing: Text(
        "$children / $capacity",
        style: TextStyle(
          fontWeight: FontWeight.bold,
          color: remaining <= 0 ? Colors.red : Colors.green,
        ),
      ),
      onTap: () => _openClass(cls),
    );
  }

  // ---------- التنبيهات ----------
  List<Widget> _buildAlerts(bool isDark) {
    final alerts = <Widget>[];
    final noType = _classes.where((c) => c['LevelID'] == null).toList();
    final full = _classes
        .where((c) => _capacityOf(c) - _childrenOf(c) <= 0)
        .toList();
    final noTeacher = _classes
        .where((c) =>
            c['TeachersNames'] == null ||
            c['TeachersNames'].toString().trim().isEmpty)
        .toList();

    if (noType.isNotEmpty) {
      alerts.add(_alertCard(isDark, Icons.help_outline_rounded,
          Colors.orange, "فصول بلا نوع محدد (${noType.length})", noType));
      alerts.add(const SizedBox(height: 12));
    }
    if (full.isNotEmpty) {
      alerts.add(_alertCard(isDark, Icons.block_rounded, Colors.red,
          "فصول ممتلئة (${full.length})", full));
      alerts.add(const SizedBox(height: 12));
    }
    if (noTeacher.isNotEmpty) {
      alerts.add(_alertCard(isDark, Icons.person_off_outlined, Colors.purple,
          "فصول بلا مدرس مسند (${noTeacher.length})", noTeacher));
      alerts.add(const SizedBox(height: 12));
    }
    if (_totalUnassigned > 0) {
      alerts.add(Container(
        padding: const EdgeInsets.all(16),
        decoration: _cardDecoration(isDark),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.teal.withOpacity(0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(Icons.person_add_alt_rounded,
                  color: Colors.teal, size: 20),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                "يوجد $_totalUnassigned طفلًا غير مسكن في نشاط الدراسة في النطاق الحالي",
                style: const TextStyle(fontSize: 14),
              ),
            ),
          ],
        ),
      ));
      alerts.add(const SizedBox(height: 12));
    }
    if (alerts.isEmpty) {
      alerts.add(const Text("لا توجد تنبيهات حاليًا"));
    }
    return alerts;
  }

  Widget _alertCard(bool isDark, IconData icon, Color color, String title,
      List<Map<String, dynamic>> classes) {
    return Container(
      decoration: _cardDecoration(isDark),
      child: ExpansionTile(
        shape: const Border(),
        leading: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: color.withOpacity(0.12),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: color, size: 20),
        ),
        title: Text(title,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
        children: classes.map((cls) => _classRow(isDark, cls)).toList(),
      ),
    );
  }

  // ---------- مقارنة الفروع ----------
  Widget _buildBranchChartCard(bool isDark) {
    final ids = _targetBranchIds;
    final values = ids.map((id) {
      final list = _classesByBranch[id] ?? [];
      return list.fold(0, (s, c) => s + _childrenOf(c));
    }).toList();
    final maxVal = values.fold<int>(0, (m, v) => v > m ? v : m);

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: _cardDecoration(isDark),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            "الأطفال المسكنون في كل فرع",
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 190,
            child: BarChart(
              BarChartData(
                maxY: maxVal <= 0 ? 10 : maxVal * 1.18,
                alignment: BarChartAlignment.spaceAround,
                gridData: FlGridData(
                  show: true,
                  drawVerticalLine: false,
                  getDrawingHorizontalLine: (value) => FlLine(
                    color: isDark ? Colors.white10 : Colors.grey[200]!,
                    strokeWidth: 1,
                  ),
                ),
                borderData: FlBorderData(show: false),
                titlesData: FlTitlesData(
                  topTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  rightTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 34,
                      getTitlesWidget: (value, meta) => SideTitleWidget(
                        meta: meta,
                        child: Text(
                          value.toInt().toString(),
                          style: TextStyle(
                            fontSize: 10,
                            color: isDark ? Colors.white54 : Colors.grey[600],
                          ),
                        ),
                      ),
                    ),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 30,
                      getTitlesWidget: (value, meta) {
                        final i = value.toInt();
                        if (i < 0 || i >= ids.length) {
                          return const SizedBox.shrink();
                        }
                        return SideTitleWidget(
                          meta: meta,
                          child: Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Text(
                              _branchName(ids[i]),
                              style: const TextStyle(fontSize: 10.5),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
                barGroups: [
                  for (int i = 0; i < ids.length; i++)
                    BarChartGroupData(
                      x: i,
                      barRods: [
                        BarChartRodData(
                          toY: values[i].toDouble(),
                          width: 26,
                          gradient: const LinearGradient(
                            colors: [Color(0xFF6366F1), Color(0xFF8B5CF6)],
                            begin: Alignment.bottomCenter,
                            end: Alignment.topCenter,
                          ),
                          borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(6)),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _buildBranchRows(bool isDark) {
    final rows = <Widget>[];
    for (final branchId in _targetBranchIds) {
      final list = _classesByBranch[branchId] ?? [];
      final children = list.fold(0, (s, c) => s + _childrenOf(c));
      final capacity = list.fold(0, (s, c) => s + _capacityOf(c));
      final ratio = _occupancy(children, capacity);
      rows.add(Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: _cardDecoration(isDark),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    _branchName(branchId),
                    style: const TextStyle(
                        fontSize: 15, fontWeight: FontWeight.bold),
                  ),
                ),
                Text(
                  "${list.length} فصل — $children طفل",
                  style: TextStyle(
                    fontSize: 13,
                    color: isDark ? Colors.white70 : Colors.grey[700],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: ratio,
                minHeight: 8,
                backgroundColor: isDark ? Colors.white12 : Colors.grey[200],
                valueColor:
                    AlwaysStoppedAnimation<Color>(_occupancyColor(ratio)),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              "الإشغال ${(ratio * 100).round()}% من سعة $capacity",
              style: TextStyle(
                fontSize: 12,
                color: isDark ? Colors.white54 : Colors.grey[600],
              ),
            ),
          ],
        ),
      ));
    }
    return rows;
  }
}
