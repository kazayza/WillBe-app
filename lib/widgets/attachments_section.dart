import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';
import '../services/attachment_service.dart';

/// ═══════════════════════════════════════════════════════════════
/// 📎 المرفقات الموحدة — الصورة الشخصية لملف الطفل والموظف.
///    بقية المرفقات تُدار من شاشة المرفقات المستقلة.
///    الملفات في Cloudflare R2 والخادم يحفظ مراجعها فقط.
/// ═══════════════════════════════════════════════════════════════

const attachmentCategoryLabels = <String, String>{
  'photo': 'صورة شخصية',
  'birth_certificate': 'شهادة ميلاد',
  'national_id': 'بطاقة الرقم القومي',
  'contract': 'عقد',
  'qualification': 'مؤهل دراسي',
  'medical': 'تقرير طبي',
  'other': 'أخرى',
};

const _navy = Color(0xFF16233F);
const _red = Color(0xFFC93B3B);

String _currentUserName(BuildContext context) {
  try {
    return Provider.of<AuthProvider>(context, listen: false).user?.fullName ??
        '';
  } catch (_) {
    return '';
  }
}

void _snack(BuildContext context, String msg, {bool error = false}) {
  if (!context.mounted) return;
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(msg, textAlign: TextAlign.center),
      backgroundColor: error ? _red : const Color(0xFF159A66),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      margin: const EdgeInsets.all(16),
    ),
  );
}

Future<bool> _confirmDelete(BuildContext context, String what) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('تأكيد الحذف'),
      content: Text('هل تريد حذف $what نهائيًا؟ لا يمكن التراجع.'),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('إلغاء'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: const Text('حذف', style: TextStyle(color: _red)),
        ),
      ],
    ),
  );
  return ok == true;
}

Future<void> _uploadWithProgress(
  BuildContext context, {
  required String ownerType,
  required int ownerId,
  required String category,
  required String filePath,
  required String fileName,
  required VoidCallback onDone,
}) async {
  showDialog(
    context: context,
    barrierDismissible: false,
    builder: (_) => const AlertDialog(
      content: Row(
        children: [
          CircularProgressIndicator(color: _navy),
          SizedBox(width: 16),
          Text('جارٍ رفع الملف...'),
        ],
      ),
    ),
  );
  final result = await AttachmentService.uploadFile(
    ownerType: ownerType,
    ownerId: ownerId,
    category: category,
    filePath: filePath,
    fileName: fileName,
    contentType: AttachmentService.contentTypeFor(filePath),
    uploadedBy: _currentUserName(context),
  );
  if (context.mounted) Navigator.pop(context);
  if (result != null) {
    _snack(context, 'تم رفع الملف بنجاح');
    onDone();
  } else {
    _snack(context, 'فشل رفع الملف — تحقق من الاتصال وحاول مجددًا', error: true);
  }
}

/// اختيار مصدر صورة (كاميرا/معرض) ورفعها بتصنيف معين
Future<void> _pickImageAndUpload(
  BuildContext context, {
  required String ownerType,
  required int ownerId,
  required String category,
  required ImageSource source,
  required VoidCallback onDone,
}) async {
  final x = await ImagePicker().pickImage(
    source: source,
    imageQuality: 70,
    maxWidth: 1200,
  );
  if (x == null || !context.mounted) return;
  await _uploadWithProgress(
    context,
    ownerType: ownerType,
    ownerId: ownerId,
    category: category,
    filePath: x.path,
    fileName: x.name,
    onDone: onDone,
  );
}

// ═══════════════════════════════════════════════════════════════
// الصورة الشخصية — تظهر داخل دائرة الترويسة في ملفي الطفل والموظف
// ═══════════════════════════════════════════════════════════════
class OwnerPhoto extends StatefulWidget {
  final String ownerType; // child | employee
  final int ownerId;
  final double size;
  final Widget fallback;

  const OwnerPhoto({
    super.key,
    required this.ownerType,
    required this.ownerId,
    required this.size,
    required this.fallback,
  });

  @override
  State<OwnerPhoto> createState() => _OwnerPhotoState();
}

class _OwnerPhotoState extends State<OwnerPhoto> {
  Map<String, dynamic>? _photo;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final items = await AttachmentService.list(widget.ownerType, widget.ownerId);
    Map<String, dynamic>? photo;
    for (final a in items) {
      if (a is Map && a['Category'] == 'photo') {
        photo = Map<String, dynamic>.from(a);
        break;
      }
    }
    if (mounted) {
      setState(() {
        _photo = photo;
        _loading = false;
      });
    }
  }

  void _showOptions() {
    final url = _photo?['viewUrl']?.toString();
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_photo != null && url != null)
              ListTile(
                leading: const Icon(Icons.visibility_rounded, color: _navy),
                title: const Text('عرض الصورة'),
                onTap: () {
                  Navigator.pop(ctx);
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => _ImageViewerPage(
                          url: url, title: 'الصورة الشخصية'),
                    ),
                  );
                },
              ),
            ListTile(
              leading: const Icon(Icons.photo_camera_rounded, color: _navy),
              title: const Text('تصوير صورة جديدة'),
              onTap: () {
                Navigator.pop(ctx);
                _pickImageAndUpload(
                  context,
                  ownerType: widget.ownerType,
                  ownerId: widget.ownerId,
                  category: 'photo',
                  source: ImageSource.camera,
                  onDone: _load,
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_rounded, color: _navy),
              title: const Text('اختيار من المعرض'),
              onTap: () {
                Navigator.pop(ctx);
                _pickImageAndUpload(
                  context,
                  ownerType: widget.ownerType,
                  ownerId: widget.ownerId,
                  category: 'photo',
                  source: ImageSource.gallery,
                  onDone: _load,
                );
              },
            ),
            if (_photo != null)
              ListTile(
                leading: const Icon(Icons.delete_rounded, color: _red),
                title: const Text('حذف الصورة',
                    style: TextStyle(color: _red)),
                onTap: () async {
                  Navigator.pop(ctx);
                  final id = (_photo!['AttachmentID'] as num?)?.toInt();
                  if (id == null) return;
                  if (!await _confirmDelete(context, 'الصورة الشخصية')) return;
                  final ok = await AttachmentService.delete(id);
                  if (ok) {
                    _snack(context, 'تم حذف الصورة');
                    _load();
                  } else {
                    _snack(context, 'فشل حذف الصورة', error: true);
                  }
                },
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final url = _photo?['viewUrl']?.toString();
    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: Stack(
        children: [
          Positioned.fill(
            child: ClipOval(
              child: url != null
                  ? Image.network(
                      url,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) =>
                          Center(child: widget.fallback),
                      loadingBuilder: (_, child, progress) => progress == null
                          ? child
                          : Center(child: widget.fallback),
                    )
                  : Center(child: widget.fallback),
            ),
          ),
          if (_loading)
            const Positioned.fill(
              child: Center(
                child: SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                      strokeWidth: 2, color: _navy),
                ),
              ),
            ),
          PositionedDirectional(
            bottom: 0,
            end: 0,
            child: GestureDetector(
              onTap: _showOptions,
              child: Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: _navy,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 2),
                ),
                child: const Icon(Icons.photo_camera_rounded,
                    size: 14, color: Colors.white),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════
// عارض صورة بملء الشاشة مع تكبير
// ═══════════════════════════════════════════════════════════════
class _ImageViewerPage extends StatelessWidget {
  final String url;
  final String title;

  const _ImageViewerPage({required this.url, required this.title});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text(title, style: const TextStyle(fontSize: 15)),
      ),
      body: Center(
        child: InteractiveViewer(
          child: Image.network(
            url,
            fit: BoxFit.contain,
            loadingBuilder: (_, child, progress) => progress == null
                ? child
                : const CircularProgressIndicator(color: Colors.white),
            errorBuilder: (_, __, ___) => const Text(
              'تعذر تحميل الصورة',
              style: TextStyle(color: Colors.white),
            ),
          ),
        ),
      ),
    );
  }
}
