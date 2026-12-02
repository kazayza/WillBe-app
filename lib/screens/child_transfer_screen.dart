import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';
import '../providers/children_provider.dart';
import '../providers/theme_provider.dart';
import '../services/api_service.dart';

/// ═══════════════════════════════════════════════════════════════
/// 🔀 تحويل طفل إلى فرع آخر — إجراء واحد آمن:
///    إغلاق كل تسجيلات الفصول المفتوحة في الفرع الحالي، وتغيير
///    فرع الطفل، وتسكين اختياري في فصل بالفرع الجديد (دراسة).
///    المستندات المالية القديمة لا تتغير: كل مستند يحمل فرعه.
/// ═══════════════════════════════════════════════════════════════
const _indigo = Color(0xFF6366F1);
const _violet = Color(0xFF8B5CF6);

class ChildTransferScreen extends StatefulWidget {
  final int childId;
  final String childName;
  final int? currentBranchId;
  final String currentBranchName;

  const ChildTransferScreen({
    super.key,
    required this.childId,
    required this.childName,
    required this.currentBranchId,
    required this.currentBranchName,
  });

  @override
  State<ChildTransferScreen> createState() => _ChildTransferScreenState();
}

class _ChildTransferScreenState extends State<ChildTransferScreen> {
  bool _loading = true;
  List<dynamic> _branches = [];
  List<Map<String, dynamic>> _openEnrollments = [];
  int? _newBranchId;
  List<dynamic> _classes = [];
  bool _loadingClasses = false;
  int? _newClassId; // null = بدون تسكين الآن
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final provider = Provider.of<ChildrenProvider>(context, listen: false);
    await provider.fetchBranches();
    List<Map<String, dynamic>> open = [];
    try {
      final history = await ApiService.getChildClassHistory(widget.childId);
      open = history
          .where((r) => r is Map && r['LeaveDate'] == null)
          .map((r) => Map<String, dynamic>.from(r as Map))
          .toList();
    } catch (_) {}
    if (mounted) {
      setState(() {
        _branches = provider.branches;
        _openEnrollments = open;
        _loading = false;
      });
    }
  }

  Future<void> _onBranchChanged(int? branchId) async {
    setState(() {
      _newBranchId = branchId;
      _newClassId = null;
      _classes = [];
      _loadingClasses = branchId != null;
    });
    if (branchId == null) return;
    try {
      final classes = await ApiService.getClassesDashboard(branchId);
      if (mounted && _newBranchId == branchId) {
        setState(() {
          _classes = classes;
          _loadingClasses = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loadingClasses = false);
    }
  }

  String get _newBranchName {
    for (final b in _branches) {
      if (b['IDbranch'] == _newBranchId) return b['branchName']?.toString() ?? '';
    }
    return '';
  }

  String? get _newClassName {
    for (final c in _classes) {
      if (c['Class_ID'] == _newClassId) return c['ClassName']?.toString();
    }
    return null;
  }

  Future<void> _submit() async {
    if (_newBranchId == null) return;
    HapticFeedback.mediumImpact();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Row(children: [
          Icon(Icons.swap_horiz_rounded, color: _indigo),
          SizedBox(width: 8),
          Text('تأكيد التحويل', style: TextStyle(fontSize: 17)),
        ]),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('سيتم تحويل «${widget.childName}»:',
                style: const TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 10),
            Text('• من فرع: ${widget.currentBranchName}'),
            Text('• إلى فرع: $_newBranchName'),
            Text(
                '• إغلاق ${_openEnrollments.length} من التسجيلات المفتوحة في الفرع الحالي'),
            Text(_newClassId != null
                ? '• التسكين في فصل: ${_newClassName ?? ''} (دراسة)'
                : '• بدون تسكين في فصل الآن — يمكن التسكين لاحقًا من شاشات الفصول'),
            const SizedBox(height: 8),
            const Text('المستندات المالية السابقة تبقى باسم فرعها الأصلي.',
                style: TextStyle(fontSize: 12, color: Colors.grey)),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('إلغاء')),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(backgroundColor: _indigo),
            child:
                const Text('تنفيذ التحويل', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    setState(() => _submitting = true);
    try {
      final user =
          Provider.of<AuthProvider>(context, listen: false).user?.fullName;
      final res = await ApiService.transferChildBranch(
        childId: widget.childId,
        newBranchId: _newBranchId!,
        newClassId: _newClassId,
        userName: user,
      );
      if (res['success'] == false) {
        throw Exception(res['message']?.toString() ?? 'فشل تحويل الطفل');
      }
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() => _submitting = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString().replaceFirst('Exception: ', '')),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Provider.of<ThemeProvider>(context).isDark;
    final bg = isDark ? const Color(0xFF0F0F1E) : const Color(0xFFF5F7FA);
    final card = isDark ? const Color(0xFF1B1B2E) : Colors.white;
    final text = isDark ? Colors.white : const Color(0xFF1F2937);
    final sub = isDark ? Colors.white54 : Colors.black54;

    return Scaffold(
      backgroundColor: bg,
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          SliverToBoxAdapter(child: _hero()),
          if (_loading)
            const SliverFillRemaining(
                child: Center(child: CircularProgressIndicator()))
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
              sliver: SliverList.list(children: [
                _sectionCard(card, text, sub, 'الفرع الجديد',
                    Icons.store_rounded, _branchField(isDark, text)),
                const SizedBox(height: 14),
                _sectionCard(card, text, sub, 'التسجيلات الحالية',
                    Icons.school_rounded, _enrollmentsBody(sub, text)),
                const SizedBox(height: 14),
                _sectionCard(card, text, sub, 'الفصل الجديد (اختياري)',
                    Icons.meeting_room_rounded, _classField(isDark, text, sub)),
                const SizedBox(height: 10),
                Text(
                  'التسكين هنا لنشاط الدراسة فقط. أنشطة الطفل الأخرى تُغلق مع التحويل ويمكن إعادة تسكينها من شاشات الفصول في الفرع الجديد.',
                  style: TextStyle(fontSize: 12, color: sub, height: 1.5),
                ),
                const SizedBox(height: 20),
                _submitButton(),
              ]),
            ),
        ],
      ),
    );
  }

  Widget _hero() {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
            colors: [_indigo, _violet],
            begin: Alignment.topRight,
            end: Alignment.bottomLeft),
        borderRadius: BorderRadius.only(
            bottomLeft: Radius.circular(30), bottomRight: Radius.circular(30)),
      ),
      padding: const EdgeInsets.fromLTRB(20, 52, 20, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            IconButton(
              onPressed: () => Navigator.pop(context),
              icon: const Icon(Icons.arrow_back_ios_new_rounded,
                  color: Colors.white, size: 19),
            ),
            const Text('تحويل طفل بين الفروع',
                style: TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.bold)),
          ]),
          const SizedBox(height: 6),
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Text(widget.childName,
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w700)),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.white.withValues(alpha: 0.25)),
            ),
            child: Text('الفرع الحالي: ${widget.currentBranchName}',
                style: const TextStyle(color: Colors.white, fontSize: 12.5)),
          ),
        ],
      ),
    );
  }

  Widget _sectionCard(Color card, Color text, Color sub, String title,
      IconData icon, Widget child) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      decoration: BoxDecoration(
        color: card,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withValues(alpha: 0.05),
              blurRadius: 14,
              offset: const Offset(0, 6)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Icon(icon, color: _indigo, size: 19),
            const SizedBox(width: 8),
            Text(title,
                style: TextStyle(
                    fontSize: 14.5, fontWeight: FontWeight.w800, color: text)),
          ]),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }

  Widget _branchField(bool isDark, Color text) {
    final others = _branches
        .where((b) => b['IDbranch'] != widget.currentBranchId)
        .toList();
    return DropdownButtonFormField<int>(
      value: _newBranchId,
      isExpanded: true,
      decoration: _decoration(isDark, 'اختر الفرع الجديد'),
      items: others
          .map((b) => DropdownMenuItem<int>(
                value: b['IDbranch'] as int?,
                child: Text(b['branchName']?.toString() ?? ''),
              ))
          .toList(),
      onChanged: _onBranchChanged,
    );
  }

  Widget _enrollmentsBody(Color sub, Color text) {
    if (_openEnrollments.isEmpty) {
      return Text('لا توجد تسجيلات مفتوحة — الطفل غير مسكّن في أي فصل حاليًا',
          style: TextStyle(fontSize: 13, color: sub));
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('ستُغلق هذه التسجيلات عند تنفيذ التحويل:',
            style: TextStyle(fontSize: 12.5, color: sub)),
        const SizedBox(height: 8),
        ..._openEnrollments.map((r) => Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(children: [
                const Icon(Icons.check_circle_outline_rounded,
                    size: 16, color: _indigo),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    '${r['ClassName'] ?? 'فصل'} — ${r['ActivityKind'] ?? 'دراسة'}',
                    style: TextStyle(fontSize: 13.5, color: text),
                  ),
                ),
              ]),
            )),
      ],
    );
  }

  Widget _classField(bool isDark, Color text, Color sub) {
    if (_newBranchId == null) {
      return Text('اختر الفرع الجديد أولًا لعرض فصوله',
          style: TextStyle(fontSize: 13, color: sub));
    }
    if (_loadingClasses) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: 8),
          child: CircularProgressIndicator(),
        ),
      );
    }
    return DropdownButtonFormField<int?>(
      value: _newClassId,
      isExpanded: true,
      decoration: _decoration(isDark, 'الفصل الجديد'),
      items: [
        const DropdownMenuItem<int?>(
          value: null,
          child: Text('بدون تسكين الآن'),
        ),
        ..._classes.map((c) {
          final capacity = (c['Capacity'] as num?)?.toInt() ?? 0;
          final current = (c['CurrentStudentCount'] as num?)?.toInt() ?? 0;
          final remaining = capacity - current;
          return DropdownMenuItem<int?>(
            value: (c['Class_ID'] as num?)?.toInt(),
            child: Text(
              '${c['ClassName'] ?? ''}  (متبقي $remaining مكان)',
              style: TextStyle(color: remaining <= 0 ? Colors.red : null),
            ),
          );
        }),
      ],
      onChanged: (v) => setState(() => _newClassId = v),
    );
  }

  InputDecoration _decoration(bool isDark, String label) {
    return InputDecoration(
      labelText: label,
      filled: true,
      fillColor: isDark ? Colors.white10 : const Color(0xFFF9FAFB),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: isDark ? Colors.white12 : Colors.black12),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: isDark ? Colors.white12 : Colors.black12),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: _indigo, width: 1.4),
      ),
    );
  }

  Widget _submitButton() {
    final enabled = _newBranchId != null && !_submitting;
    return SizedBox(
      height: 52,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient:
              enabled ? const LinearGradient(colors: [_indigo, _violet]) : null,
          color: enabled ? null : Colors.grey.shade300,
          borderRadius: BorderRadius.circular(16),
        ),
        child: ElevatedButton.icon(
          onPressed: enabled ? _submit : null,
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.transparent,
            shadowColor: Colors.transparent,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          ),
          icon: _submitting
              ? const SizedBox(
                  width: 19,
                  height: 19,
                  child: CircularProgressIndicator(
                      strokeWidth: 2.2, color: Colors.white))
              : const Icon(Icons.swap_horiz_rounded, color: Colors.white),
          label: Text(_submitting ? 'جارٍ التحويل...' : 'تنفيذ التحويل',
              style: const TextStyle(
                  color: Colors.white,
                  fontSize: 15.5,
                  fontWeight: FontWeight.bold)),
        ),
      ),
    );
  }
}
