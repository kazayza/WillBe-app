import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/theme_provider.dart';
import '../services/api_service.dart';

/// سجل فصول طفل واحد في صورة خط زمني: كل فصل كان فيه،
/// من تاريخ إلى تاريخ، مرتب من الأحدث إلى الأقدم، مع مدة البقاء.
class ChildClassHistoryScreen extends StatefulWidget {
  final int childId;
  final String childName;

  const ChildClassHistoryScreen({
    super.key,
    required this.childId,
    required this.childName,
  });

  @override
  State<ChildClassHistoryScreen> createState() =>
      _ChildClassHistoryScreenState();
}

class _ChildClassHistoryScreenState extends State<ChildClassHistoryScreen> {
  List<dynamic> _records = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final data = await ApiService.getChildClassHistory(widget.childId);
    if (!mounted) return;
    setState(() {
      _records = data;
      _isLoading = false;
    });
  }

  String _fmtDate(dynamic raw) {
    if (raw == null) return '—';
    final d = DateTime.tryParse(raw.toString());
    if (d == null) return '—';
    return '${d.day}/${d.month}/${d.year}';
  }

  String _durationText(dynamic joinRaw, dynamic leaveRaw) {
    final join = DateTime.tryParse((joinRaw ?? '').toString());
    if (join == null) return '';
    final end = leaveRaw != null
        ? DateTime.tryParse(leaveRaw.toString())
        : DateTime.now();
    if (end == null) return '';
    final days = end.difference(join).inDays;
    if (days <= 0) return 'أقل من يوم';
    if (days < 30) return '$days يوم';
    final months = days ~/ 30;
    final rest = days % 30;
    return rest > 0 ? '$months شهر و$rest يوم' : '$months شهر';
  }

  dynamic get _currentRecord {
    for (final r in _records) {
      if (r['LeaveDate'] == null) return r;
    }
    return null;
  }

  // ==================== عنصر في الخط الزمني ====================
  Widget _buildTimelineItem(dynamic r, int index, bool isDark) {
    final bool isFirst = index == 0;
    final bool isLast = index == _records.length - 1;
    final bool isCurrent = r['LeaveDate'] == null;
    final bool isStudy = r['ActivityKind'] == 'دراسة';
    final Color lineColor = isDark ? Colors.grey[700]! : Colors.grey[300]!;
    final Color dotColor =
        isCurrent ? const Color(0xFF10B981) : Colors.grey[400]!;

    final String branchSession = [
      if ((r['BranchName'] ?? '').toString().isNotEmpty)
        r['BranchName'].toString(),
      if ((r['SessionName'] ?? '').toString().isNotEmpty)
        r['SessionName'].toString(),
    ].join(' — ');

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // عمود الخط الزمني: خط ونقطة
          SizedBox(
            width: 30,
            child: Column(
              children: [
                Container(
                  width: 2,
                  height: 16,
                  color: isFirst ? Colors.transparent : lineColor,
                ),
                Container(
                  width: 16,
                  height: 16,
                  decoration: BoxDecoration(
                    color: dotColor,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color:
                          isDark ? const Color(0xFF1A1A2E) : Colors.white,
                      width: 2,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: dotColor.withOpacity(0.35),
                        blurRadius: 6,
                        spreadRadius: 1,
                      ),
                    ],
                  ),
                  child: isCurrent
                      ? const Icon(Icons.check, size: 10, color: Colors.white)
                      : null,
                ),
                Expanded(
                  child: Container(
                    width: 2,
                    color: isLast ? Colors.transparent : lineColor,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          // بطاقة الحركة
          Expanded(
            child: Container(
              margin: const EdgeInsets.only(bottom: 14),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF252836) : Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: isCurrent
                    ? Border.all(
                        color: const Color(0xFF10B981).withOpacity(0.55),
                        width: 1.4)
                    : null,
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
                      Expanded(
                        child: Text(
                          (r['ClassName'] ?? '').toString(),
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                            color: isDark ? Colors.white : Colors.black87,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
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
                          (r['ActivityKind'] ?? 'دراسة').toString(),
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: isStudy
                                ? const Color(0xFF6366F1)
                                : const Color(0xFFF59E0B),
                          ),
                        ),
                      ),
                      if (isCurrent) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: const Color(0xFF10B981),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Text(
                            "حاليًا",
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  if (branchSession.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      branchSession,
                      style:
                          TextStyle(fontSize: 12, color: Colors.grey[500]),
                    ),
                  ],
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Icon(Icons.login_rounded,
                          size: 14, color: Colors.grey[500]),
                      const SizedBox(width: 4),
                      Text(
                        "من: ${_fmtDate(r['JoinDate'])}",
                        style:
                            TextStyle(fontSize: 12, color: Colors.grey[600]),
                      ),
                      const SizedBox(width: 14),
                      Icon(Icons.logout_rounded,
                          size: 14, color: Colors.grey[500]),
                      const SizedBox(width: 4),
                      Text(
                        isCurrent
                            ? "حتى الآن"
                            : "إلى: ${_fmtDate(r['LeaveDate'])}",
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight:
                              isCurrent ? FontWeight.bold : FontWeight.normal,
                          color: isCurrent
                              ? const Color(0xFF10B981)
                              : Colors.grey[600],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: (isDark ? Colors.white : Colors.black)
                          .withOpacity(0.05),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      "المدة: ${_durationText(r['JoinDate'], r['LeaveDate'])}",
                      style:
                          TextStyle(fontSize: 11, color: Colors.grey[600]),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Provider.of<ThemeProvider>(context).isDark;
    final current = _currentRecord;

    return Scaffold(
      backgroundColor:
          isDark ? const Color(0xFF1A1A2E) : const Color(0xFFF5F6FA),
      appBar: AppBar(
        backgroundColor: const Color(0xFF6366F1),
        foregroundColor: Colors.white,
        elevation: 0,
        title: Text(
          "سجل فصول — ${widget.childName}",
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _records.isEmpty
              ? Center(
                  child: Text(
                    "لا توجد حركات مسجلة لهذا الطفل",
                    style: TextStyle(color: Colors.grey[500], fontSize: 14),
                  ),
                )
              : ListView(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                  children: [
                    // شريط ملخص أعلى الصفحة
                    Container(
                      padding: const EdgeInsets.all(14),
                      margin: const EdgeInsets.only(bottom: 18),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFF6366F1), Color(0xFF8B5CF6)],
                        ),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.timeline_rounded,
                              color: Colors.white, size: 26),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  "إجمالي الحركات: ${_records.length}",
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 14,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  current != null
                                      ? "الفصل الحالي: ${current['ClassName'] ?? ''} (${current['ActivityKind'] ?? 'دراسة'})"
                                      : "غير مسكن حاليًا",
                                  style: TextStyle(
                                    color: Colors.white.withOpacity(0.85),
                                    fontSize: 12,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    // عناصر الخط الزمني من الأحدث إلى الأقدم
                    ...List.generate(
                      _records.length,
                      (i) => _buildTimelineItem(_records[i], i, isDark),
                    ),
                  ],
                ),
    );
  }
}
