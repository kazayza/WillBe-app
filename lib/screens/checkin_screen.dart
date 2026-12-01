import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';
import '../providers/theme_provider.dart';
import '../services/checkin_flow.dart';
import '../services/checkin_service.dart';
import '../services/profile_service.dart';
import '../widgets/attachments_section.dart';
import 'leave_request_screen.dart';
import 'my_profile_screen.dart';
import 'permission_request_screen.dart';

/// ═══════════════════════════════════════════════════════════════
/// 🕐 شاشة الحضور والانصراف — الموظف يسجل ببصمته من هاتفه.
///    التصميم: ترويسة زرقاء بساعة حية وزر بصمة دائري ضخم عائم
///    فوق حافتها، وشريط «أسبوعك بلمحة» وملخص الشهر من «ملفي».
///    البصمة تتم على الهاتف نفسه ولا تغادره؛ الخادم يتحقق من حق
///    التسجيل وربط الجهاز والموقع داخل نطاق أي فرع.
/// ═══════════════════════════════════════════════════════════════
class CheckinScreen extends StatefulWidget {
  const CheckinScreen({super.key});

  @override
  State<CheckinScreen> createState() => _CheckinScreenState();
}

const _blue = Color(0xFF3B82F6);
const _blueDark = Color(0xFF1D4ED8);
const _gold = Color(0xFFF59E0B);
const _goldDark = Color(0xFFD97706);
const _red = Color(0xFFEF4444);
const _green = Color(0xFF10B981);
const _gray = Color(0xFF6B7280);

const _weekdayNames = [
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

class _CheckinScreenState extends State<CheckinScreen> {
  Map<String, dynamic>? _status;
  Map<String, dynamic>? _profile;
  bool _loading = true;
  bool _busy = false;
  String? _loadError;
  DateTime _now = DateTime.now();
  Timer? _clock;

  int? get _empId =>
      Provider.of<AuthProvider>(context, listen: false).user?.empId;

  @override
  void initState() {
    super.initState();
    _load();
    _clock = Timer.periodic(const Duration(seconds: 10), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });
  }

  @override
  void dispose() {
    _clock?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    final empId = _empId;
    if (empId == null) {
      setState(() => _loading = false);
      return;
    }
    try {
      final data = await CheckinService.status(empId);
      if (mounted) {
        setState(() {
          _status = data;
          _loading = false;
          _loadError = null;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _loadError = CheckinService.errorMessage(e);
        });
      }
    }
    // بيانات الأسبوع والشهر من «ملفي» — تجميلية: فشلها لا يعطل الشاشة
    try {
      final p = await ProfileService.myProfile(empId);
      if (mounted) setState(() => _profile = p);
    } catch (_) {}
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

  Future<void> _showError(String msg) async {
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: const Icon(Icons.error_outline_rounded, color: _red, size: 36),
        title: const Text('تعذر التسجيل', style: TextStyle(fontSize: 16)),
        content: Text(msg, textAlign: TextAlign.center),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('حسنًا'),
          ),
        ],
      ),
    );
  }

  /// خطوات التسجيل المشتركة مع بطاقة الرئيسية (بصمة ← موقع ← خادم)
  Future<void> _doRegister({required bool isCheckIn}) async {
    final empId = _empId;
    if (empId == null || _busy) return;
    final emp = (_status?['employee'] as Map?) ?? {};
    setState(() => _busy = true);
    try {
      final error = await runBiometricCheckin(
        context,
        empId: empId,
        isCheckIn: isCheckIn,
        exemptFromLocation: emp['exemptFromLocation'] == true,
        onSuccess: (msg) => _snack(msg),
      );
      if (error != null) {
        await _showError(error);
      } else {
        await _load();
      }
    } catch (_) {
      await _showError('حدث خطأ غير متوقع — حاول مجددًا');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String get _clockText =>
      '${_now.hour.toString().padLeft(2, '0')}:${_now.minute.toString().padLeft(2, '0')}';

  String get _todayLine =>
      '${_weekdayNames[_now.weekday - 1]} ${_now.day} ${_monthNames[_now.month - 1]} ${_now.year}';

  @override
  Widget build(BuildContext context) {
    final isDark = Provider.of<ThemeProvider>(context).isDark;
    final bg = isDark ? const Color(0xFF1A1A2E) : const Color(0xFFF5F6FA);
    final card = isDark ? const Color(0xFF252836) : Colors.white;
    final text = isDark ? Colors.white : const Color(0xFF1F2937);
    final sub = isDark ? Colors.grey[400]! : const Color(0xFF6B7280);

    if (_loading || _empId == null || _loadError != null) {
      return Scaffold(
        backgroundColor: bg,
        appBar: AppBar(
          backgroundColor: _blueDark,
          foregroundColor: Colors.white,
          title: const Text('الحضور والانصراف', style: TextStyle(fontSize: 16)),
          actions: [
            IconButton(
              onPressed: _load,
              icon: const Icon(Icons.refresh_rounded),
              tooltip: 'تحديث',
            ),
          ],
        ),
        body: _loading
            ? const Center(child: CircularProgressIndicator(color: _blue))
            : _empId == null
                ? _messageState(
                    icon: Icons.badge_outlined,
                    title: 'حسابك غير مرتبط بسجل موظف',
                    body:
                        'تسجيل الحضور يحتاج ربط حساب الدخول بسجل موظف — راجع الإدارة لربط حسابك.',
                    text: text,
                    sub: sub,
                  )
                : _messageState(
                    icon: Icons.cloud_off_rounded,
                    title: 'تعذر تحميل حالتك',
                    body: _loadError!,
                    text: text,
                    sub: sub,
                  ),
      );
    }
    return Scaffold(
      backgroundColor: bg,
      body: _buildContent(
          card: card, text: text, sub: sub, isDark: isDark, bg: bg),
    );
  }

  Widget _messageState({
    required IconData icon,
    required String title,
    required String body,
    required Color text,
    required Color sub,
  }) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 56, color: sub),
            const SizedBox(height: 14),
            Text(title,
                style: TextStyle(
                    fontSize: 15, fontWeight: FontWeight.bold, color: text)),
            const SizedBox(height: 6),
            Text(body,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: sub)),
          ],
        ),
      ),
    );
  }

  Widget _buildContent({
    required Color card,
    required Color text,
    required Color sub,
    required bool isDark,
    required Color bg,
  }) {
    final s = _status!;
    final emp = Map<String, dynamic>.from(s['employee'] as Map);
    final branch = Map<String, dynamic>.from(s['branch'] as Map);
    final today = s['today'] == null
        ? null
        : Map<String, dynamic>.from(s['today'] as Map);
    final dayKindName = (s['dayKindName'] ?? '').toString();

    final checkInTime = today?['CheckInTime']?.toString();
    final checkOutTime = today?['CheckOutTime']?.toString();
    final late = (today?['LateMinutes'] as num?)?.toInt() ?? 0;
    final early = (today?['EarlyLeaveMinutes'] as num?)?.toInt() ?? 0;
    final fromBranch = today?['CheckinBranchName']?.toString();
    final otherBranch = (fromBranch != null &&
            fromBranch.isNotEmpty &&
            fromBranch != emp['branchName']?.toString())
        ? fromBranch
        : null;

    final exempt = emp['exemptFromAttendance'] == true;
    final canMobile = emp['canMobileCheckin'] == true;
    final exemptLoc = emp['exemptFromLocation'] == true;

    String statusTitle;
    String statusBody;
    if (exempt) {
      statusTitle = 'معفى من التسجيل';
      statusBody = 'أنت معفى من تسجيل الحضور والانصراف بقرار من الإدارة.';
    } else if (checkInTime != null && checkOutTime != null) {
      statusTitle = 'أنهيت تسجيل اليوم';
      statusBody =
          'الحضور $checkInTime • الانصراف $checkOutTime${late > 0 ? ' • تأخير $late دقيقة' : ''}${early > 0 ? ' • انصراف مبكر $early دقيقة' : ''}${otherBranch != null ? ' • بصمة من فرع $otherBranch' : ''}';
    } else if (checkInTime != null) {
      statusTitle = 'حضرت الساعة $checkInTime';
      statusBody = (otherBranch != null
              ? 'سجلت بصمتك من فرع $otherBranch. '
              : '') +
          (late > 0
              ? 'تأخير $late دقيقة عن وقت الحضور — لا تنسَ تسجيل الانصراف عند المغادرة.'
              : 'حضور في الوقت — لا تنسَ تسجيل الانصراف عند المغادرة.');
    } else {
      statusTitle = 'لم تسجل حضورك بعد';
      statusBody = canMobile
          ? 'اضغط الزر وسجل ببصمتك — يكفي أن تكون داخل نطاق أي فرع من فروع الحضانة.'
          : 'التسجيل من الهاتف غير مفعّل لك — راجع الإدارة.';
    }

    final showCheckIn = !exempt && canMobile && checkInTime == null;
    final showCheckOut =
        !exempt && canMobile && checkInTime != null && checkOutTime == null;
    final done = !exempt && checkInTime != null && checkOutTime != null;

    final fullName = (emp['name'] ?? '').toString();
    final firstName = fullName.split(' ').first;
    final greeting =
        _now.hour < 12 ? 'صباح الخير' : 'مساء الخير';

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // ── الترويسة والزر العائم ──────────────────────────────
          Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(18, 40, 18, 100),
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [_blue, _blueDark],
                  ),
                  borderRadius:
                      BorderRadius.vertical(bottom: Radius.circular(30)),
                ),
                child: Stack(
                  children: [
                    Positioned(
                      left: -40,
                      top: -30,
                      child: Container(
                        width: 150,
                        height: 150,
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
                            _frostedButton(
                              icon: Icons.arrow_back_ios_new,
                              onTap: () => Navigator.pop(context),
                            ),
                            const SizedBox(width: 10),
                            OwnerPhoto(
                              ownerType: 'employee',
                              ownerId: _empId!,
                              size: 60,
                              fallback: Container(
                                width: 60,
                                height: 60,
                                decoration: BoxDecoration(
                                  color: Colors.white.withOpacity(0.22),
                                  borderRadius: BorderRadius.circular(19),
                                ),
                                child: Center(
                                  child: Text(
                                    fullName.isNotEmpty
                                        ? fullName.characters.first
                                        : '؟',
                                    style: const TextStyle(
                                        fontSize: 25,
                                        fontWeight: FontWeight.bold,
                                        color: Colors.white),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 11),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('$greeting، $firstName',
                                      style: const TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.bold,
                                          color: Colors.white)),
                                  Text(
                                      '${(emp['branchName'] ?? '').toString()} • $_todayLine',
                                      style: const TextStyle(
                                          fontSize: 11.5,
                                          color: Colors.white70)),
                                ],
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 5),
                              decoration: BoxDecoration(
                                color: Colors.white.withOpacity(0.18),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(dayKindName,
                                  style: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.white)),
                            ),
                            const SizedBox(width: 8),
                            _frostedButton(
                                icon: Icons.refresh_rounded, onTap: _load),
                          ],
                        ),
                        const SizedBox(height: 18),
                        Text(_clockText,
                            style: const TextStyle(
                                fontSize: 46,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                                letterSpacing: 1.5)),
                        Text(
                          branch['workStart'] != null
                              ? 'موعد بدء العمل ${branch['workStart']}${(branch['graceMinutes'] ?? 0) > 0 ? ' • سماح ${branch['graceMinutes']} دقيقة' : ''}'
                              : 'لم تضبط الإدارة مواعيد العمل لهذا الفرع بعد',
                          style: const TextStyle(
                              fontSize: 12, color: Colors.white70),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              PositionedDirectional(
                start: 0,
                end: 0,
                bottom: -72,
                child: Center(
                  child: _bigButton(
                    showCheckIn: showCheckIn,
                    showCheckOut: showCheckOut,
                    done: done,
                    exempt: exempt,
                    canMobile: canMobile,
                    bg: bg,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 88),
          // ── الحالة ─────────────────────────────────────────────
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 22),
            child: Column(
              children: [
                Text(statusTitle,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.bold,
                        color: text)),
                const SizedBox(height: 4),
                Text(statusBody,
                    textAlign: TextAlign.center,
                    style:
                        TextStyle(fontSize: 12, color: sub, height: 1.6)),
                if (emp['deviceBound'] == true &&
                    emp['deviceMatches'] == false) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: _red.withOpacity(0.08),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Row(
                      children: [
                        Icon(Icons.phone_android_rounded,
                            size: 18, color: _red),
                        SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'هذا الهاتف ليس الهاتف المسجل لك — التسجيل سيُرفض حتى تعيد الإدارة تعيين هاتفك.',
                            style: TextStyle(fontSize: 11.5, color: _red),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.location_on_rounded,
                        size: 15, color: _blue),
                    const SizedBox(width: 5),
                    Flexible(
                      child: Text(
                        exemptLoc
                            ? 'أنت معفى من شرط الموقع — يمكنك التسجيل من أي مكان'
                            : 'يكفي أن تكون داخل نطاق أي فرع من فروع الحضانة',
                        style: TextStyle(fontSize: 11.5, color: sub),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          // ── أسبوعك بلمحة + ملخص الشهر ──────────────────────────
          if (_profile != null) ...[
            const SizedBox(height: 16),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: _weekCard(card: card, text: text, sub: sub),
            ),
            const SizedBox(height: 13),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: _monthCard(card: card, text: text, sub: sub),
            ),
          ],
          // ── روابط سريعة ────────────────────────────────────────
          const SizedBox(height: 18),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            child: Wrap(
              alignment: WrapAlignment.center,
              spacing: 9,
              runSpacing: 9,
              children: [
                _chip('طلب إذن', Icons.schedule_rounded, () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => PermissionRequestScreen(empId: _empId!),
                    ),
                  );
                }),
                _chip('طلب إجازة', Icons.beach_access_rounded, () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => LeaveRequestScreen(empId: _empId!),
                    ),
                  );
                }),
                _chip('ملفي', Icons.person_rounded, () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => MyProfileScreen(empId: _empId!),
                    ),
                  );
                }),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 26),
            child: Text(
              'تلميح: البصمة تتم على هاتفك نفسه ولا تصل إلى الخادم — الخادم يتحقق فقط من حقك في التسجيل ومن وجودك داخل نطاق أي فرع من فروع الحضانة.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 11, color: sub, height: 1.6),
            ),
          ),
          const SizedBox(height: 22),
        ],
      ),
    );
  }

  Widget _frostedButton(
      {required IconData icon, required VoidCallback onTap}) {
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

  Widget _bigButton({
    required bool showCheckIn,
    required bool showCheckOut,
    required bool done,
    required bool exempt,
    required bool canMobile,
    required Color bg,
  }) {
    final active = (showCheckIn || showCheckOut) && !_busy;
    final (colors, icon, label) = switch ((showCheckIn, showCheckOut, done)) {
      (true, _, _) => (
          const [_blue, _blueDark],
          Icons.fingerprint_rounded,
          'تسجيل الحضور'
        ),
      (_, true, _) => (
          const [_gold, _goldDark],
          Icons.fingerprint_rounded,
          'تسجيل الانصراف'
        ),
      (_, _, true) => (
          const [Color(0xFF34D399), _green],
          Icons.check_rounded,
          'اكتمل اليوم'
        ),
      _ => exempt
          ? (const [Color(0xFF9CA3AF), _gray], Icons.shield_rounded, 'معفى')
          : (
              const [Color(0xFF9CA3AF), _gray],
              Icons.lock_rounded,
              'غير مفعّل'
            ),
    };
    return GestureDetector(
      onTap: active
          ? () => _doRegister(isCheckIn: showCheckIn)
          : null,
      child: Container(
        width: 168,
        height: 168,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: _blue.withOpacity(0.10),
          border: Border.all(color: bg, width: 6),
        ),
        child: Center(
          child: Container(
            width: 138,
            height: 138,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: colors,
              ),
              boxShadow: [
                BoxShadow(
                  color: colors.last.withOpacity(0.45),
                  blurRadius: 26,
                  offset: const Offset(0, 12),
                ),
              ],
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (_busy)
                  const SizedBox(
                    width: 44,
                    height: 44,
                    child: CircularProgressIndicator(
                        strokeWidth: 3.5, color: Colors.white),
                  )
                else
                  Icon(icon, size: 50, color: Colors.white),
                const SizedBox(height: 5),
                Text(label,
                    style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.bold,
                        color: Colors.white)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _weekCard({
    required Color card,
    required Color text,
    required Color sub,
  }) {
    final att = Map<String, dynamic>.from(_profile!['attendance'] as Map);
    final recent = ((att['recent'] as List?) ?? [])
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList()
        .reversed
        .toList();
    if (recent.isEmpty) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 13, 14, 11),
      decoration: BoxDecoration(
        color: card,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('أسبوعك بلمحة',
              style: TextStyle(
                  fontSize: 13.5, fontWeight: FontWeight.bold, color: text)),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: recent.map((r) {
              final d = DateTime.tryParse((r['date'] ?? '').toString());
              final (color, label) = switch (r['kind']) {
                'present' => ((r['lateMinutes'] as num?)?.toInt() ?? 0) > 0
                    ? (_gold, 'تأخير')
                    : (_green, 'حضور'),
                'leave' => (_blue, 'إجازة'),
                'off' => (_gray, 'راحة'),
                'today' => (_blueDark, 'اليوم'),
                _ => (_red, 'غياب'),
              };
              final isToday = r['kind'] == 'today';
              return Column(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: isToday ? card : color.withOpacity(0.13),
                      border: isToday
                          ? Border.all(color: _gold, width: 2.2)
                          : null,
                    ),
                    child: Center(
                      child: Text('${d?.day ?? ''}',
                          style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.bold,
                              color: isToday ? text : color)),
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(label,
                      style: TextStyle(
                          fontSize: 9.5,
                          fontWeight:
                              isToday ? FontWeight.bold : FontWeight.normal,
                          color: isToday ? text : sub)),
                ],
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _monthCard({
    required Color card,
    required Color text,
    required Color sub,
  }) {
    final att = Map<String, dynamic>.from(_profile!['attendance'] as Map);
    Widget stat(String v, String l, Color c) => Expanded(
          child: Column(
            children: [
              Text(v,
                  style: TextStyle(
                      fontSize: 17, fontWeight: FontWeight.bold, color: c)),
              const SizedBox(height: 2),
              Text(l, style: TextStyle(fontSize: 10.5, color: sub)),
            ],
          ),
        );
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 13),
      decoration: BoxDecoration(
        color: card,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          stat('${att['present']}', 'حضور الشهر', _green),
          stat('${att['lateCount']}', 'مرات التأخير', _gold),
          stat('${att['absentDays']}', 'غياب', _red),
          stat('${att['leaveDays']}', 'إجازات', _blue),
        ],
      ),
    );
  }

  Widget _chip(String label, IconData icon, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 9),
        decoration: BoxDecoration(
          color: _blue.withOpacity(0.08),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 15, color: _blueDark),
            const SizedBox(width: 6),
            Text(label,
                style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.bold,
                    color: _blueDark)),
          ],
        ),
      ),
    );
  }
}
