import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';
import '../providers/theme_provider.dart';
import '../services/api_service.dart';
import '../services/profile_service.dart';
import 'login_screen.dart';
import '../widgets/attachments_section.dart';
import 'my_attendance_screen.dart';
import 'my_payslips_screen.dart';

/// ═══════════════════════════════════════════════════════════════
/// 👤 ملفي — شاشة الموظف الخاصة به وحده، ببنية التصميم الأول:
///    هوية بصورة كبيرة وبيانات أساسية، بطاقات رصيد إجازات
///    «مستخدم من الكلي»، خط نشاط أخير، ثم التفاصيل الكاملة:
///    حضور الشهر، وآخر مرتب ببنوده، والسلف. البيانات من الخادم
///    برقم الموظف المرتبط بحسابه فقط.
/// ═══════════════════════════════════════════════════════════════
class MyProfileScreen extends StatefulWidget {
  final int empId;

  const MyProfileScreen({super.key, required this.empId});

  @override
  State<MyProfileScreen> createState() => _MyProfileScreenState();
}

const _blue = Color(0xFF3B82F6);
const _blueDark = Color(0xFF1D4ED8);
const _gold = Color(0xFFF59E0B);
const _red = Color(0xFFEF4444);
const _green = Color(0xFF10B981);
const _purple = Color(0xFF8B5CF6);
const _teal = Color(0xFF14B8A6);
const _gray = Color(0xFF6B7280);

const _tileColors = [_blue, _gold, _green, _purple, _teal];

String _fmtNum(num v) {
  final neg = v < 0;
  var s = v.abs().round().toString();
  final buf = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) buf.write(',');
    buf.write(s[i]);
  }
  return '${neg ? '-' : ''}$buf';
}

const _weekdays = [
  'الاثنين',
  'الثلاثاء',
  'الأربعاء',
  'الخميس',
  'الجمعة',
  'السبت',
  'الأحد'
];
const _monthNames = [
  'يناير',
  'فبراير',
  'مارس',
  'أبريل',
  'مايو',
  'يونيو',
  'يوليو',
  'أغسطس',
  'سبتمبر',
  'أكتوبر',
  'نوفمبر',
  'ديسمبر'
];

class _MyProfileScreenState extends State<MyProfileScreen> {
  Map<String, dynamic>? _data;
  bool _loading = true;
  String? _error;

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
      final d = await ProfileService.myProfile(widget.empId);
      if (mounted) {
        setState(() {
          _data = d;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = ProfileService.errorMessage(e);
          _loading = false;
        });
      }
    }
  }

  String _serviceText(String? hireDate) {
    if (hireDate == null || hireDate.isEmpty) return '';
    final h = DateTime.tryParse(hireDate);
    if (h == null) return '';
    final now = DateTime.now();
    var months = (now.year - h.year) * 12 + (now.month - h.month);
    if (now.day < h.day) months--;
    if (months < 0) months = 0;
    final years = months ~/ 12;
    final rest = months % 12;
    if (years > 0 && rest > 0) return '$years سنة و$rest شهر';
    if (years > 0) return '$years سنة';
    return '$rest شهر';
  }

  String _hireText(String? hireDate) {
    final h = hireDate == null ? null : DateTime.tryParse(hireDate);
    if (h == null) return '—';
    return '${h.day} ${_monthNames[h.month - 1]} ${h.year}';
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
      appBar: (_loading || _error != null)
          ? AppBar(
              backgroundColor: Colors.transparent,
        elevation: 0,
        foregroundColor: text,
        title: Text('ملفي',
            style: TextStyle(
                fontSize: 16, fontWeight: FontWeight.bold, color: text)),
        centerTitle: true,
              actions: [
                IconButton(
                  onPressed: _load,
                  icon: const Icon(Icons.refresh_rounded, size: 21),
                  tooltip: 'تحديث',
                ),
              ],
            )
          : null,
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: _blue))
          : _error != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(32),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(_error!,
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 13.5, color: sub)),
                        const SizedBox(height: 12),
                        OutlinedButton(
                          onPressed: _load,
                          child: const Text('إعادة المحاولة'),
                        ),
                      ],
                    ),
                  ),
                )
              : ListView(
                  padding: EdgeInsets.zero,
                  children: [
                    _hero(text: text, sub: sub),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
                      child: Column(
                        children: [
                          _infoCard(card: card, text: text, sub: sub),
                          const SizedBox(height: 13),
                          _balancesCard(card: card, text: text, sub: sub),
                          const SizedBox(height: 13),
                          _activityCard(card: card, text: text, sub: sub),
                          const SizedBox(height: 13),
                          _attendanceCard(
                              card: card, text: text, sub: sub, isDark: isDark),
                          const SizedBox(height: 13),
                          _payslipCard(card: card, text: text, sub: sub),
                          const SizedBox(height: 13),
                          _loansCard(card: card, text: text, sub: sub),
                          const SizedBox(height: 13),
                          _dangerCard(card: card, text: text, sub: sub),
                        ],
                      ),
                    ),
                  ],
                ),
    );
  }

  // ── الترويسة: مثل شاشة البصمة — متدرجة بالصورة والاسم ──────
  Widget _hero({required Color text, required Color sub}) {
    final emp = _data?['employee'] as Map?;
    final name = (emp?['empName'] ?? '').toString();
    final job = (emp?['job'] ?? '').toString();
    final branch = (emp?['branchName'] ?? '').toString();
    final initial = name.isNotEmpty ? name.characters.first : '؟';

    final att = _data?['attendance'] as Map?;
    final recent = ((att?['recent'] as List?) ?? [])
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
    final todayEntry = recent.isNotEmpty ? recent.first : null;
    String? pillText;
    Color dotColor = _gray;
    if (todayEntry != null) {
      switch (todayEntry['kind']) {
        case 'present':
          pillText = 'سجلت حضور اليوم ${todayEntry['checkIn'] ?? ''}';
          dotColor = _green;
        case 'leave':
          pillText = 'في إجازة اليوم — ${todayEntry['leaveType'] ?? ''}';
          dotColor = _blue;
        case 'off':
          pillText = 'اليوم راحة أسبوعية أو عطلة';
          dotColor = _gray;
        default:
          pillText = 'لم تسجل حضور اليوم بعد';
          dotColor = _gold;
      }
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(18, 8, 18, 22),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [_blue, _blueDark],
        ),
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(30)),
      ),
      child: SafeArea(
        bottom: false,
        child: Stack(
          children: [
            Positioned(
              right: -46,
              top: -40,
              child: Container(
                width: 170,
                height: 170,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withOpacity(0.08),
                ),
              ),
            ),
            Column(
              children: [
                Row(
                  children: [
                    _frosted(
                      icon: Icons.arrow_back_ios_new,
                      onTap: () => Navigator.pop(context),
                    ),
                    const Expanded(
                      child: Center(
                        child: Text('ملفي',
                            style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.bold,
                                color: Colors.white70)),
                      ),
                    ),
                    _frosted(icon: Icons.refresh_rounded, onTap: _load),
                  ],
                ),
                const SizedBox(height: 14),
                OwnerPhoto(
                  ownerType: 'employee',
                  ownerId: widget.empId,
                  size: 96,
                  fallback: Container(
                    width: 96,
                    height: 96,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white.withOpacity(0.22),
                      border: Border.all(color: Colors.white, width: 3),
                    ),
                    child: Center(
                      child: Text(initial,
                          style: const TextStyle(
                              fontSize: 38,
                              fontWeight: FontWeight.bold,
                              color: Colors.white)),
                    ),
                  ),
                ),
                const SizedBox(height: 11),
                Text(name.isEmpty ? '…' : name,
                    style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: Colors.white)),
                const SizedBox(height: 3),
                Text(
                  [
                    if (job.isNotEmpty) job,
                    if (branch.isNotEmpty) branch,
                    'كود ${widget.empId}',
                  ].join(' • '),
                  style: const TextStyle(fontSize: 12, color: Colors.white70),
                ),
                if (pillText != null) ...[
                  const SizedBox(height: 11),
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.18),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: dotColor,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(pillText,
                            style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.bold,
                                color: Colors.white)),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _frosted({required IconData icon, required VoidCallback onTap}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.2),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(icon, color: Colors.white, size: 18),
      ),
    );
  }

  // ── البيانات الأساسية ───────────────────────────────────────
  Widget _infoCard(
      {required Color card, required Color text, required Color sub}) {
    final emp = _data?['employee'] as Map?;
    final hire = emp?['hireDate']?.toString();
    final service = _serviceText(hire);
    final rows = <(String, String)>[
      ('كود الموظف', '${widget.empId}'),
      ('الوظيفة', (emp?['job'] ?? '—').toString()),
      ('الفرع', (emp?['branchName'] ?? '—').toString()),
      ('تاريخ التعيين', _hireText(hire)),
      if (service.isNotEmpty) ('مدة الخدمة', service),
    ];
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 6),
      decoration: _cardDeco(card),
      child: Column(
        children: [
          for (var i = 0; i < rows.length; i++)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 9),
              decoration: BoxDecoration(
                border: i == rows.length - 1
                    ? null
                    : Border(
                        bottom: BorderSide(
                            color: sub.withOpacity(0.14), width: 1)),
              ),
              child: Row(
                children: [
                  SizedBox(
                    width: 104,
                    child: Text(rows[i].$1,
                        style: TextStyle(fontSize: 12.5, color: sub)),
                  ),
                  Expanded(
                    child: Text(rows[i].$2,
                        style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: text)),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  BoxDecoration _cardDeco(Color card) => BoxDecoration(
        color: card,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      );

  Widget _sectionTitle(IconData icon, String title, Color text) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(7),
          decoration: BoxDecoration(
            color: _blue.withOpacity(0.1),
            borderRadius: BorderRadius.circular(9),
          ),
          child: Icon(icon, size: 17, color: _blue),
        ),
        const SizedBox(width: 9),
        Text(title,
            style: TextStyle(
                fontSize: 14.5, fontWeight: FontWeight.bold, color: text)),
      ],
    );
  }

  // ── أرصدة الإجازات: بطاقات «مستخدم من الكلي» ────────────────
  Widget _balancesCard(
      {required Color card, required Color text, required Color sub}) {
    final balances = ((_data?['balances'] as List?) ?? [])
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
    final year = (_data?['attendance']?['year'] ?? DateTime.now().year);
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: _cardDeco(card),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionTitle(
              Icons.beach_access_rounded, 'رصيد الإجازات — $year', text),
          const SizedBox(height: 12),
          if (balances.isEmpty)
            Text('لا توجد أرصدة مسجلة',
                style: TextStyle(fontSize: 12.5, color: sub))
          else
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (var i = 0; i < balances.length; i++)
                  SizedBox(
                    width: 158,
                    child: _balanceTile(balances[i],
                        _tileColors[i % _tileColors.length], text, sub),
                  ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _balanceTile(
      Map<String, dynamic> b, Color color, Color text, Color sub) {
    final total = ((b['Entitled'] as num?)?.toInt() ?? 0) +
        ((b['CarriedOver'] as num?)?.toInt() ?? 0);
    final used = (b['UsedDays'] as num?)?.toInt() ?? 0;
    final remaining = (b['Remaining'] as num?)?.toInt() ?? 0;
    final ratio = total > 0 ? (remaining / total).clamp(0.0, 1.0) : 0.0;
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: color.withOpacity(0.05),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withOpacity(0.14)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text((b['TypeName'] ?? '').toString(),
                    style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.bold,
                        color: text)),
              ),
              Text('$remaining',
                  style: TextStyle(
                      fontSize: 18, fontWeight: FontWeight.bold, color: color)),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: ratio,
              minHeight: 6,
              backgroundColor: color.withOpacity(0.13),
              valueColor: AlwaysStoppedAnimation(color),
            ),
          ),
          const SizedBox(height: 7),
          Text('متبقي • مستخدم $used من $total',
              style: TextStyle(fontSize: 10.5, color: sub)),
        ],
      ),
    );
  }

  // ── آخر نشاط: خط زمني ───────────────────────────────────────
  Widget _activityCard(
      {required Color card, required Color text, required Color sub}) {
    final items = <(Color, String, String)>[];
    final att = _data?['attendance'] as Map?;
    final recent = ((att?['recent'] as List?) ?? [])
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
    for (final r in recent) {
      if (r['kind'] == 'present') {
        final d = DateTime.tryParse((r['date'] ?? '').toString());
        final wd = d != null ? _weekdays[d.weekday - 1] : '';
        items.add((
          _green,
          'تسجيل حضور — $wd ${r['date']} الساعة ${r['checkIn'] ?? ''}',
          'انصراف ${r['checkOut'] ?? 'لم يسجل بعد'}'
        ));
        break;
      }
    }
    for (final r in recent) {
      if (r['kind'] == 'leave') {
        items.add((
          _blue,
          'إجازة ${r['leaveType'] ?? ''} — ${r['date']}',
          'إجازة معتمدة'
        ));
        break;
      }
    }
    final p = _data?['payslip'] as Map?;
    if (p != null) {
      items.add((
        _gold,
        'آخر مرتب — ${p['month']}/${p['year']} • الصافي ${_fmtNum((p['net'] as num?) ?? 0)} ج',
        p['approved'] == true ? 'مرتب معتمد' : 'مسودة — قابل للتغيير'
      ));
    }
    final rewards =
        Map<String, dynamic>.from(_data?['rewardsThisMonth'] as Map);
    final rewardTotal = ((rewards['reward'] as num?)?.toDouble() ?? 0) +
        ((rewards['extraTime'] as num?)?.toDouble() ?? 0) +
        ((rewards['badal'] as num?)?.toDouble() ?? 0);
    if (rewardTotal > 0) {
      items.add((
        _purple,
        'مكافآت وإضافات الشهر الحالي: ${_fmtNum(rewardTotal)} ج',
        'مسجلة حتى الآن'
      ));
    }
    if (items.isEmpty) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: _cardDeco(card),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionTitle(Icons.timeline_rounded, 'آخر نشاط', text),
          const SizedBox(height: 13),
          for (var i = 0; i < items.length; i++)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Column(
                  children: [
                    Container(
                      width: 11,
                      height: 11,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: items[i].$1,
                        border: Border.all(color: card, width: 2),
                      ),
                    ),
                    if (i < items.length - 1)
                      Container(
                          width: 2,
                          height: 30,
                          color: sub.withOpacity(0.2)),
                  ],
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Padding(
                    padding:
                        EdgeInsets.only(bottom: i < items.length - 1 ? 10 : 0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(items[i].$2,
                            style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: text)),
                        const SizedBox(height: 1),
                        Text(items[i].$3,
                            style: TextStyle(fontSize: 11, color: sub)),
                      ],
                    ),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }

  // ── حضور الشهر ──────────────────────────────────────────────
  Widget _attendanceCard(
      {required Color card,
      required Color text,
      required Color sub,
      required bool isDark}) {
    final att = Map<String, dynamic>.from(_data?['attendance'] as Map);
    final recent = ((att['recent'] as List?) ?? [])
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: _cardDeco(card),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionTitle(Icons.fingerprint_rounded,
              'حضوري — شهر ${att['month']}/${att['year']}', text),
          const SizedBox(height: 13),
          Row(
            children: [
              _stat('${att['present']}', 'يوم حضور', _green),
              _stat('${att['lateCount']}', 'مرة تأخير', _gold),
              _stat('${att['absentDays']}', 'يوم غياب', _red),
              _stat('${att['leaveDays']}', 'يوم إجازة', _blue),
            ],
          ),
          if (((att['lateMinutes'] as num?)?.toInt() ?? 0) > 0)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                  'إجمالي دقائق التأخير هذا الشهر: ${att['lateMinutes']} دقيقة',
                  style: TextStyle(fontSize: 11.5, color: sub)),
            ),
          const SizedBox(height: 10),
          const Divider(height: 1),
          ...recent.map((r) {
            final d = DateTime.tryParse((r['date'] ?? '').toString());
            final wd = d != null ? _weekdays[d.weekday - 1] : '';
            final (label, color) = switch (r['kind']) {
              'present' => (
                  '${r['checkIn'] ?? ''} — ${r['checkOut'] ?? 'لم ينصرف'}',
                  _green
                ),
              'leave' => ('إجازة: ${r['leaveType'] ?? ''}', _blue),
              'off' => ('راحة أسبوعية أو عطلة', _gray),
              'today' => ('اليوم — لم تسجل بعد', _gold),
              _ => ('غياب', _red),
            };
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: [
                  SizedBox(
                    width: 118,
                    child: Text('$wd ${r['date']}',
                        style: TextStyle(fontSize: 11.5, color: sub)),
                  ),
                  Expanded(
                    child: Text(label,
                        style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: color)),
                  ),
                  if (r['kind'] == 'present' &&
                      ((r['lateMinutes'] as num?)?.toInt() ?? 0) > 0)
                    Text('تأخير ${r['lateMinutes']} د',
                        style: const TextStyle(fontSize: 11, color: _gold)),
                ],
              ),
            );
          }),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => MyAttendanceScreen(empId: widget.empId),
                ),
              ),
              icon: const Icon(Icons.calendar_month_rounded, size: 17),
              label: const Text('سجل حضوري الكامل — تصفح أي شهر'),
              style: OutlinedButton.styleFrom(
                foregroundColor: _blueDark,
                side: BorderSide(color: _blue.withOpacity(0.4)),
                padding: const EdgeInsets.symmetric(vertical: 9),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _stat(String value, String label, Color color) {
    return Expanded(
      child: Column(
        children: [
          Text(value,
              style: TextStyle(
                  fontSize: 19, fontWeight: FontWeight.bold, color: color)),
          const SizedBox(height: 2),
          Text(label, style: const TextStyle(fontSize: 10.5, color: _gray)),
        ],
      ),
    );
  }

  // ── آخر مرتب + مكافآت الشهر ─────────────────────────────────
  Widget _payslipCard(
      {required Color card, required Color text, required Color sub}) {
    final p = _data?['payslip'] as Map?;
    final rewards =
        Map<String, dynamic>.from(_data?['rewardsThisMonth'] as Map);
    final rewardTotal = ((rewards['reward'] as num?)?.toDouble() ?? 0) +
        ((rewards['extraTime'] as num?)?.toDouble() ?? 0) +
        ((rewards['badal'] as num?)?.toDouble() ?? 0);
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: _cardDeco(card),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionTitle(Icons.payments_rounded, 'مرتبي', text),
          const SizedBox(height: 12),
          if (_data?['payslipPending'] == true && p != null) ...[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: _gold.withOpacity(0.1),
                borderRadius: BorderRadius.circular(11),
              ),
              child: const Text(
                'يوجد مرتب أحدث قيد المراجعة الآن — المعروض أدناه هو آخر مرتب معتمد.',
                style: TextStyle(fontSize: 11.5, color: _gold, height: 1.5),
              ),
            ),
            const SizedBox(height: 10),
          ],
          if (p == null)
            Text(
                _data?['payslipPending'] == true
                    ? 'مرتبك قيد المراجعة الآن — سيظهر هنا فور اعتماده من الإدارة.'
                    : 'لا يوجد مرتب معتمد لك بعد — يظهر هنا أول مرتب يُعتمد.',
                style: TextStyle(fontSize: 12.5, color: sub, height: 1.6))
          else ...[
            Row(
              children: [
                Expanded(
                  child: Text('آخر مرتب — شهر ${p['month']}/${p['year']}',
                      style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          color: text)),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: (p['approved'] == true ? _green : _gold)
                        .withOpacity(0.12),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    p['approved'] == true ? 'معتمد' : 'مسودة — قابل للتغيير',
                    style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: p['approved'] == true ? _green : _gold),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                gradient: const LinearGradient(colors: [_blue, _blueDark]),
                borderRadius: BorderRadius.circular(13),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('الصافي',
                      style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          color: Colors.white)),
                  Text('${_fmtNum((p['net'] as num?) ?? 0)} ج',
                      style: const TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.bold,
                          color: Colors.white)),
                ],
              ),
            ),
            const SizedBox(height: 10),
            _moneyRow('الراتب الأساسي', p['baseSalary'], text, sub),
            _moneyRow('عمل إضافي', p['extraTime'], text, sub),
            _moneyRow('بدلات', p['badal'], text, sub),
            _moneyRow('مكافآت', p['reward'], text, sub),
            _moneyRow('جزاءات وتأخير', p['penalty'], text, sub, negative: true),
            _moneyRow('اشتراك الباص', p['busSub'], text, sub, negative: true),
            _moneyRow(
                'غياب (${p['absenceDays']} يوم)', p['absenceAmount'], text, sub,
                negative: true),
            _moneyRow('قسط سلفة', p['qstSolfa'], text, sub, negative: true),
            if (((p['solfa'] as num?)?.toDouble() ?? 0) > 0)
              _moneyRow('سلفة استلمتها هذا الشهر', p['solfa'], text, sub),
          ],
          if (p != null) ...[
            const SizedBox(height: 12),
            _payslipHistory(text: text, sub: sub),
          ],
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(11),
            decoration: BoxDecoration(
              color: _green.withOpacity(0.07),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              'مكافآت وإضافات الشهر الحالي المسجلة حتى الآن: ${_fmtNum(rewardTotal)} ج (مكافآت ${_fmtNum((rewards['reward'] as num?) ?? 0)} • إضافي ${_fmtNum((rewards['extraTime'] as num?) ?? 0)} • بدل ${_fmtNum((rewards['badal'] as num?) ?? 0)})',
              style: TextStyle(fontSize: 12, color: text, height: 1.6),
            ),
          ),
        ],
      ),
    );
  }

  // ── مقارنة بالشهر الماضي + زر كل المرتبات ──────────────────
  Widget _payslipHistory({required Color text, required Color sub}) {
    final list = ((_data?['payslips'] as List?) ?? [])
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
    if (list.isEmpty) return const SizedBox.shrink();
    final cur = (list[0]['net'] as num?)?.toDouble() ?? 0;
    Widget? compare;
    if (list.length >= 2) {
      final prev = list[1];
      final prevNet = (prev['net'] as num?)?.toDouble() ?? 0;
      final delta = cur - prevNet;
      final (icon, label, color) = delta > 0
          ? (Icons.trending_up_rounded, 'زاد ${_fmtNum(delta)} ج', _green)
          : delta < 0
              ? (Icons.trending_down_rounded, 'قل ${_fmtNum(-delta)} ج', _red)
              : (Icons.trending_flat_rounded, 'نفس الشهر الماضي', _gray);
      compare = Row(
        children: [
          Expanded(
            child: Text(
                'الشهر الماضي (${prev['month']}/${prev['year']}): ${_fmtNum(prevNet)} ج',
                style: TextStyle(fontSize: 12, color: sub)),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: color.withOpacity(0.1),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 13, color: color),
                const SizedBox(width: 4),
                Text(label,
                    style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.bold,
                        color: color)),
              ],
            ),
          ),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (compare != null) compare,
        const SizedBox(height: 10),
        OutlinedButton.icon(
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => MyPayslipsScreen(payslips: list),
            ),
          ),
          icon: const Icon(Icons.receipt_long_rounded, size: 17),
          label: Text('عرض كل مرتباتي (${list.length})'),
          style: OutlinedButton.styleFrom(
            foregroundColor: _blueDark,
            side: BorderSide(color: _blue.withOpacity(0.4)),
            padding: const EdgeInsets.symmetric(vertical: 9),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),
      ],
    );
  }

  Widget _moneyRow(String label, dynamic value, Color text, Color sub,
      {bool negative = false}) {
    final v = (value as num?)?.toDouble() ?? 0;
    if (v == 0) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Expanded(
              child: Text(label, style: TextStyle(fontSize: 12.5, color: sub))),
          Text('${negative ? '−' : ''}${_fmtNum(v)} ج',
              style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: negative ? _red : text)),
        ],
      ),
    );
  }

  // ── السلف ───────────────────────────────────────────────────
  // ─── منطقة الخطر: حذف الحساب (تعطيل ذاتي) ───
  Widget _dangerCard(
      {required Color card, required Color text, required Color sub}) {
    const danger = Color(0xFFDC2626);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: danger.withOpacity(0.35)),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 14,
              offset: const Offset(0, 6)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            const Icon(Icons.person_remove_outlined, color: danger, size: 20),
            const SizedBox(width: 8),
            Text('حذف حسابي',
                style: TextStyle(
                    fontSize: 15, fontWeight: FontWeight.w800, color: text)),
          ]),
          const SizedBox(height: 6),
          Text(
            'يعطّل حسابك فورًا ولن تستطيع تسجيل الدخول بعدها، حتى تعيد الإدارة تفعيله لك.',
            style: TextStyle(fontSize: 12.5, color: sub, height: 1.5),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: _deleteAccount,
              icon: const Icon(Icons.delete_forever_outlined, size: 18),
              label: const Text('حذف الحساب',
                  style: TextStyle(fontWeight: FontWeight.w800)),
              style: OutlinedButton.styleFrom(
                foregroundColor: danger,
                side: const BorderSide(color: danger),
                padding: const EdgeInsets.symmetric(vertical: 11),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _deleteAccount() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('حذف الحساب؟'),
        content: const Text(
            'سيتم تعطيل حسابك الآن وتسجيل خروجك. لن تستطيع الدخول مرة أخرى حتى تعيد الإدارة تفعيل الحساب.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('إلغاء')),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFDC2626)),
            child:
                const Text('حذف حسابي', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      await ApiService.post('users/me/delete-account', {});
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تم تعطيل حسابك — إلى اللقاء')));
      await context.read<AuthProvider>().logout();
      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const LoginScreen()),
        (route) => false,
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(e.toString().replaceFirst('Exception: ', ''))));
    }
  }

  Widget _loansCard(
      {required Color card, required Color text, required Color sub}) {
    final loans = Map<String, dynamic>.from(_data?['loans'] as Map);
    final total = (loans['totalLoans'] as num?)?.toDouble() ?? 0;
    final totalInst = (loans['totalInstallments'] as num?)?.toDouble() ?? 0;
    final due = (loans['dueInstallments'] as num?)?.toDouble() ?? 0;
    final remaining =
        (loans['remainingInstallments'] as num?)?.toDouble() ?? 0;
    final ratio = totalInst > 0 ? (due / totalInst).clamp(0.0, 1.0) : 0.0;
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: _cardDeco(card),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionTitle(Icons.account_balance_rounded, 'سلفي وأقساطها', text),
          const SizedBox(height: 12),
          if (total == 0 && totalInst == 0)
            Text('لا توجد سلف مسجلة عليك',
                style: TextStyle(fontSize: 12.5, color: sub))
          else ...[
            Row(
              children: [
                Expanded(
                  child: Text('إجمالي السلف: ${_fmtNum(total)} ج',
                      style: TextStyle(fontSize: 12.5, color: sub)),
                ),
                Text('المتبقي ${_fmtNum(remaining)} ج',
                    style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: _gold)),
              ],
            ),
            const SizedBox(height: 9),
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: LinearProgressIndicator(
                value: ratio,
                minHeight: 9,
                backgroundColor: _gold.withOpacity(0.15),
                valueColor: const AlwaysStoppedAnimation(_gold),
              ),
            ),
            const SizedBox(height: 8),
            Text(
                'أقساط حلّ موعدها حتى اليوم: ${_fmtNum(due)} ج من ${_fmtNum(totalInst)} ج',
                style: TextStyle(fontSize: 11.5, color: sub)),
          ],
        ],
      ),
    );
  }
}
