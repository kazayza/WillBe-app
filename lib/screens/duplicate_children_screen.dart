import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../providers/theme_provider.dart';
import '../services/api_service.dart';
import 'child_form_screen.dart';

/// ═══════════════════════════════════════════════════════════════
/// 👥 الأسماء المكررة — أطفال مسجلون أكثر من مرة، مجمّعين
///    بالرقم القومي أو بنص الاسم. تُفتح من «أطفال محتاجين مراجعة»،
///    والضغط على أي طفل يفتح بياناته للتعديل والتنظيف.
/// ═══════════════════════════════════════════════════════════════
const _indigo = Color(0xFF6366F1);
const _violet = Color(0xFF8B5CF6);

class DuplicateChildrenScreen extends StatefulWidget {
  const DuplicateChildrenScreen({super.key});

  @override
  State<DuplicateChildrenScreen> createState() =>
      _DuplicateChildrenScreenState();
}

class _DuplicateChildrenScreenState extends State<DuplicateChildrenScreen> {
  bool _loading = true;
  String? _error;
  List<Map<String, dynamic>> _groups = [];
  String _filter = 'all'; // all | nationalId | name
  final _dateFmt = DateFormat('dd/MM/yyyy', 'ar_EG');

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await ApiService.getDuplicateChildren();
      final groups = ((res['groups'] as List?) ?? [])
          .map((g) => Map<String, dynamic>.from(g as Map))
          .toList();
      if (mounted) {
        setState(() {
          _groups = groups;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString().replaceFirst('Exception: ', '');
          _loading = false;
        });
      }
    }
  }

  List<Map<String, dynamic>> get _visible => _filter == 'all'
      ? _groups
      : _groups.where((g) => g['type'] == _filter).toList();

  int get _childrenCount => _groups.fold<int>(
      0, (t, g) => t + ((g['children'] as List?)?.length ?? 0));

  Future<void> _openChild(int childId) async {
    HapticFeedback.lightImpact();
    final result = await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => ChildFormScreen(childId: childId)),
    );
    if (result == true) _load();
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
          SliverToBoxAdapter(child: _hero(isDark)),
          if (_loading)
            const SliverFillRemaining(
                child: Center(child: CircularProgressIndicator()))
          else if (_error != null)
            SliverFillRemaining(
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.cloud_off_rounded, size: 46, color: sub),
                    const SizedBox(height: 10),
                    Text(_error!, style: TextStyle(color: sub)),
                    const SizedBox(height: 12),
                    ElevatedButton(
                        onPressed: _load, child: const Text('إعادة المحاولة')),
                  ],
                ),
              ),
            )
          else if (_visible.isEmpty)
            SliverFillRemaining(
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.check_circle_rounded,
                        size: 54, color: Color(0xFF10B981)),
                    const SizedBox(height: 12),
                    Text('لا توجد أسماء مكررة',
                        style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: text)),
                    const SizedBox(height: 4),
                    Text('كل طفل مسجل مرة واحدة فقط — البيانات نظيفة',
                        style: TextStyle(fontSize: 12.5, color: sub)),
                  ],
                ),
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
              sliver: SliverList.list(
                children: [
                  _filterChips(card, text, sub, isDark),
                  const SizedBox(height: 12),
                  ..._visible.map((g) => _groupCard(g, card, text, sub)),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _hero(bool isDark) {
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
            const Text('الأسماء المكررة',
                style: TextStyle(
                    color: Colors.white,
                    fontSize: 21,
                    fontWeight: FontWeight.bold)),
            const Spacer(),
            IconButton(
              onPressed: _load,
              icon: const Icon(Icons.refresh_rounded, color: Colors.white),
              tooltip: 'تحديث',
            ),
          ]),
          const Padding(
            padding: EdgeInsets.only(right: 12),
            child: Text('أطفال مسجلون أكثر من مرة — بالرقم القومي أو بالاسم',
                style: TextStyle(color: Colors.white70, fontSize: 12.5)),
          ),
          const SizedBox(height: 14),
          Row(children: [
            _glassStat('مجموعة مكررة', '${_groups.length}'),
            const SizedBox(width: 10),
            _glassStat('طفل داخل التكرار', '$_childrenCount'),
            const SizedBox(width: 10),
            _glassStat('بالرقم القومي',
                '${_groups.where((g) => g['type'] == 'nationalId').length}'),
          ]),
        ],
      ),
    );
  }

  Widget _glassStat(String label, String value) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.16),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Colors.white.withValues(alpha: 0.25)),
        ),
        child: Column(
          children: [
            Text(value,
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 17,
                    fontWeight: FontWeight.bold)),
            Text(label,
                style: const TextStyle(color: Colors.white70, fontSize: 10.5),
                textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }

  Widget _filterChips(Color card, Color text, Color sub, bool isDark) {
    Widget chip(String value, String label, IconData icon) {
      final selected = _filter == value;
      return ChoiceChip(
        label: Text(label),
        avatar: Icon(icon, size: 16, color: selected ? Colors.white : _indigo),
        selected: selected,
        onSelected: (_) => setState(() => _filter = value),
        selectedColor: _indigo,
        labelStyle: TextStyle(
            color: selected ? Colors.white : text,
            fontWeight: FontWeight.bold,
            fontSize: 12.5),
        backgroundColor: card,
        side: BorderSide(color: isDark ? Colors.white12 : Colors.black12),
      );
    }

    return Wrap(
      spacing: 8,
      children: [
        chip('all', 'الكل', Icons.list_rounded),
        chip('nationalId', 'بالرقم القومي', Icons.badge_outlined),
        chip('name', 'بالاسم', Icons.person_outline_rounded),
      ],
    );
  }

  Widget _groupCard(
      Map<String, dynamic> g, Color card, Color text, Color sub) {
    final byId = g['type'] == 'nationalId';
    final children =
        ((g['children'] as List?) ?? []).map((c) => Map<String, dynamic>.from(c as Map)).toList();
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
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
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
            child: Row(children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: _indigo.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(byId ? Icons.badge_outlined : Icons.person_outline_rounded,
                    color: _indigo, size: 19),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  byId ? 'الرقم القومي: ${g['key']}' : 'الاسم: ${g['key']}',
                  style: TextStyle(
                      fontSize: 13.5, fontWeight: FontWeight.w800, color: text),
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFFEF4444).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text('مكرر ×${children.length}',
                    style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFFDC2626))),
              ),
            ]),
          ),
          const Divider(height: 1, indent: 16, endIndent: 16),
          ...children.map((c) => _childRow(c, text, sub)),
          const SizedBox(height: 6),
        ],
      ),
    );
  }

  Widget _childRow(Map<String, dynamic> c, Color text, Color sub) {
    final name = c['FullNameArabic']?.toString() ?? '';
    final branch = c['branchName']?.toString() ?? 'فرع ${c['Branch'] ?? '—'}';
    final by = c['userAdd']?.toString();
    final date = c['Addtime'] != null
        ? DateTime.tryParse(c['Addtime'].toString())
        : null;
    final id = (c['ID_Child'] as num?)?.toInt();
    return InkWell(
      onTap: id == null ? null : () => _openChild(id),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CircleAvatar(
              radius: 19,
              backgroundColor: _indigo.withValues(alpha: 0.14),
              child: Text(
                name.isNotEmpty ? name.trim()[0] : '؟',
                style: const TextStyle(
                    color: _indigo, fontWeight: FontWeight.bold, fontSize: 16),
              ),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(name,
                      style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: text)),
                  const SizedBox(height: 5),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      _metaChip(Icons.warehouse_rounded, branch),
                      if (by != null && by.isNotEmpty)
                        _metaChip(Icons.person_add_alt_rounded, 'سجّله: $by'),
                      if (date != null)
                        _metaChip(Icons.calendar_month_rounded,
                            'بتاريخ ${_dateFmt.format(date)}'),
                    ],
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_left_rounded, color: Colors.grey, size: 20),
          ],
        ),
      ),
    );
  }

  Widget _metaChip(IconData icon, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
      decoration: BoxDecoration(
        color: _indigo.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12.5, color: _indigo),
          const SizedBox(width: 4),
          Text(label,
              style: const TextStyle(
                  fontSize: 11, color: _indigo, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}
