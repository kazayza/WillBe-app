import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../models/employee_salary_summary_model.dart';
import '../providers/theme_provider.dart';
import '../services/api_service.dart';

/// ═══════════════════════════════════════════════════════════════
/// 📊 شاشة ملخص الموظفين النشطين
///    - جدول: الاسم + الفرع + آخر أساسي
///    - هيدر كروت: العدد + إجمالي الأساسيات حسب الفرع
///    الصلاحية: الحسابات + الأدمن
/// ═══════════════════════════════════════════════════════════════
class EmployeesSalarySummaryScreen extends StatefulWidget {
  const EmployeesSalarySummaryScreen({super.key});

  @override
  State<EmployeesSalarySummaryScreen> createState() =>
      _EmployeesSalarySummaryScreenState();
}

class _EmployeesSalarySummaryScreenState
    extends State<EmployeesSalarySummaryScreen> {
  List<ActiveEmployeeSummary> _employees = [];
  List<BranchSalaryStat> _stats = [];
  int _totalEmployees = 0;
  double _totalBaseSalary = 0;

  bool _isLoading = true;
  String? _error;

  // فلترة بالفرع
  String? _selectedBranch; // branchName أو null = الكل
  String _searchQuery = '';

  // 🆕 الترتيب
  _SortBy _sortBy = _SortBy.name;
  bool _sortAscending = true;

  // 🆕 التحكم في إظهار الأعمدة
  bool _showBranch = true;
  bool _showSalary = true;
  bool _showAddDate = false;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final response = await ApiService.getActiveEmployeesSummary();
      final data = (response['data'] as List? ?? [])
          .map((e) => ActiveEmployeeSummary.fromJson(e as Map<String, dynamic>))
          .toList();
      final stats = (response['stats'] as List? ?? [])
          .map((e) => BranchSalaryStat.fromJson(e as Map<String, dynamic>))
          .toList();

      setState(() {
        _employees = data;
        _stats = stats;
        _totalEmployees = response['totalEmployees'] ?? data.length;
        _totalBaseSalary =
            (response['totalBaseSalary'] ?? 0).toDouble();
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _error = e.toString().replaceAll('Exception:', '').trim();
        _isLoading = false;
      });
    }
  }

  // تطبيع عربي للبحث
  String _normalizeArabic(String text) {
    if (text.isEmpty) return text;
    return text
        .replaceAll(RegExp(r'[أإآ]'), 'ا')
        .replaceAll('ة', 'ه')
        .replaceAll('ى', 'ي')
        .replaceAll(RegExp(r'[ًٌٍَُِّْ]'), '')
        .toLowerCase();
  }

  List<ActiveEmployeeSummary> get _filteredEmployees {
    // أولاً فلترة الفرع + البحث
    final filtered = _employees.where((e) {
      if (_selectedBranch != null && e.branchName != _selectedBranch) {
        return false;
      }
      if (_searchQuery.trim().isEmpty) return true;
      final q = _normalizeArabic(_searchQuery.trim());
      final name = _normalizeArabic(e.empName);
      return name.contains(q);
    }).toList();

    // ثانياً الترتيب
    filtered.sort((a, b) {
      int cmp;
      switch (_sortBy) {
        case _SortBy.name:
          cmp = _normalizeArabic(a.empName).compareTo(_normalizeArabic(b.empName));
          break;
        case _SortBy.id:
          cmp = a.id.compareTo(b.id);
          break;
        case _SortBy.addDate:
          final da = a.addTime != null ? DateTime.tryParse(a.addTime!) : null;
          final db = b.addTime != null ? DateTime.tryParse(b.addTime!) : null;
          if (da == null && db == null) cmp = 0;
          else if (da == null) cmp = 1;
          else if (db == null) cmp = -1;
          else cmp = da.compareTo(db);
          break;
      }
      return _sortAscending ? cmp : -cmp;
    });

    return filtered;
  }

  String _formatCurrency(double value) {
    // تنسيق الرقم بفواصل الآلاف
    final s = value.toStringAsFixed(0);
    final buffer = StringBuffer();
    final chars = s.split('');
    for (int i = 0; i < chars.length; i++) {
      buffer.write(chars[i]);
      final remaining = chars.length - i - 1;
      if (remaining > 0 && remaining % 3 == 0) buffer.write(',');
    }
    return buffer.toString();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Provider.of<ThemeProvider>(context).isDark;
    final bg = isDark ? const Color(0xFF0F0F1E) : const Color(0xFFF5F7FA);

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        elevation: 0,
        backgroundColor: Colors.transparent,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new_rounded,
              color: isDark ? Colors.white : Colors.black87),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'ملخص الموظفين النشطين',
          style: TextStyle(
            color: isDark ? Colors.white : const Color(0xFF1F2937),
            fontWeight: FontWeight.bold,
          ),
        ),
        actions: [
          // 🆕 زر إعدادات العرض والترتيب
          IconButton(
            icon: const Icon(Icons.tune_rounded, color: Color(0xFF4FACFE)),
            onPressed: () => _showSettingsSheet(isDark),
            tooltip: 'إعدادات العرض والترتيب',
          ),
          IconButton(
            icon: const Icon(Icons.refresh_rounded, color: Color(0xFF4FACFE)),
            onPressed: _loadData,
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                _buildHeaderCards(isDark),
                _buildSearchAndFilter(isDark),
                Expanded(child: _buildTable(isDark)),
              ],
            ),
    );
  }

  // ═══════════════ إعدادات العرض والترتيب ═══════════════
  void _showSettingsSheet(bool isDark) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final cardColor = isDark ? const Color(0xFF1E1E2E) : Colors.white;
        final textColor = isDark ? Colors.white : const Color(0xFF1F2937);

        return StatefulBuilder(
          builder: (context, setSheetState) {
            return Container(
              padding: EdgeInsets.fromLTRB(20, 20, 20, MediaQuery.of(context).padding.bottom + 20),
              decoration: BoxDecoration(
                color: cardColor,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Handle + عنوان
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.grey[400],
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      const Icon(Icons.tune_rounded, color: Color(0xFF4FACFE), size: 22),
                      const SizedBox(width: 10),
                      Text(
                        'إعدادات العرض والترتيب',
                        style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: textColor),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),

                  // ─── الترتيب ───
                  Text('الترتيب حسب:', style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: textColor)),
                  const SizedBox(height: 10),
                  _sortOption(_SortBy.name, 'الاسم (أبجدي)', Icons.sort_by_alpha_rounded, textColor, isDark, setSheetState),
                  _sortOption(_SortBy.id, 'الكود (ID)', Icons.numbers_rounded, textColor, isDark, setSheetState),
                  _sortOption(_SortBy.addDate, 'تاريخ الإضافة', Icons.calendar_today_rounded, textColor, isDark, setSheetState),

                  const SizedBox(height: 8),
                  // اتجاه الترتيب
                  Row(
                    children: [
                      const Icon(Icons.swap_vert_rounded, color: Colors.grey, size: 18),
                      const SizedBox(width: 6),
                      Text('الاتجاه:', style: TextStyle(fontSize: 13, color: Colors.grey[600])),
                      const SizedBox(width: 10),
                      ChoiceChip(
                        label: const Text('تصاعدي'),
                        selected: _sortAscending,
                        onSelected: (v) => setSheetState(() => _sortAscending = true),
                        selectedColor: const Color(0xFF4FACFE).withOpacity(0.2),
                      ),
                      const SizedBox(width: 8),
                      ChoiceChip(
                        label: const Text('تنازلي'),
                        selected: !_sortAscending,
                        onSelected: (v) => setSheetState(() => _sortAscending = false),
                        selectedColor: const Color(0xFF4FACFE).withOpacity(0.2),
                      ),
                    ],
                  ),

                  const SizedBox(height: 20),
                  const Divider(height: 1),

                  // ─── إظهار الأعمدة ───
                  const SizedBox(height: 16),
                  Text('الأعمدة الظاهرة:', style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: textColor)),
                  const SizedBox(height: 10),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text('عمود الفرع', style: TextStyle(fontSize: 14, color: textColor)),
                    value: _showBranch,
                    activeColor: const Color(0xFF4FACFE),
                    onChanged: (v) => setSheetState(() => _showBranch = v),
                    dense: true,
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text('عمود آخر أساسي', style: TextStyle(fontSize: 14, color: textColor)),
                    value: _showSalary,
                    activeColor: const Color(0xFF4FACFE),
                    onChanged: (v) => setSheetState(() => _showSalary = v),
                    dense: true,
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text('عمود تاريخ الإضافة', style: TextStyle(fontSize: 14, color: textColor)),
                    value: _showAddDate,
                    activeColor: const Color(0xFF4FACFE),
                    onChanged: (v) => setSheetState(() => _showAddDate = v),
                    dense: true,
                  ),

                  const SizedBox(height: 16),
                  // زر إغلاق
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: () => Navigator.pop(context),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF4FACFE),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                      child: const Text('تم', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white)),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _sortOption(_SortBy value, String label, IconData icon, Color textColor, bool isDark, StateSetter setSheetState) {
    final selected = _sortBy == value;
    return GestureDetector(
      onTap: () => setSheetState(() => _sortBy = value),
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: selected
              ? const Color(0xFF4FACFE).withOpacity(0.12)
              : (isDark ? const Color(0xFF252836) : Colors.grey[50]),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? const Color(0xFF4FACFE) : Colors.transparent,
            width: 1.5,
          ),
        ),
        child: Row(
          children: [
            Icon(icon, size: 18, color: selected ? const Color(0xFF4FACFE) : Colors.grey),
            const SizedBox(width: 10),
            Text(
              label,
              style: TextStyle(
                fontSize: 14,
                fontWeight: selected ? FontWeight.bold : FontWeight.normal,
                color: textColor,
              ),
            ),
            const Spacer(),
            if (selected)
              const Icon(Icons.check_circle_rounded, color: Color(0xFF4FACFE), size: 20)
            else
              Icon(Icons.circle_outlined, color: Colors.grey[400], size: 20),
          ],
        ),
      ),
    );
  }

  // ═══════════════ كروت الهيدر (إجمالي + حسب الفرع) ═══════════════
  Widget _buildHeaderCards(bool isDark) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 4, 16, 0),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF4FACFE), Color(0xFF00F2FE)],
        ),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF4FACFE).withOpacity(0.35),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        children: [
          // الإجمالي العام
          Row(
            children: [
              _statCard(
                'إجمالي الموظفين',
                '$_totalEmployees',
                Icons.groups_rounded,
                Colors.white,
              ),
              _divider(),
              _statCard(
                'إجمالي الأساسيات',
                _formatCurrency(_totalBaseSalary),
                Icons.payments_rounded,
                Colors.white,
              ),
            ],
          ),
          const SizedBox(height: 16),
          // كروت الفروع
          if (_stats.isNotEmpty)
            SizedBox(
              height: 90,
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                itemCount: _stats.length,
                itemBuilder: (context, index) {
                  final stat = _stats[index];
                  final selected = _selectedBranch == stat.branchName;
                  return GestureDetector(
                    onTap: () {
                      setState(() {
                        _selectedBranch =
                            selected ? null : stat.branchName;
                      });
                    },
                    child: Container(
                      width: 150,
                      margin: const EdgeInsets.only(left: 10),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: selected
                            ? Colors.white
                            : Colors.white.withOpacity(0.15),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: selected
                              ? const Color(0xFF4FACFE)
                              : Colors.white.withOpacity(0.3),
                          width: 1.5,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            stat.branchName,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: selected
                                  ? const Color(0xFF1F2937)
                                  : Colors.white,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const Spacer(),
                          Row(
                            children: [
                              Icon(
                                Icons.person_rounded,
                                size: 14,
                                color: selected
                                    ? const Color(0xFF4FACFE)
                                    : Colors.white70,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                '${stat.employeeCount}',
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.bold,
                                  color: selected
                                      ? const Color(0xFF1F2937)
                                      : Colors.white,
                                ),
                              ),
                              const Spacer(),
                              Text(
                                _formatCurrency(stat.totalBaseSalary),
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.bold,
                                  color: selected
                                      ? const Color(0xFF1F2937)
                                      : Colors.white,
                                ),
                              ),
                            ],
                          ),
                        ],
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

  Widget _statCard(String label, String value, IconData icon, Color color) {
    return Expanded(
      child: Row(
        children: [
          Icon(icon, color: color, size: 28),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                value,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                label,
                style: TextStyle(
                  color: Colors.white.withOpacity(0.85),
                  fontSize: 11,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _divider() {
    return Container(
      width: 1,
      height: 45,
      color: Colors.white.withOpacity(0.25),
      margin: const EdgeInsets.symmetric(horizontal: 12),
    );
  }

  // ═══════════════ البحث + فلتر الفرع ═══════════════
  Widget _buildSearchAndFilter(bool isDark) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: Column(
        children: [
          TextField(
            onChanged: (v) => setState(() => _searchQuery = v),
            decoration: InputDecoration(
              hintText: 'بحث بالاسم...',
              prefixIcon: const Icon(Icons.search_rounded, color: Color(0xFF4FACFE)),
              suffixIcon: _searchQuery.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.clear_rounded),
                      onPressed: () => setState(() => _searchQuery = ''),
                    )
                  : null,
              filled: true,
              fillColor: isDark ? const Color(0xFF1E1E2E) : Colors.white,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide.none,
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide(
                  color: isDark
                      ? Colors.white.withOpacity(0.08)
                      : Colors.black.withOpacity(0.05),
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          // شريط فلتر الفرع
          SizedBox(
            height: 40,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                _branchChip('الكل', null, isDark),
                ..._stats.map((s) => _branchChip(
                    s.branchName, s.branchName, isDark)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _branchChip(String label, String? value, bool isDark) {
    final selected = _selectedBranch == value;
    return GestureDetector(
      onTap: () => setState(() => _selectedBranch = value),
      child: Container(
        margin: const EdgeInsets.only(left: 8),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: selected
              ? const Color(0xFF4FACFE)
              : (isDark ? const Color(0xFF1E1E2E) : Colors.white),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected
                ? const Color(0xFF4FACFE)
                : (isDark ? Colors.white.withOpacity(0.08) : Colors.black.withOpacity(0.06)),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.bold,
            color: selected ? Colors.white : (isDark ? Colors.white70 : Colors.grey[700]),
          ),
        ),
      ),
    );
  }

  // ═══════════════ الجدول ═══════════════
  Widget _buildTable(bool isDark) {
    if (_error != null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.error_outline_rounded, size: 60, color: Colors.grey[400]),
            const SizedBox(height: 16),
            Text(_error!, style: TextStyle(color: Colors.grey[600])),
            const SizedBox(height: 16),
            ElevatedButton(onPressed: _loadData, child: const Text('إعادة المحاولة')),
          ],
        ),
      );
    }

    final list = _filteredEmployees;

    if (list.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.people_outline_rounded, size: 80, color: Colors.grey[300]),
            const SizedBox(height: 16),
            Text('لا يوجد موظفين نشطين', style: TextStyle(color: Colors.grey[500], fontSize: 16)),
          ],
        ),
      );
    }

    final headerBg = isDark ? const Color(0xFF252836) : const Color(0xFFEFF6FF);
    final borderColor = isDark ? Colors.white.withOpacity(0.08) : Colors.black.withOpacity(0.08);
    final rowBg = isDark ? const Color(0xFF1E1E2E) : Colors.white;

    // 🆕 بناء الأعمدة الديناميكية حسب الإعدادات
    // كل عمود: (العرض, خلية الرأس, دالة خلية البيانات)
    final columns = <_ColumnDef>[
      _ColumnDef(
        flex: 2.2,
        header: _tableHeaderCell('الاسم', isDark),
        cell: (e) => _tableCell(e.empName, isDark, bold: true),
      ),
      if (_showBranch)
        _ColumnDef(
          flex: 1.5,
          header: _tableHeaderCell('الفرع', isDark),
          cell: (e) => _tableCell(e.branchName ?? '—', isDark),
        ),
      if (_showSalary)
        _ColumnDef(
          flex: 1.3,
          header: _tableHeaderCell('آخر أساسي', isDark, alignEnd: true),
          cell: (e) => _tableCell(
            _formatCurrency(e.lastBaseSalary),
            isDark,
            alignEnd: true,
            color: e.lastBaseSalary > 0 ? const Color(0xFF10B981) : const Color(0xFFF59E0B),
            bold: true,
          ),
        ),
      if (_showAddDate)
        _ColumnDef(
          flex: 1.5,
          header: _tableHeaderCell('تاريخ الإضافة', isDark),
          cell: (e) => _tableCell(_formatAddDate(e.addTime), isDark),
        ),
    ];

    final columnWidths = <int, TableColumnWidth>{
      for (int i = 0; i < columns.length; i++) i: FlexColumnWidth(columns[i].flex),
    };

    return RefreshIndicator(
      onRefresh: _loadData,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 100),
        children: [
          // ═══════════ الجدول الحقيقي (Table widget) ═══════════
          Container(
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: borderColor),
              color: rowBg,
            ),
            child: Table(
              columnWidths: columnWidths,
              border: TableBorder(
                horizontalInside: BorderSide(color: borderColor, width: 0.5),
                verticalInside: BorderSide(color: borderColor, width: 0.5),
              ),
              children: [
                // رأس الجدول
                TableRow(
                  decoration: BoxDecoration(color: headerBg),
                  children: columns.map((c) => c.header).toList(),
                ),
                // الصفوف
                ...list.map((e) {
                  return TableRow(
                    decoration: BoxDecoration(
                      color: isDark ? const Color(0xFF1E1E2E) : Colors.white,
                    ),
                    children: columns.map((c) => c.cell(e)).toList(),
                  );
                }),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // تنسيق تاريخ الإضافة (اختياري — يعرض - لو مش موجود)
  String _formatAddDate(String? raw) {
    if (raw == null || raw.isEmpty) return '—';
    try {
      final d = DateTime.parse(raw);
      return '${d.day}/${d.month}/${d.year}';
    } catch (_) {
      return '—';
    }
  }

  // خلية رأس الجدول
  Widget _tableHeaderCell(String text, bool isDark, {bool alignEnd = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      child: Text(
        text,
        textAlign: alignEnd ? TextAlign.end : TextAlign.start,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.bold,
          color: isDark ? Colors.white70 : const Color(0xFF1F2937),
        ),
      ),
    );
  }

  // خلية بيانات الجدول
  Widget _tableCell(
    String text,
    bool isDark, {
    bool alignEnd = false,
    Color? color,
    bool bold = false,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 11),
      child: Text(
        text,
        textAlign: alignEnd ? TextAlign.end : TextAlign.start,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 13,
          fontWeight: bold ? FontWeight.w600 : FontWeight.normal,
          color: color ?? (isDark ? Colors.grey[200] : const Color(0xFF374151)),
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════
// 🔢 أنواع الترتيب
// ═══════════════════════════════════════════════════════════════
enum _SortBy {
  name,
  id,
  addDate,
}

// ═══════════════════════════════════════════════════════════════
// 📐 تعريف عمود في الجدول (للبناء الديناميكي)
// ═══════════════════════════════════════════════════════════════
class _ColumnDef {
  final double flex;
  final Widget header;
  final Widget Function(ActiveEmployeeSummary) cell;

  _ColumnDef({
    required this.flex,
    required this.header,
    required this.cell,
  });
}
