import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';
import '../screens/checkin_screen.dart';
import '../screens/leave_request_screen.dart';
import '../screens/my_profile_screen.dart';
import '../screens/permission_request_screen.dart';
import '../services/attachment_service.dart';
import '../services/checkin_flow.dart';
import '../services/checkin_service.dart';

/// ═══════════════════════════════════════════════════════════════
/// 🕐 بطاقة الحضور على الشاشة الرئيسية — أول ما يراه الموظف:
///    حالته اليوم وزر بصمته وطلب إذن، دون دخول أي قائمة.
/// 👤 صورة المستخدم في ترويسة الرئيسية — صورة الموظف الشخصية
///    إن وجدت، ويغيّرها بنفسه بالضغط عليها.
/// ═══════════════════════════════════════════════════════════════

const _navy = Color(0xFF16233F);
const _gold = Color(0xFFC9A227);
const _red = Color(0xFFC93B3B);
const _green = Color(0xFF159A66);

class HomeCheckinCard extends StatefulWidget {
  final int empId;
  final bool isDark;

  const HomeCheckinCard({super.key, required this.empId, required this.isDark});

  @override
  State<HomeCheckinCard> createState() => _HomeCheckinCardState();
}

class _HomeCheckinCardState extends State<HomeCheckinCard> {
  Map<String, dynamic>? _status;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final data = await CheckinService.status(widget.empId);
      if (mounted) setState(() => _status = data);
    } catch (_) {
      // البطاقة اختيارية على الرئيسية — صمت عند فشل التحميل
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

  Future<void> _register(bool isCheckIn) async {
    if (_busy) return;
    final emp = (_status?['employee'] as Map?) ?? {};
    setState(() => _busy = true);
    try {
      final error = await runBiometricCheckin(
        context,
        empId: widget.empId,
        isCheckIn: isCheckIn,
        exemptFromLocation: emp['exemptFromLocation'] == true,
        onSuccess: (msg) => _snack(msg),
      );
      if (error != null) {
        _snack(error, error: true);
      } else {
        _load();
      }
    } catch (_) {
      _snack('حدث خطأ غير متوقع — حاول مجددًا', error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = widget.isDark;
    final cardColor = isDark ? const Color(0xFF1A1A2E) : Colors.white;
    final text = isDark ? Colors.white : const Color(0xFF1F2937);
    final sub = isDark ? Colors.grey[400]! : Colors.grey[600]!;

    if (_status == null) return const SizedBox.shrink();

    final s = _status!;
    final emp = Map<String, dynamic>.from(s['employee'] as Map);
    final today = s['today'] == null
        ? null
        : Map<String, dynamic>.from(s['today'] as Map);
    final checkInTime = today?['CheckInTime']?.toString();
    final checkOutTime = today?['CheckOutTime']?.toString();
    final late = (today?['LateMinutes'] as num?)?.toInt() ?? 0;
    final fromBranch = today?['CheckinBranchName']?.toString();
    final branchNote = (fromBranch != null &&
            fromBranch.isNotEmpty &&
            fromBranch != emp['branchName']?.toString())
        ? ' • بصمة من فرع $fromBranch'
        : '';
    final exempt = emp['exemptFromAttendance'] == true;
    final canMobile = emp['canMobileCheckin'] == true;
    final dayKindName = (s['dayKindName'] ?? '').toString();

    String statusText;
    if (exempt) {
      statusText = 'أنت معفى من تسجيل الحضور بقرار من الإدارة';
    } else if (checkInTime != null && checkOutTime != null) {
      statusText =
          'حضور $checkInTime • انصراف $checkOutTime${late > 0 ? ' • تأخير $late دقيقة' : ''}$branchNote';
    } else if (checkInTime != null) {
      statusText =
          'حضرت الساعة $checkInTime${late > 0 ? ' (تأخير $late دقيقة)' : ''}$branchNote — لا تنسَ الانصراف';
    } else if (!canMobile) {
      statusText = 'التسجيل من الهاتف غير مفعّل لك — راجع الإدارة';
    } else {
      statusText = 'لم تسجل حضورك بعد اليوم';
    }

    final showIn = !exempt && canMobile && checkInTime == null;
    final showOut = !exempt && canMobile && checkInTime != null && checkOutTime == null;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(isDark ? 0.25 : 0.06),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: _navy.withOpacity(0.09),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: const Icon(Icons.fingerprint_rounded,
                    color: _navy, size: 22),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text('حضور اليوم',
                    style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: text)),
              ),
              if (dayKindName.isNotEmpty)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                  decoration: BoxDecoration(
                    color: _gold.withOpacity(0.15),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(dayKindName,
                      style: const TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.bold,
                          color: _gold)),
                ),
              IconButton(
                visualDensity: VisualDensity.compact,
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const CheckinScreen()),
                ).then((_) => _load()),
                icon: Icon(Icons.open_in_new_rounded, size: 18, color: sub),
                tooltip: 'شاشة الحضور',
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(statusText, style: TextStyle(fontSize: 12.5, color: sub)),
          if (showIn || showOut) ...[
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton.icon(
                onPressed: _busy ? null : () => _register(showIn),
                style: ElevatedButton.styleFrom(
                  backgroundColor: showIn ? _navy : _gold,
                  foregroundColor: showIn ? Colors.white : _navy,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14)),
                ),
                icon: _busy
                    ? const SizedBox(
                        width: 19,
                        height: 19,
                        child: CircularProgressIndicator(
                            strokeWidth: 2.5, color: Colors.white),
                      )
                    : const Icon(Icons.fingerprint_rounded, size: 23),
                label: Text(
                  showIn ? 'تسجيل الحضور' : 'تسجيل الانصراف',
                  style: const TextStyle(
                      fontSize: 15, fontWeight: FontWeight.bold),
                ),
              ),
            ),
          ],
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: TextButton.icon(
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) =>
                          PermissionRequestScreen(empId: widget.empId),
                    ),
                  ),
                  icon: const Icon(Icons.schedule_rounded, size: 17),
                  label: const Text('طلب إذن'),
                  style: TextButton.styleFrom(foregroundColor: _navy),
                ),
              ),
              Expanded(
                child: TextButton.icon(
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => LeaveRequestScreen(empId: widget.empId),
                    ),
                  ),
                  icon: const Icon(Icons.beach_access_rounded, size: 17),
                  label: const Text('طلب إجازة'),
                  style: TextButton.styleFrom(foregroundColor: _navy),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => MyProfileScreen(empId: widget.empId),
                ),
              ),
              icon: const Icon(Icons.person_rounded, size: 18),
              label: const Text('ملفي — مرتبي وحضوري وإجازاتي'),
              style: OutlinedButton.styleFrom(
                foregroundColor: _navy,
                side: BorderSide(color: _navy.withOpacity(0.4)),
                padding: const EdgeInsets.symmetric(vertical: 10),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════
// 👤 صورة المستخدم في ترويسة الرئيسية
// ═══════════════════════════════════════════════════════════════
class HomeUserAvatar extends StatefulWidget {
  final int? empId;
  final String fullName;
  final bool isDark;

  const HomeUserAvatar({
    super.key,
    required this.empId,
    required this.fullName,
    required this.isDark,
  });

  @override
  State<HomeUserAvatar> createState() => _HomeUserAvatarState();
}

class _HomeUserAvatarState extends State<HomeUserAvatar> {
  String? _photoUrl;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final empId = widget.empId;
    if (empId == null) return;
    final map = await AttachmentService.photosFor('employee', [empId]);
    if (mounted) setState(() => _photoUrl = map[empId]);
  }

  String get _initials {
    final parts =
        widget.fullName.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty);
    if (parts.isEmpty) return 'م';
    if (parts.length == 1) return parts.first.characters.first;
    return '${parts.first.characters.first}${parts.last.characters.first}';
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

  String _userName() {
    try {
      return Provider.of<AuthProvider>(context, listen: false)
              .user
              ?.fullName ??
          '';
    } catch (_) {
      return '';
    }
  }

  Future<void> _upload(ImageSource source) async {
    final x = await ImagePicker().pickImage(
      source: source,
      imageQuality: 70,
      maxWidth: 1200,
    );
    if (x == null || !mounted) return;
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const AlertDialog(
        content: Row(
          children: [
            CircularProgressIndicator(color: _navy),
            SizedBox(width: 16),
            Text('جارٍ رفع الصورة...'),
          ],
        ),
      ),
    );
    final result = await AttachmentService.uploadFile(
      ownerType: 'employee',
      ownerId: widget.empId!,
      category: 'photo',
      filePath: x.path,
      fileName: x.name,
      contentType: AttachmentService.contentTypeFor(x.path),
      uploadedBy: _userName(),
    );
    if (mounted) Navigator.pop(context);
    if (result != null) {
      _snack('تم تحديث صورتك');
      _load();
    } else {
      _snack('فشل رفع الصورة — حاول مجددًا', error: true);
    }
  }

  Future<void> _changePhoto() async {
    final empId = widget.empId;
    if (empId == null) return;
    final action = await showModalBottomSheet<String>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 16, 16, 4),
              child: Text('صورتك الشخصية',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
            ),
            if (_photoUrl != null)
              ListTile(
                leading: const Icon(Icons.visibility_rounded, color: _navy),
                title: const Text('عرض الصورة'),
                onTap: () => Navigator.pop(ctx, 'view'),
              ),
            ListTile(
              leading: const Icon(Icons.photo_camera_rounded, color: _navy),
              title: const Text('تصوير بالكاميرا'),
              onTap: () => Navigator.pop(ctx, 'camera'),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_rounded, color: _navy),
              title: const Text('اختيار من المعرض'),
              onTap: () => Navigator.pop(ctx, 'gallery'),
            ),
            if (_photoUrl != null)
              ListTile(
                leading: const Icon(Icons.delete_outline_rounded, color: _red),
                title: const Text('حذف الصورة', style: TextStyle(color: _red)),
                onTap: () => Navigator.pop(ctx, 'delete'),
              ),
          ],
        ),
      ),
    );
    if (action == null || !mounted) return;
    if (action == 'view' && _photoUrl != null) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => Scaffold(
            backgroundColor: Colors.black,
            appBar: AppBar(
              backgroundColor: Colors.black,
              foregroundColor: Colors.white,
              title: const Text('صورتي', style: TextStyle(fontSize: 15)),
            ),
            body: Center(
              child: InteractiveViewer(
                child: Image.network(_photoUrl!, fit: BoxFit.contain),
              ),
            ),
          ),
        ),
      );
    } else if (action == 'camera') {
      await _upload(ImageSource.camera);
    } else if (action == 'gallery') {
      await _upload(ImageSource.gallery);
    } else if (action == 'delete') {
      final items = await AttachmentService.list('employee', empId);
      for (final a in items) {
        if (a['Category'] == 'photo') {
          final id = (a['AttachmentID'] as num?)?.toInt();
          if (id != null && await AttachmentService.delete(id)) {
            _snack('تم حذف صورتك');
            _load();
          }
          break;
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final inner = Container(
      width: 56,
      height: 56,
      decoration: BoxDecoration(
        color: widget.isDark ? const Color(0xFF0F0F1E) : Colors.white,
        borderRadius: BorderRadius.circular(17),
      ),
      child: _photoUrl != null
          ? ClipRRect(
              borderRadius: BorderRadius.circular(17),
              child: Image.network(
                _photoUrl!,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => _initialsWidget(),
              ),
            )
          : _initialsWidget(),
    );
    if (widget.empId == null) return inner;
    return GestureDetector(onTap: _changePhoto, child: inner);
  }

  Widget _initialsWidget() {
    return Center(
      child: Text(
        _initials,
        style: TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.bold,
          foreground: Paint()
            ..shader = const LinearGradient(
              colors: [Color(0xFF6366F1), Color(0xFFEC4899)],
            ).createShader(const Rect.fromLTWH(0, 0, 50, 50)),
        ),
      ),
    );
  }
}
