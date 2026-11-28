import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../models/class_archive_model.dart';
import '../providers/children_provider.dart';
import '../providers/theme_provider.dart';
import '../services/api_service.dart';

/// ═══════════════════════════════════════════════════════════════
/// 📂 شاشة أرشيف الفصول الشامل
///    تعرض كل الأطفال المؤرشفين من كل الفصول مع فلاتر
///    (فرع + نشاط + فترة زمنية)
/// ═══════════════════════════════════════════════════════════════
class ClassArchiveScreen extends StatefulWidget {
  const ClassArchiveScreen({super.key});

  @override
  State<ClassArchiveScreen> createState() => _ClassArchiveScreenState();
}

class _ClassArchiveScreenState extends State<ClassArchiveScreen> {
  List<ClassArchiveItem> _items = [];
  List<dynamic> _branches = [];
  List<dynamic> _activities = [];

  int? _selectedBranchId;
  String? _selectedActivity;
  DateTime? _fromDate;
  DateTime? _toDate;
  String _searchQuery = '';

  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadLookups();
    _loadData();
  }

  // جلب الفروع والأنشطة
  Future<void> _loadLookups() async {
    try {
      final branches = await ApiService.get('expenses/branches');
      final activities = await ApiService.getClassActivities();
      if (mounted) {
        setState(() {
          _branches = branches is List ? branches : [];
          _activities = activities;
        });
      }
    } catch (_) {}
  }

  Future<void> _loadData() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final data = await ApiService.getClassesArchive(
        branchId: _selectedBranchId,
        activityKind: _selectedActivity,
        fromDate: _fromDate != null
            ? DateFormat('yyyy-MM-dd').format(_fromDate!)
            : null,
        toDate: _toDate != null
            ? DateFormat('yyyy-MM-dd').format(_toDate!)
            : null,
      );
      setState(() {
        _items = data
            .map((e) => ClassArchiveItem.fromJson(e as Map<String, dynamic>))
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

  // تطبيع عربي
  String _normalizeArabic(String text) {
    if (text.isEmpty) return text;
    return text
        .replaceAll(RegExp(r'[أإآ]'), 'ا')
        .replaceAll('ة', 'ه')
        .replaceAll('ى', 'ي')
        .replaceAll(RegExp(r'[ًٌٍَُِّْ]'), '')
        .toLowerCase();
  }

  List<ClassArchiveItem> get _filtered {
    if (_searchQuery.trim().isEmpty) return _items;
    final q = _normalizeArabic(_searchQuery.trim());
    return _items.where((e) {
      final name = _normalizeArabic(e.childName ?? '');
      final cls = _normalizeArabic(e.className ?? '');
      return name.contains(q) || cls.contains(q);
    }).toList();
  }

  String _formatDate(String? raw) {
    if (raw == null || raw.isEmpty) return '—';
    try {
      return DateFormat('d MMM yyyy', 'ar').format(DateTime.parse(raw));
    } catch (_) {
      return '—';
    }
  }

  // لون النشاط
  Color _activityColor(String? activity) {
    switch (activity) {
      case 'دراسة':
        return const Color(0xFF6366F1);
      case 'Summer Camp':
        return const Color(0xFFF59E0B);
      case 'Winter Camp':
        return const Color(0xFF3B82F6);
      case 'رحلات':
        return const Color(0xFF10B981);
      case 'ورش':
        return const Color(0xFF8B5CF6);
      default:
        return const Color(0xFF6B7280);
    }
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
          'أرشيف الفصول',
          style: TextStyle(
            color: isDark ? Colors.white : const Color(0xFF1F2937),
            fontWeight: FontWeight.bold,
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded, color: Color(0xFF8B5CF6)),
            onPressed: _loadData,
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                _buildHeader(isDark),
                _buildFilters(isDark),
                Expanded(child: _buildList(isDark)),
              ],
            ),
    );
  }

  // الهيدر الإحصائي
  Widget _buildHeader(bool isDark) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 4, 16, 0),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF8B5CF6), Color(0xFF6366F1)],
        ),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF8B5CF6).withOpacity(0.35),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Row(
        children: [
          const Icon(Icons.archive_rounded, color: Colors.white, size: 32),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'إجمالي الأطفال المؤرشفين',
                  style: TextStyle(
                    color: Colors.white.withOpacity(0.85),
                    fontSize: 13,
                  ),
                ),
                Text(
                  '${_items.length}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 30,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // الفلاتر
  Widget _buildFilters(bool isDark) {
    final cardColor = isDark ? const Color(0xFF1E1E2E) : Colors.white;
    final textColor = isDark ? Colors.white : const Color(0xFF1F2937);

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          // بحث
          TextField(
            onChanged: (v) => setState(() => _searchQuery = v),
            decoration: InputDecoration(
              hintText: 'بحث بالطفل أو الفصل...',
              prefixIcon: const Icon(Icons.search_rounded, color: Color(0xFF8B5CF6)),
              suffixIcon: _searchQuery.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.clear_rounded),
                      onPressed: () => setState(() => _searchQuery = ''),
                    )
                  : null,
              filled: true,
              fillColor: isDark ? const Color(0xFF252836) : Colors.grey[50],
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none,
              ),
            ),
          ),
          const SizedBox(height: 12),

          // فرع + نشاط
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<int?>(
                  initialValue: _selectedBranchId,
                  isExpanded: true,
                  decoration: _dropdownDecoration('الفرع', textColor),
                  items: [
                    const DropdownMenuItem<int?>(
                      value: null,
                      child: Text('كل الفروع', overflow: TextOverflow.ellipsis),
                    ),
                    ..._branches.map((b) {
                      return DropdownMenuItem<int?>(
                        value: b['IDbranch'],
                        child: Text(
                          b['branchName'] ?? '',
                          overflow: TextOverflow.ellipsis,
                        ),
                      );
                    }),
                  ],
                  onChanged: (v) {
                    setState(() => _selectedBranchId = v);
                    _loadData();
                  },
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: DropdownButtonFormField<String?>(
                  initialValue: _selectedActivity,
                  isExpanded: true,
                  decoration: _dropdownDecoration('النشاط', textColor),
                  items: [
                    const DropdownMenuItem<String?>(
                      value: null,
                      child: Text('كل الأنشطة', overflow: TextOverflow.ellipsis),
                    ),
                    ..._activities.map((a) {
                      final name = a['activityName']?.toString() ?? '';
                      return DropdownMenuItem<String?>(
                        value: name,
                        child: Text(name, overflow: TextOverflow.ellipsis),
                      );
                    }),
                  ],
                  onChanged: (v) {
                    setState(() => _selectedActivity = v);
                    _loadData();
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // فترة من/إلى
          Row(
            children: [
              Expanded(
                child: _dateField('من', _fromDate, isDark, () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: _fromDate ?? DateTime.now(),
                    firstDate: DateTime(2020),
                    lastDate: DateTime(2030),
                  );
                  if (picked != null) {
                    setState(() => _fromDate = picked);
                    _loadData();
                  }
                }, () {
                  setState(() => _fromDate = null);
                  _loadData();
                }),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _dateField('إلى', _toDate, isDark, () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: _toDate ?? DateTime.now(),
                    firstDate: DateTime(2020),
                    lastDate: DateTime(2030),
                  );
                  if (picked != null) {
                    setState(() => _toDate = picked);
                    _loadData();
                  }
                }, () {
                  setState(() => _toDate = null);
                  _loadData();
                }),
              ),
            ],
          ),
        ],
      ),
    );
  }

  InputDecoration _dropdownDecoration(String label, Color textColor) {
    return InputDecoration(
      labelText: label,
      labelStyle: TextStyle(color: textColor, fontSize: 13),
      filled: true,
      fillColor: textColor == Colors.white ? const Color(0xFF252836) : Colors.grey[50],
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide.none,
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    );
  }

  Widget _dateField(
    String label,
    DateTime? date,
    bool isDark,
    VoidCallback onTap,
    VoidCallback onClear,
  ) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF252836) : Colors.grey[50],
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: date != null ? const Color(0xFF8B5CF6) : Colors.transparent,
          ),
        ),
        child: Row(
          children: [
            Icon(Icons.calendar_today_rounded,
                size: 16, color: date != null ? const Color(0xFF8B5CF6) : Colors.grey),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                date != null ? DateFormat('dd/MM/yyyy').format(date!) : label,
                style: TextStyle(
                  fontSize: 13,
                  color: date != null
                      ? (isDark ? Colors.white : Colors.black87)
                      : Colors.grey,
                ),
              ),
            ),
            if (date != null)
              GestureDetector(
                onTap: onClear,
                child: Icon(Icons.clear_rounded, size: 16, color: Colors.grey),
              ),
          ],
        ),
      ),
    );
  }

  // القائمة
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
            Icon(Icons.archive_outlined, size: 80, color: Colors.grey[300]),
            const SizedBox(height: 16),
            Text('لا يوجد أرشيف', style: TextStyle(color: Colors.grey[500], fontSize: 16)),
          ],
        ),
      );
    }

    final cardColor = isDark ? const Color(0xFF1E1E2E) : Colors.white;

    return RefreshIndicator(
      onRefresh: _loadData,
      child: ListView.builder(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
        itemCount: list.length,
        itemBuilder: (context, index) {
          return _buildCard(list[index], isDark, cardColor);
        },
      ),
    );
  }

  Widget _buildCard(ClassArchiveItem item, bool isDark, Color cardColor) {
    final activityColor = _activityColor(item.activityKind);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: activityColor.withOpacity(0.2),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              // أيقونة النشاط
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: activityColor.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  item.activityKind == 'دراسة'
                      ? Icons.school_rounded
                      : Icons.emoji_events_rounded,
                  color: activityColor,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              // اسم الطفل
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.childName ?? 'بدون اسم',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: isDark ? Colors.white : const Color(0xFF1F2937),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      [
                        item.className ?? '',
                        if (item.branchName != null) item.branchName!,
                      ].where((e) => e.isNotEmpty).join(' • '),
                      style: TextStyle(fontSize: 12, color: Colors.grey[500]),
                    ),
                  ],
                ),
              ),
              // شارة النشاط
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: activityColor.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  item.activityKind ?? '—',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: activityColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          // التواريخ
          Row(
            children: [
              _dateChip('دخول', item.joinDate, const Color(0xFF10B981), isDark),
              const SizedBox(width: 8),
              _dateChip('خروج', item.leaveDate, const Color(0xFFEF4444), isDark),
            ],
          ),
          if (item.sessionName != null) ...[
            const SizedBox(height: 8),
            Text(
              'السنة: ${item.sessionName}',
              style: TextStyle(fontSize: 11, color: Colors.grey[500]),
            ),
          ],
        ],
      ),
    );
  }

  Widget _dateChip(String label, String? raw, Color color, bool isDark) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: color.withOpacity(0.08),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          children: [
            Icon(Icons.calendar_today_rounded, size: 14, color: color),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                '$label: ${_formatDate(raw)}',
                style: TextStyle(
                  fontSize: 12,
                  color: isDark ? Colors.grey[300] : Colors.grey[700],
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
