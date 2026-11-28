import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/classes_provider.dart';
import '../providers/auth_provider.dart';
import '../providers/theme_provider.dart';
import '../services/api_service.dart';
import 'child_class_history_screen.dart';

/// بحث الأطفال داخل الفرع بالاسم (عربي أو إنجليزي) أو برقم الهاتف،
/// مع عرض أماكن التسكين الحالية لكل نشاط، وتسكين ونقل سريعين من النتيجة.
class ChildClassSearchScreen extends StatefulWidget {
  final int branchId;

  const ChildClassSearchScreen({super.key, required this.branchId});

  @override
  State<ChildClassSearchScreen> createState() => _ChildClassSearchScreenState();
}

class _ChildClassSearchScreenState extends State<ChildClassSearchScreen> {
  final TextEditingController _searchController = TextEditingController();
  Timer? _debounce;
  List<dynamic> _results = [];
  List<String> _activities = ['دراسة'];
  bool _isSearching = false;
  bool _searched = false;

  @override
  void initState() {
    super.initState();
    ApiService.getClassActivities().then((list) {
      if (!mounted || list.isEmpty) return;
      setState(() {
        _activities = list
            .map<String>((a) => (a['activityName'] ?? '').toString())
            .where((n) => n.isNotEmpty)
            .toList();
        if (_activities.isEmpty) _activities = ['دراسة'];
      });
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _onQueryChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 450), _runSearch);
  }

  Future<void> _runSearch() async {
    final q = _searchController.text.trim();
    if (q.length < 2) {
      setState(() {
        _results = [];
        _searched = false;
      });
      return;
    }
    setState(() => _isSearching = true);
    final results = await ApiService.searchClassChildren(widget.branchId, q);
    if (!mounted) return;
    setState(() {
      _results = results;
      _isSearching = false;
      _searched = true;
    });
  }

  void _showSnackBar(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? Colors.red : const Color(0xFF10B981),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        margin: const EdgeInsets.all(16),
      ),
    );
  }

  String _currentUser() {
    return Provider.of<AuthProvider>(context, listen: false).user?.fullName ??
        'System';
  }

  // ==================== اختيار فصل مع بحث ====================
  // حقل بشكل القائمة المنسدلة المعتاد، وعند الضغط عليه تفتح قائمة
  // فيها بحث باسم الفصل حتى يسهل الوصول لأي فصل مهما كثرت الفصول.
  // الحوار مستقل يدير وحدة تحكم البحث بنفسه من الإنشاء حتى الإغلاق.
  Future<dynamic> _pickClass({
    required List<dynamic> classes,
    required String title,
  }) {
    return showDialog<dynamic>(
      context: context,
      builder: (_) => _ClassPickerDialog(classes: classes, title: title),
    );
  }

  // حقل الفصل بشكل القائمة المنسدلة، يفتح منتقي البحث عند الضغط
  Widget _classField({
    required String? selectedClassName,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      child: InputDecorator(
        decoration: const InputDecoration(
          labelText: "الفصل",
          prefixIcon: Icon(Icons.meeting_room_rounded, size: 20),
          suffixIcon: Icon(Icons.arrow_drop_down),
        ),
        child: Text(
          selectedClassName ?? "اختر الفصل",
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: selectedClassName == null ? Colors.grey[600] : null,
          ),
        ),
      ),
    );
  }

  // ==================== تسكين سريع ====================
  void _showQuickAssignDialog(dynamic child) {
    final classesProvider =
        Provider.of<ClassesProvider>(context, listen: false);
    String selectedActivity = 'دراسة';
    int? selectedClassId;
    String? selectedClassName;
    bool isSaving = false;

    showDialog(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (_, setState) {
          return AlertDialog(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            title: Text(
              "تسكين سريع — ${child['FullNameArabic'] ?? ''}",
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: selectedActivity,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: "نوع النشاط",
                    prefixIcon: Icon(Icons.category_outlined, size: 20),
                  ),
                  items: _activities
                      .map((a) => DropdownMenuItem(
                            value: a,
                            child: Text(a, overflow: TextOverflow.ellipsis),
                          ))
                      .toList(),
                  onChanged: (v) =>
                      setState(() => selectedActivity = v ?? 'دراسة'),
                ),
                const SizedBox(height: 14),
                _classField(
                  selectedClassName: selectedClassName,
                  onTap: () async {
                    final picked = await _pickClass(
                      classes: classesProvider.classes,
                      title: "اختر الفصل",
                    );
                    if (picked != null) {
                      setState(() {
                        selectedClassId = picked['Class_ID'] as int;
                        selectedClassName =
                            (picked['ClassName'] ?? '').toString();
                      });
                    }
                  },
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed:
                    isSaving ? null : () => Navigator.pop(dialogContext),
                child: const Text("إلغاء"),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF6366F1),
                  foregroundColor: Colors.white,
                ),
                onPressed: (selectedClassId == null || isSaving)
                    ? null
                    : () async {
                        setState(() => isSaving = true);
                        try {
                          await classesProvider.assignStudent(
                            childId: child['ID_Child'],
                            classId: selectedClassId!,
                            branchId: widget.branchId,
                            activityKind: selectedActivity,
                            userAdd: _currentUser(),
                          );
                          if (dialogContext.mounted) {
                            Navigator.pop(dialogContext);
                          }
                          _showSnackBar("تم التسكين بنجاح");
                          _runSearch();
                        } catch (e) {
                          setState(() => isSaving = false);
                          _showSnackBar(
                            e.toString().replaceAll('Exception: ', ''),
                            isError: true,
                          );
                        }
                      },
                child: const Text("تسكين"),
              ),
            ],
          );
        },
      ),
    );
  }

  // ==================== نقل سريع ====================
  void _showQuickTransferDialog(dynamic child, dynamic placement) {
    final classesProvider =
        Provider.of<ClassesProvider>(context, listen: false);
    final int fromClassId = placement['classId'] as int;
    final String activity = (placement['activityKind'] ?? 'دراسة').toString();
    int? selectedClassId;
    String? selectedClassName;
    bool isSaving = false;

    final targetClasses = classesProvider.classes
        .where((c) => c['Class_ID'] != fromClassId)
        .toList();

    showDialog(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (_, setState) {
          return AlertDialog(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            title: Text(
              "نقل سريع — ${child['FullNameArabic'] ?? ''}",
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  "النشاط: $activity — من فصل: ${placement['className'] ?? ''}",
                  style: TextStyle(fontSize: 13, color: Colors.grey[600]),
                ),
                const SizedBox(height: 14),
                _classField(
                  selectedClassName: selectedClassName,
                  onTap: () async {
                    final picked = await _pickClass(
                      classes: targetClasses,
                      title: "النقل إلى فصل",
                    );
                    if (picked != null) {
                      setState(() {
                        selectedClassId = picked['Class_ID'] as int;
                        selectedClassName =
                            (picked['ClassName'] ?? '').toString();
                      });
                    }
                  },
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed:
                    isSaving ? null : () => Navigator.pop(dialogContext),
                child: const Text("إلغاء"),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF6366F1),
                  foregroundColor: Colors.white,
                ),
                onPressed: (selectedClassId == null || isSaving)
                    ? null
                    : () async {
                        setState(() => isSaving = true);
                        try {
                          await classesProvider.transferStudent(
                            childId: child['ID_Child'],
                            fromClassId: fromClassId,
                            toClassId: selectedClassId!,
                            branchId: widget.branchId,
                            activityKind: activity,
                            userAdd: _currentUser(),
                          );
                          if (dialogContext.mounted) {
                            Navigator.pop(dialogContext);
                          }
                          _showSnackBar("تم النقل بنجاح");
                          _runSearch();
                        } catch (e) {
                          setState(() => isSaving = false);
                          _showSnackBar(
                            e.toString().replaceAll('Exception: ', ''),
                            isError: true,
                          );
                        }
                      },
                child: const Text("نقل"),
              ),
            ],
          );
        },
      ),
    );
  }

  // ==================== بطاقة نتيجة ====================
  Widget _buildResultCard(dynamic child, bool isDark) {
    final List<dynamic> placements = child['placements'] ?? [];
    final String? phone = (child['FatherMobile1'] ?? child['MotherMobile1'])
        ?.toString();

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF252836) : Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 8,
              offset: const Offset(0, 2)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const CircleAvatar(
                radius: 20,
                backgroundColor: Color(0xFF6366F1),
                child: Icon(Icons.person, color: Colors.white, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      child['FullNameArabic'] ?? '',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: isDark ? Colors.white : Colors.black87,
                      ),
                    ),
                    if ((child['FullNameEnglish'] ?? '').toString().isNotEmpty)
                      Text(
                        child['FullNameEnglish'].toString(),
                        style: TextStyle(fontSize: 12, color: Colors.grey[500]),
                      ),
                  ],
                ),
              ),
              if (child['Age'] != null)
                Text(
                  "${child['Age']} سنة",
                  style: TextStyle(fontSize: 12, color: Colors.grey[500]),
                ),
            ],
          ),
          if (phone != null && phone.isNotEmpty) ...[
            const SizedBox(height: 6),
            Row(
              children: [
                Icon(Icons.phone_rounded, size: 14, color: Colors.grey[500]),
                const SizedBox(width: 6),
                Text(phone,
                    style: TextStyle(fontSize: 12, color: Colors.grey[600])),
              ],
            ),
          ],
          const SizedBox(height: 10),
          if (placements.isEmpty)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: const Color(0xFFF59E0B).withOpacity(0.12),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Text(
                "غير مسكن حاليًا",
                style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFFF59E0B)),
              ),
            )
          else
            ...placements.map((p) {
              final bool isStudy = p['activityKind'] == 'دراسة';
              return Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: (isStudy
                                ? const Color(0xFF6366F1)
                                : const Color(0xFFF59E0B))
                            .withOpacity(0.12),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        (p['activityKind'] ?? 'دراسة').toString(),
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: isStudy
                              ? const Color(0xFF6366F1)
                              : const Color(0xFFF59E0B),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        (p['className'] ?? '').toString(),
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: isDark ? Colors.grey[200] : Colors.black87,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: () => _showQuickTransferDialog(child, p),
                      child: const Text("نقل"),
                    ),
                  ],
                ),
              );
            }),
          const SizedBox(height: 6),
          Row(
            children: [
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFF6366F1),
                  side: const BorderSide(color: Color(0xFF6366F1)),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => ChildClassHistoryScreen(
                      childId: child['ID_Child'],
                      childName: (child['FullNameArabic'] ?? '').toString(),
                    ),
                  ),
                ),
                icon: const Icon(Icons.history_rounded, size: 18),
                label: const Text("فصول الطفل"),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF6366F1),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                  onPressed: () => _showQuickAssignDialog(child),
                  icon: const Icon(Icons.person_add_alt_1_rounded, size: 18),
                  label: const Text("تسكين سريع"),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Provider.of<ThemeProvider>(context).isDark;

    return Scaffold(
      backgroundColor:
          isDark ? const Color(0xFF1A1A2E) : const Color(0xFFF5F6FA),
      appBar: AppBar(
        backgroundColor: const Color(0xFF6366F1),
        foregroundColor: Colors.white,
        elevation: 0,
        title: const Text(
          "بحث عن طفل",
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
              controller: _searchController,
              autofocus: true,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: "اكتب اسم الطفل عربي أو إنجليزي، أو رقم الهاتف...",
                prefixIcon:
                    const Icon(Icons.search_rounded, color: Color(0xFF6366F1)),
                suffixIcon: _isSearching
                    ? const Padding(
                        padding: EdgeInsets.all(12),
                        child: SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      )
                    : null,
                filled: true,
                fillColor: isDark ? const Color(0xFF252836) : Colors.white,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide.none,
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide:
                      const BorderSide(color: Color(0xFF6366F1), width: 2),
                ),
              ),
              onChanged: _onQueryChanged,
              onSubmitted: (_) => _runSearch(),
            ),
          ),
          Expanded(
            child: !_searched
                ? Center(
                    child: Text(
                      "اكتب حرفين على الأقل لبدء البحث",
                      style: TextStyle(color: Colors.grey[500], fontSize: 14),
                    ),
                  )
                : _results.isEmpty
                    ? Center(
                        child: Text(
                          "لا توجد نتائج مطابقة",
                          style:
                              TextStyle(color: Colors.grey[500], fontSize: 14),
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                        itemCount: _results.length,
                        itemBuilder: (_, index) =>
                            _buildResultCard(_results[index], isDark),
                      ),
          ),
        ],
      ),
    );
  }
}

/// حوار اختيار فصل مع بحث فوري باسم الفصل.
/// يدير وحدة تحكم حقل البحث بنفسه: تُنشأ مع الحوار وتُدمر بعد إغلاقه تمامًا.
class _ClassPickerDialog extends StatefulWidget {
  final List<dynamic> classes;
  final String title;

  const _ClassPickerDialog({required this.classes, required this.title});

  @override
  State<_ClassPickerDialog> createState() => _ClassPickerDialogState();
}

class _ClassPickerDialogState extends State<_ClassPickerDialog> {
  final TextEditingController _queryController = TextEditingController();
  late List<dynamic> _filtered;

  @override
  void initState() {
    super.initState();
    _filtered = List.of(widget.classes);
  }

  @override
  void dispose() {
    _queryController.dispose();
    super.dispose();
  }

  void _onQueryChanged(String v) {
    final q = v.trim();
    setState(() {
      _filtered = q.isEmpty
          ? List.of(widget.classes)
          : widget.classes
              .where((c) => (c['ClassName'] ?? '').toString().contains(q))
              .toList();
    });
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Text(widget.title),
      content: SizedBox(
        width: double.maxFinite,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _queryController,
              autofocus: true,
              decoration: InputDecoration(
                hintText: "ابحث باسم الفصل...",
                prefixIcon: const Icon(Icons.search_rounded, size: 20),
                isDense: true,
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12)),
              ),
              onChanged: _onQueryChanged,
            ),
            const SizedBox(height: 10),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 300),
              child: _filtered.isEmpty
                  ? const Padding(
                      padding: EdgeInsets.all(16),
                      child: Text(
                        "لا توجد فصول مطابقة",
                        style: TextStyle(color: Colors.grey),
                      ),
                    )
                  : ListView.builder(
                      shrinkWrap: true,
                      itemCount: _filtered.length,
                      itemBuilder: (_, i) {
                        final cls = _filtered[i];
                        final int capacity = cls['Capacity'] ?? 0;
                        final int current = cls['CurrentStudentCount'] ?? 0;
                        final bool full = current >= capacity;
                        return ListTile(
                          dense: true,
                          enabled: !full,
                          title: Text(
                            (cls['ClassName'] ?? '').toString(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          trailing: Text(
                            full ? "ممتلئ" : "متبقي ${capacity - current}",
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color:
                                  full ? Colors.red : const Color(0xFF10B981),
                            ),
                          ),
                          onTap: () => Navigator.pop(context, cls),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text("إلغاء"),
        ),
      ],
    );
  }
}
