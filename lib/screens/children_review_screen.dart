import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../models/child_review_model.dart';
import '../providers/theme_provider.dart';
import '../services/api_service.dart';
import 'child_form_screen.dart';
import 'duplicate_children_screen.dart';

/// ═══════════════════════════════════════════════════════════════
/// 🚨 شاشة "الأطفال محتاجين مراجعة للبيانات"
/// تعرض الأطفال اللي عندهم مشاكل في بياناتهم:
///   - العمر غير مسجل (فاضي أو 0)
///   - العمر غير صحيح (زي كتابة سنة 2026 مكان العمر)
///   - الرقم القومي غير مسجل
///   - تاريخ الميلاد غير مسجل
/// ═══════════════════════════════════════════════════════════════
class ChildrenReviewScreen extends StatefulWidget {
  const ChildrenReviewScreen({super.key});

  @override
  State<ChildrenReviewScreen> createState() => _ChildrenReviewScreenState();
}

class _ChildrenReviewScreenState extends State<ChildrenReviewScreen>
    with SingleTickerProviderStateMixin {
  List<ChildReviewItem> _children = [];
  ReviewFilter _filter = ReviewFilter.all;
  String _searchQuery = '';
  bool _isLoading = true;
  String? _error;

  late AnimationController _animController;
  late Animation<double> _fadeAnimation;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      duration: const Duration(milliseconds: 600),
      vsync: this,
    );
    _fadeAnimation = CurvedAnimation(parent: _animController, curve: Curves.easeOut);
    _animController.forward();
    _loadData();
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final response = await ApiService.getChildrenNeedingReview();
      final data = response['data'] as List? ?? [];
      setState(() {
        _children = data
            .map((e) => ChildReviewItem.fromJson(e as Map<String, dynamic>))
            .toList();
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _error = e.toString().replaceAll('Exception:', '').trim();
        _isLoading = false;
      });
    }
  }

  // ─────────────── إحصائيات ───────────────
  int get _total => _children.length;
  int get _missingAgeCount =>
      _children.where((c) => c.missingAge).length;
  int get _invalidAgeCount =>
      _children.where((c) => c.invalidAge).length;
  int get _missingNidCount =>
      _children.where((c) => c.missingNationalID).length;
  int get _missingBirthDateCount =>
      _children.where((c) => c.missingBirthDate).length;
  int get _missingClassCount =>
      _children.where((c) => c.missingClass).length;

  // ─────────────── الفلترة + البحث ───────────────
  List<ChildReviewItem> get _filtered {
    return _children.where((c) {
      final matchesFilter = switch (_filter) {
        ReviewFilter.all => true,
        ReviewFilter.missingAge => c.missingAge,
        ReviewFilter.invalidAge => c.invalidAge,
        ReviewFilter.missingNationalID => c.missingNationalID,
        ReviewFilter.missingBirthDate => c.missingBirthDate,
        ReviewFilter.missingClass => c.missingClass,
      };
      if (!matchesFilter) return false;

      if (_searchQuery.trim().isEmpty) return true;
      final q = _searchQuery.trim().toLowerCase();
      return c.fullNameArabic.toLowerCase().contains(q) ||
          c.id.toString().contains(q);
    }).toList();
  }

  void _openChildForEdit(ChildReviewItem child) async {
    HapticFeedback.lightImpact();
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ChildFormScreen(childId: child.id),
      ),
    );
    if (result == true) _loadData();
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
          'أطفال محتاجين مراجعة',
          style: TextStyle(
            color: isDark ? Colors.white : const Color(0xFF1F2937),
            fontWeight: FontWeight.bold,
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded, color: Color(0xFF6366F1)),
            onPressed: _loadData,
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                _buildSummaryHeader(isDark),
                _buildDuplicatesEntry(isDark),
                _buildSearchAndFilters(isDark),
                Expanded(child: _buildList(isDark)),
              ],
            ),
    );
  }

  // ═══════════════ مدخل الأسماء المكررة ═══════════════
  Widget _buildDuplicatesEntry(bool isDark) {
    final card = isDark ? const Color(0xFF1B1B2E) : Colors.white;
    final text = isDark ? Colors.white : const Color(0xFF1F2937);
    final sub = isDark ? Colors.white54 : Colors.black54;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Material(
        color: card,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () async {
            await Navigator.push(
              context,
              MaterialPageRoute(
                  builder: (_) => const DuplicateChildrenScreen()),
            );
            _loadData();
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(9),
                  decoration: BoxDecoration(
                    color: const Color(0xFF6366F1).withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.people_alt_rounded,
                      color: Color(0xFF6366F1), size: 21),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('الأسماء المكررة',
                          style: TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w800,
                              color: text)),
                      Text('أطفال مسجلون أكثر من مرة — بالرقم القومي أو بالاسم',
                          style: TextStyle(fontSize: 11.5, color: sub)),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_left_rounded, color: Colors.grey),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ═══════════════ الهيدر الملخص ═══════════════
  Widget _buildSummaryHeader(bool isDark) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 4, 16, 0),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFF97316), Color(0xFFEF4444)],
        ),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFF97316).withOpacity(0.35),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              const Icon(Icons.warning_amber_rounded, color: Colors.white, size: 30),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'الأطفال المحتاجين لمراجعة البيانات',
                  style: TextStyle(
                    color: Colors.white.withOpacity(0.95),
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              Text(
                '$_total',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 32,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          // شبكة الإحصائيات
          Row(
            children: [
              _miniStat('عمر ناقص', _missingAgeCount, const Color(0xFFFDE68A)),
              _miniStat('عمر خاطئ', _invalidAgeCount, const Color(0xFFFECACA)),
              _miniStat('بدون قومي', _missingNidCount, const Color(0xFFBFDBFE)),
              _miniStat('بدون ميلاد', _missingBirthDateCount, const Color(0xFFDDD6FE)),
              _miniStat('بدون فصل', _missingClassCount, const Color(0xFFCCFBF1)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _miniStat(String label, int count, Color color) {
    return Expanded(
      child: Column(
        children: [
          Text(
            '$count',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.white.withOpacity(0.85),
              fontSize: 10,
            ),
          ),
        ],
      ),
    );
  }

  // ═══════════════ البحث + الفلاتر ═══════════════
  Widget _buildSearchAndFilters(bool isDark) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: Column(
        children: [
          TextField(
            onChanged: (v) => setState(() => _searchQuery = v),
            decoration: InputDecoration(
              hintText: 'بحث بالاسم أو رقم الطفل...',
              prefixIcon: const Icon(Icons.search_rounded, color: Color(0xFFF97316)),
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
          const SizedBox(height: 12),
          // فلاتر أفقية قابلة للتمرير
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _filterChip(ReviewFilter.all, 'الكل', _total, isDark,
                    const Color(0xFF6366F1)),
                _filterChip(ReviewFilter.missingAge, 'عمر ناقص',
                    _missingAgeCount, isDark, const Color(0xFFF59E0B)),
                _filterChip(ReviewFilter.invalidAge, 'عمر خاطئ',
                    _invalidAgeCount, isDark, const Color(0xFFEF4444)),
                _filterChip(ReviewFilter.missingNationalID, 'بدون قومي',
                    _missingNidCount, isDark, const Color(0xFF3B82F6)),
                _filterChip(ReviewFilter.missingBirthDate, 'بدون ميلاد',
                    _missingBirthDateCount, isDark, const Color(0xFF8B5CF6)),
                _filterChip(ReviewFilter.missingClass, 'بدون فصل',
                    _missingClassCount, isDark, const Color(0xFF0D9488)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _filterChip(ReviewFilter filter, String label, int count, bool isDark,
      Color accent) {
    final selected = _filter == filter;
    return Padding(
      padding: const EdgeInsets.only(left: 8),
      child: GestureDetector(
        onTap: () => setState(() => _filter = filter),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: selected
                ? accent
                : (isDark ? const Color(0xFF1E1E2E) : Colors.white),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected
                  ? accent
                  : (isDark
                      ? Colors.white.withOpacity(0.08)
                      : Colors.black.withOpacity(0.06)),
            ),
          ),
          child: Row(
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: selected
                      ? Colors.white
                      : (isDark ? Colors.white70 : Colors.grey[700]),
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: selected ? Colors.white.withOpacity(0.2) : accent.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  '$count',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: selected ? Colors.white : accent,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ═══════════════ القائمة ═══════════════
  Widget _buildList(bool isDark) {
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

    final list = _filtered;

    if (list.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.verified_rounded, size: 80, color: Colors.green[300]),
            const SizedBox(height: 16),
            Text(
              _children.isEmpty
                  ? '🎉 مفيش أطفال محتاجين مراجعة — كل البيانات مكتملة'
                  : 'لا توجد نتائج مطابقة للفلتر الحالي',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey[500], fontSize: 15),
            ),
          ],
        ),
      );
    }

    final cardColor = isDark ? const Color(0xFF1E1E2E) : Colors.white;

    return RefreshIndicator(
      onRefresh: _loadData,
      child: FadeTransition(
        opacity: _fadeAnimation,
        child: ListView.builder(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
          itemCount: list.length,
          itemBuilder: (context, index) {
            return _buildChildCard(list[index], isDark, cardColor);
          },
        ),
      ),
    );
  }

  Widget _buildChildCard(ChildReviewItem child, bool isDark, Color cardColor) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isDark ? Colors.white.withOpacity(0.08) : Colors.black.withOpacity(0.05),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(isDark ? 0.2 : 0.05),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              // Avatar
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFFF97316), Color(0xFFEF4444)],
                  ),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Center(
                  child: Text(
                    child.fullNameArabic.isNotEmpty
                        ? child.fullNameArabic.characters.first
                        : '؟',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              // الاسم + الفرع + الفصل
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      child.fullNameArabic,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: isDark ? Colors.white : const Color(0xFF1F2937),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      [
                        'رقم ${child.id}',
                        if (child.branchName != null) child.branchName!,
                        if (child.className != null) 'فصل ${child.className}',
                      ].join(' • '),
                      style: TextStyle(fontSize: 12, color: Colors.grey[500]),
                    ),
                  ],
                ),
              ),
              // زر التعديل
              GestureDetector(
                onTap: () => _openChildForEdit(child),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: const Color(0xFF6366F1).withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Row(
                    children: [
                      Icon(Icons.edit_rounded, color: Color(0xFF6366F1), size: 16),
                      SizedBox(width: 4),
                      Text(
                        'مراجعة',
                        style: TextStyle(
                          color: Color(0xFF6366F1),
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          // شارات المشاكل
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (child.missingAge)
                _issueBadge('العمر غير مسجل', const Color(0xFFF59E0B)),
              if (child.invalidAge)
                _issueBadge('العمر خاطئ: ${child.age}', const Color(0xFFEF4444)),
              if (child.missingNationalID)
                _issueBadge('بدون رقم قومي', const Color(0xFF3B82F6)),
              if (child.missingBirthDate)
                _issueBadge('بدون تاريخ ميلاد', const Color(0xFF8B5CF6)),
              if (child.missingClass)
                _issueBadge('بدون فصل', const Color(0xFF0D9488)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _issueBadge(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.error_outline_rounded, color: color, size: 14),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
