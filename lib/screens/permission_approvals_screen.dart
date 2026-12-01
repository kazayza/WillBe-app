import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';
import '../providers/theme_provider.dart';
import '../services/checkin_service.dart';
import 'permission_request_screen.dart' show permTypeLabels;

/// ═══════════════════════════════════════════════════════════════
/// ✅ طلبات الأذونات — بلغة تصميم شاشات التطبيق (ترويسة متدرجة
///    بلون قسم الموارد البشرية وبطاقات بيضاء): اعتماد مدير الفرع
///    والأدمن أو رفضهما، مع إشعار فوري للموظف وكتابة القرار
///    في سجل المراجعة. القائمة والقرار مقيدان بفرع الطالب.
/// ═══════════════════════════════════════════════════════════════
class PermissionApprovalsScreen extends StatefulWidget {
  const PermissionApprovalsScreen({super.key});

  @override
  State<PermissionApprovalsScreen> createState() =>
      _PermissionApprovalsScreenState();
}

const _blue = Color(0xFF3B82F6);
const _blueDark = Color(0xFF1D4ED8);
const _gold = Color(0xFFF59E0B);
const _red = Color(0xFFEF4444);
const _green = Color(0xFF10B981);

class _PermissionApprovalsScreenState extends State<PermissionApprovalsScreen> {
  List<Map<String, dynamic>> _rows = [];
  bool _loading = true;
  String _filter = 'pending';
  int? _decidingId;

  @override
  void initState() {
    super.initState();
    _load();
  }

  int? get _myUserId =>
      Provider.of<AuthProvider>(context, listen: false).user?.userId;

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final rows = await CheckinService.permissions(
          status: _filter, viewerUserId: _myUserId);
      if (mounted) {
        setState(() {
          _rows = rows;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _loading = false);
        _snack(CheckinService.errorMessage(e), error: true);
      }
    }
  }

  void _snack(String msg, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg, textAlign: TextAlign.center),
        backgroundColor: error ? _red : _green,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        margin: const EdgeInsets.all(16),
      ),
    );
  }

  Future<void> _decide(Map<String, dynamic> r, String status) async {
    final id = (r['RequestID'] as num).toInt();
    final byName =
        Provider.of<AuthProvider>(context, listen: false).user?.fullName ?? '';
    setState(() => _decidingId = id);
    try {
      await CheckinService.decidePermission(id, status, byName,
          deciderUserId: _myUserId);
      _snack(status == 'approved' ? 'تم اعتماد الإذن' : 'تم رفض الإذن');
      _load();
    } catch (e) {
      _snack(CheckinService.errorMessage(e), error: true);
    } finally {
      if (mounted) setState(() => _decidingId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Provider.of<ThemeProvider>(context).isDark;
    final bg = isDark ? const Color(0xFF1A1A2E) : const Color(0xFFF5F6FA);
    final card = isDark ? const Color(0xFF252836) : Colors.white;
    final text = isDark ? Colors.white : const Color(0xFF1F2937);
    final sub = isDark ? Colors.grey[400]! : const Color(0xFF6B7280);

    return Scaffold(
      backgroundColor: bg,
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          _hero(),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
              child: Row(
                children: [
                  _filterPill('المعلقة', 'pending', isDark),
                  const SizedBox(width: 9),
                  _filterPill('الكل', 'all', isDark),
                ],
              ),
            ),
          ),
          if (_loading)
            const SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.all(50),
                child: Center(child: CircularProgressIndicator(color: _blue)),
              ),
            )
          else if (_rows.isEmpty)
            SliverToBoxAdapter(child: _emptyState(sub))
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
              sliver: SliverList(
                delegate: SliverChildBuilderDelegate(
                  (context, i) =>
                      _card(_rows[i], card: card, text: text, sub: sub),
                  childCount: _rows.length,
                ),
              ),
            ),
          const SliverToBoxAdapter(child: SizedBox(height: 24)),
        ],
      ),
    );
  }

  Widget _hero() {
    final pendingCount =
        _rows.where((r) => (r['Status'] ?? 'pending') == 'pending').length;
    final subtitle = _filter == 'pending' && !_loading
        ? (pendingCount == 0
            ? 'لا توجد طلبات بانتظار قرارك'
            : '$pendingCount طلب بانتظار قرارك')
        : 'اعتماد أذونات الموظفين أو رفضها';
    return SliverAppBar(
      expandedHeight: 150,
      floating: false,
      pinned: true,
      elevation: 0,
      backgroundColor: _blue,
      leading: IconButton(
        icon: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.2),
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Icon(Icons.arrow_back_ios_new,
              color: Colors.white, size: 18),
        ),
        onPressed: () => Navigator.pop(context),
      ),
      actions: [
        IconButton(
          icon: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.2),
              borderRadius: BorderRadius.circular(12),
            ),
            child:
                const Icon(Icons.refresh_rounded, color: Colors.white, size: 20),
          ),
          onPressed: _load,
          tooltip: 'تحديث',
        ),
        const SizedBox(width: 8),
      ],
      flexibleSpace: FlexibleSpaceBar(
        background: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [_blue, _blueDark],
            ),
          ),
          child: Stack(
            children: [
              Positioned(
                right: -50,
                top: -50,
                child: Container(
                  width: 200,
                  height: 200,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white.withOpacity(0.1),
                  ),
                ),
              ),
              Positioned(
                left: -30,
                bottom: 20,
                child: Container(
                  width: 100,
                  height: 100,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white.withOpacity(0.08),
                  ),
                ),
              ),
              PositionedDirectional(
                start: 20,
                end: 20,
                bottom: 18,
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Text('طلبات الأذونات',
                              style: TextStyle(
                                  fontSize: 24,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white)),
                          const SizedBox(height: 4),
                          Text(subtitle,
                              style: TextStyle(
                                  fontSize: 13,
                                  color: Colors.white.withOpacity(0.85))),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.2),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: const Icon(Icons.schedule_rounded,
                          color: Colors.white, size: 30),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _filterPill(String label, String value, bool isDark) {
    final selected = _filter == value;
    return GestureDetector(
      onTap: () {
        if (_filter == value) return;
        setState(() => _filter = value);
        _load();
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 9),
        decoration: BoxDecoration(
          gradient: selected
              ? const LinearGradient(colors: [_blue, _blueDark])
              : null,
          color: selected ? null : (isDark ? const Color(0xFF252836) : Colors.white),
          borderRadius: BorderRadius.circular(999),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: _blue.withOpacity(0.35),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ]
              : null,
          border: selected
              ? null
              : Border.all(
                  color: isDark ? Colors.white12 : const Color(0xFFE5E7EB)),
        ),
        child: Text(label,
            style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.bold,
                color: selected
                    ? Colors.white
                    : (isDark ? Colors.white70 : const Color(0xFF33415E)))),
      ),
    );
  }

  Widget _emptyState(Color sub) {
    return Padding(
      padding: const EdgeInsets.all(40),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              color: _green.withOpacity(0.09),
              shape: BoxShape.circle,
            ),
            child: Icon(Icons.check_circle_outline_rounded,
                size: 44, color: _green.withOpacity(0.65)),
          ),
          const SizedBox(height: 14),
          Text(
            _filter == 'pending'
                ? 'لا توجد طلبات معلقة — كل شيء تم البت فيه'
                : 'لا توجد طلبات',
            style: TextStyle(fontSize: 13.5, color: sub),
          ),
        ],
      ),
    );
  }

  Widget _card(Map<String, dynamic> r,
      {required Color card, required Color text, required Color sub}) {
    final status = (r['Status'] ?? 'pending').toString();
    final pending = status == 'pending';
    final (label, color) = switch (status) {
      'approved' => ('معتمد', _green),
      'rejected' => ('مرفوض', _red),
      _ => ('قيد الانتظار', _gold),
    };
    final times = [
      if (r['FromTime'] != null) 'من ${r['FromTime']}',
      if (r['ToTime'] != null) 'إلى ${r['ToTime']}',
    ].join(' • ');
    final busy = _decidingId == (r['RequestID'] as num).toInt();
    final name = (r['empName'] ?? '').toString();
    final initial = name.isNotEmpty ? name.characters.first : '؟';
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: card,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: _blue.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Center(
                  child: Text(initial,
                      style: const TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.bold,
                          color: _blue)),
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(name,
                        style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.bold,
                            color: text)),
                    const SizedBox(height: 2),
                    Text(
                      (r['branchName'] ?? '').toString(),
                      style: TextStyle(fontSize: 11.5, color: sub),
                    ),
                  ],
                ),
              ),
              _pill(label, color),
            ],
          ),
          const SizedBox(height: 11),
          Wrap(
            spacing: 7,
            runSpacing: 7,
            children: [
              _pill(permTypeLabels[r['PermType']] ?? 'إذن', _blue),
              _metaChip(
                  Icons.event_rounded, (r['RequestDate'] ?? '').toString(), sub),
              if (times.isNotEmpty)
                _metaChip(Icons.access_time_rounded, times, sub),
            ],
          ),
          const SizedBox(height: 11),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(11),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF1E1E2E) : Colors.grey[50],
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.notes_rounded, size: 16, color: sub),
                const SizedBox(width: 8),
                Expanded(
                  child: Text('${r['Reason']}',
                      style: TextStyle(fontSize: 12.5, color: text)),
                ),
              ],
            ),
          ),
          if (!pending && (r['DecidedBy'] ?? '').toString().isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 9),
              child: Text('قرار بواسطة: ${r['DecidedBy']}',
                  style: TextStyle(fontSize: 11.5, color: sub)),
            ),
          if (pending) ...[
            const SizedBox(height: 13),
            Row(
              children: [
                Expanded(
                  child: Container(
                    height: 46,
                    decoration: BoxDecoration(
                      gradient:
                          const LinearGradient(colors: [_green, Color(0xFF059669)]),
                      borderRadius: BorderRadius.circular(12),
                      boxShadow: [
                        BoxShadow(
                          color: _green.withOpacity(0.3),
                          blurRadius: 9,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Material(
                      type: MaterialType.transparency,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: busy ? null : () => _decide(r, 'approved'),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            if (busy)
                              const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                    strokeWidth: 2, color: Colors.white),
                              )
                            else
                              const Icon(Icons.check_rounded,
                                  size: 19, color: Colors.white),
                            const SizedBox(width: 7),
                            const Text('اعتماد',
                                style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.white)),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: SizedBox(
                    height: 46,
                    child: OutlinedButton.icon(
                      onPressed: busy ? null : () => _decide(r, 'rejected'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: _red,
                        backgroundColor: _red.withOpacity(0.06),
                        side: BorderSide(color: _red.withOpacity(0.45)),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                      icon: const Icon(Icons.close_rounded, size: 18),
                      label: const Text('رفض',
                          style: TextStyle(
                              fontSize: 14, fontWeight: FontWeight.bold)),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _pill(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(label,
          style: TextStyle(
              fontSize: 11, fontWeight: FontWeight.bold, color: color)),
    );
  }

  Widget _metaChip(IconData icon, String label, Color sub) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: sub.withOpacity(0.09),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: sub),
          const SizedBox(width: 5),
          Text(label, style: TextStyle(fontSize: 11.5, color: sub)),
        ],
      ),
    );
  }
}
