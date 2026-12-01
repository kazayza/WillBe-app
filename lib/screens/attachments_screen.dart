import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../providers/auth_provider.dart';
import '../providers/theme_provider.dart';
import '../services/attachment_service.dart';
import '../widgets/attachments_section.dart' show attachmentCategoryLabels;

/// ═══════════════════════════════════════════════════════════════
/// 📎 شاشة المرفقات — صور ومستندات جهة (طفل/موظف) بشكل احترافي:
///    تصنيفات واضحة، الصور في شبكة مصغرات، والملفات في صفوف نظيفة.
///    الملفات في Cloudflare R2 والخادم يحفظ مراجعها فقط.
/// ═══════════════════════════════════════════════════════════════
class AttachmentsScreen extends StatefulWidget {
  final String ownerType; // child | employee
  final int ownerId;
  final String ownerName;

  const AttachmentsScreen({
    super.key,
    required this.ownerType,
    required this.ownerId,
    required this.ownerName,
  });

  @override
  State<AttachmentsScreen> createState() => _AttachmentsScreenState();
}

const _navy = Color(0xFF16233F);
const _gold = Color(0xFFC9A227);
const _red = Color(0xFFC93B3B);
const _green = Color(0xFF159A66);

class _AttachmentsScreenState extends State<AttachmentsScreen> {
  List<Map<String, dynamic>> _items = [];
  bool _loading = true;
  String _filter = 'all';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final items =
        await AttachmentService.list(widget.ownerType, widget.ownerId);
    if (mounted) {
      setState(() {
        _items = items
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList();
        _loading = false;
      });
    }
  }

  // ── أدوات مساعدة ─────────────────────────────────────────────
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

  Future<bool> _confirmDelete(String what) async {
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

  Future<void> _upload(String category, String path, String name) async {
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
      ownerType: widget.ownerType,
      ownerId: widget.ownerId,
      category: category,
      filePath: path,
      fileName: name,
      contentType: AttachmentService.contentTypeFor(path),
      uploadedBy: _userName(),
    );
    if (mounted) Navigator.pop(context);
    if (result != null) {
      _snack('تم رفع الملف بنجاح');
      _load();
    } else {
      _snack('فشل رفع الملف — تحقق من الاتصال وحاول مجددًا', error: true);
    }
  }

  Future<void> _pickImage(String category, ImageSource source) async {
    final x = await ImagePicker().pickImage(
      source: source,
      imageQuality: 70,
      maxWidth: 1200,
    );
    if (x == null || !mounted) return;
    await _upload(category, x.path, x.name);
  }

  Future<void> _add() async {
    final categories = attachmentCategoryLabels.entries
        .where((e) => e.key != 'photo')
        .toList();
    final category = await showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('تصنيف المرفق', style: TextStyle(fontSize: 16)),
        children: categories
            .map((e) => SimpleDialogOption(
                  onPressed: () => Navigator.pop(ctx, e.key),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Text(e.value),
                  ),
                ))
            .toList(),
      ),
    );
    if (category == null || !mounted) return;

    final source = await showModalBottomSheet<String>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera_rounded, color: _navy),
              title: const Text('تصوير بالكاميرا'),
              onTap: () => Navigator.pop(ctx, 'camera'),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_rounded, color: _navy),
              title: const Text('اختيار صورة من المعرض'),
              onTap: () => Navigator.pop(ctx, 'gallery'),
            ),
            ListTile(
              leading: const Icon(Icons.picture_as_pdf_rounded, color: _navy),
              title: const Text('اختيار ملف PDF'),
              onTap: () => Navigator.pop(ctx, 'pdf'),
            ),
          ],
        ),
      ),
    );
    if (source == null || !mounted) return;

    if (source == 'pdf') {
      final picked = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pdf'],
      );
      final file = picked?.files.single;
      if (file?.path == null || !mounted) return;
      await _upload(category, file!.path!, file.name);
    } else {
      await _pickImage(
          category, source == 'camera' ? ImageSource.camera : ImageSource.gallery);
    }
  }

  void _open(Map<String, dynamic> a) {
    final url = a['viewUrl']?.toString();
    if (url == null) {
      _snack('عرض الملف غير متاح حاليًا', error: true);
      return;
    }
    if (AttachmentService.isImage(a['ContentType']?.toString())) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => _FullImagePage(
            url: url,
            title: attachmentCategoryLabels[a['Category']] ?? 'مرفق',
          ),
        ),
      );
    } else {
      launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    }
  }

  Future<void> _delete(Map<String, dynamic> a) async {
    final label = attachmentCategoryLabels[a['Category']] ?? 'المرفق';
    if (!await _confirmDelete(label)) return;
    final id = (a['AttachmentID'] as num?)?.toInt();
    if (id == null) return;
    final ok = await AttachmentService.delete(id);
    if (ok) {
      _snack('تم حذف المرفق');
      _load();
    } else {
      _snack('فشل حذف المرفق', error: true);
    }
  }

  String _sizeText(dynamic bytes) {
    final b = (bytes as num?)?.toInt() ?? 0;
    if (b <= 0) return '';
    if (b < 1024) return '$b بايت';
    if (b < 1024 * 1024) return '${(b / 1024).toStringAsFixed(0)} ك.ب';
    return '${(b / (1024 * 1024)).toStringAsFixed(1)} م.ب';
  }

  String _dateText(dynamic raw) {
    final s = (raw ?? '').toString();
    return s.length >= 10 ? s.substring(0, 10) : s;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Provider.of<ThemeProvider>(context).isDark;
    final bg = isDark ? const Color(0xFF0E1420) : const Color(0xFFF2F4F9);
    final card = isDark ? const Color(0xFF1A2438) : Colors.white;
    final text = isDark ? Colors.white : const Color(0xFF1F2937);
    final sub = isDark ? const Color(0xFF9DB0CC) : const Color(0xFF5A6B8A);

    final images = _items
        .where((a) => AttachmentService.isImage(a['ContentType']?.toString()))
        .toList();
    final files = _items
        .where((a) => !AttachmentService.isImage(a['ContentType']?.toString()))
        .toList();

    final presentCats = <String>{
      for (final a in _items) (a['Category'] ?? 'other').toString(),
    }.toList();

    bool inFilter(Map<String, dynamic> a) =>
        _filter == 'all' || a['Category'] == _filter;
    final shownImages = images.where(inFilter).toList();
    final shownFiles = files.where(inFilter).toList();

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: _navy,
        foregroundColor: Colors.white,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('المرفقات', style: TextStyle(fontSize: 16)),
            Text(widget.ownerName,
                style: const TextStyle(fontSize: 11, color: Colors.white70)),
          ],
        ),
        actions: [
          IconButton(
            onPressed: _add,
            icon: const Icon(Icons.add_rounded),
            tooltip: 'إضافة مرفق',
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        backgroundColor: _navy,
        foregroundColor: Colors.white,
        onPressed: _add,
        child: const Icon(Icons.add_rounded),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: _navy))
          : _items.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(32),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.folder_open_rounded, size: 56, color: sub),
                        const SizedBox(height: 14),
                        Text('لا توجد مرفقات بعد',
                            style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.bold,
                                color: text)),
                        const SizedBox(height: 6),
                        Text(
                          'اضغط علامة الإضافة لرفع أول مستند: شهادة ميلاد، بطاقة، عقد، أو غيرها.',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 12, color: sub),
                        ),
                      ],
                    ),
                  ),
                )
              : ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    // شريط الملخص
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 12),
                      decoration: BoxDecoration(
                        color: card,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceAround,
                        children: [
                          _summaryStat('الكل', _items.length, text, sub),
                          _summaryStat('صور', images.length, text, sub),
                          _summaryStat('ملفات', files.length, text, sub),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    // رقائق التصنيفات
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          _chip('all', 'الكل', _items.length, isDark),
                          ...presentCats.map((c) => _chip(
                                c,
                                attachmentCategoryLabels[c] ?? c,
                                _items
                                    .where((a) => a['Category'] == c)
                                    .length,
                                isDark,
                              )),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                    if (shownImages.isNotEmpty) ...[
                      _sectionTitle('الصور', text),
                      const SizedBox(height: 10),
                      GridView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 3,
                          crossAxisSpacing: 10,
                          mainAxisSpacing: 10,
                        ),
                        itemCount: shownImages.length,
                        itemBuilder: (context, i) {
                          final a = shownImages[i];
                          final url = a['viewUrl']?.toString();
                          return GestureDetector(
                            onTap: () => _open(a),
                            onLongPress: () => _delete(a),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: Stack(
                                fit: StackFit.expand,
                                children: [
                                  Container(color: _navy.withOpacity(0.08)),
                                  if (url != null)
                                    Image.network(
                                      url,
                                      fit: BoxFit.cover,
                                      errorBuilder: (_, __, ___) =>
                                          const Icon(Icons.image_rounded,
                                              color: _navy, size: 30),
                                    ),
                                  Positioned(
                                    left: 0,
                                    right: 0,
                                    bottom: 0,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 6, vertical: 3),
                                      color: Colors.black.withOpacity(0.55),
                                      child: Text(
                                        attachmentCategoryLabels[
                                                a['Category']] ??
                                            'صورة',
                                        style: const TextStyle(
                                            fontSize: 10,
                                            color: Colors.white,
                                            fontWeight: FontWeight.w600),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        textAlign: TextAlign.center,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                      const SizedBox(height: 20),
                    ],
                    if (shownFiles.isNotEmpty) ...[
                      _sectionTitle('المستندات', text),
                      const SizedBox(height: 10),
                      ...shownFiles.map((a) => Container(
                            margin: const EdgeInsets.only(bottom: 10),
                            decoration: BoxDecoration(
                              color: card,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Material(
                              type: MaterialType.transparency,
                              child: ListTile(
                                leading: Container(
                                  width: 44,
                                  height: 44,
                                  decoration: BoxDecoration(
                                    color: _red.withOpacity(0.10),
                                    borderRadius: BorderRadius.circular(11),
                                  ),
                                  child: const Icon(
                                      Icons.picture_as_pdf_rounded,
                                      color: _red,
                                      size: 22),
                                ),
                                title: Text(
                                  attachmentCategoryLabels[a['Category']] ??
                                      'مستند',
                                  style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.bold,
                                      color: text),
                                ),
                                subtitle: Text(
                                  [
                                    if ((a['FileName'] ?? '')
                                        .toString()
                                        .isNotEmpty)
                                      a['FileName'].toString(),
                                    if (_dateText(a['UploadDate']).isNotEmpty)
                                      _dateText(a['UploadDate']),
                                    if (_sizeText(a['FileSize']).isNotEmpty)
                                      _sizeText(a['FileSize']),
                                  ].join(' • '),
                                  style: TextStyle(fontSize: 11, color: sub),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                trailing: IconButton(
                                  icon: const Icon(
                                      Icons.delete_outline_rounded,
                                      color: _red,
                                      size: 21),
                                  onPressed: () => _delete(a),
                                ),
                                onTap: () => _open(a),
                              ),
                            ),
                          )),
                    ],
                    if (shownImages.isEmpty && shownFiles.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 24),
                        child: Text(
                          'لا توجد عناصر في هذا التصنيف',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 13, color: sub),
                        ),
                      ),
                    const SizedBox(height: 70),
                  ],
                ),
    );
  }

  Widget _summaryStat(String label, int value, Color text, Color sub) {
    return Column(
      children: [
        Text('$value',
            style: TextStyle(
                fontSize: 18, fontWeight: FontWeight.w800, color: text)),
        Text(label, style: TextStyle(fontSize: 11, color: sub)),
      ],
    );
  }

  Widget _chip(String key, String label, int count, bool isDark) {
    final selected = _filter == key;
    return Padding(
      padding: const EdgeInsets.only(left: 8),
      child: ChoiceChip(
        label: Text('$label ($count)'),
        selected: selected,
        onSelected: (_) => setState(() => _filter = key),
        selectedColor: _navy,
        labelStyle: TextStyle(
          color: selected
              ? Colors.white
              : (isDark ? Colors.white70 : const Color(0xFF33415E)),
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
        backgroundColor: isDark ? const Color(0xFF1A2438) : Colors.white,
        side: BorderSide(
            color: selected ? _navy : const Color(0xFFD7DEEB)),
      ),
    );
  }

  Widget _sectionTitle(String title, Color text) {
    return Row(
      children: [
        Container(
          width: 4,
          height: 18,
          decoration: BoxDecoration(
            color: _gold,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 8),
        Text(title,
            style: TextStyle(
                fontSize: 15, fontWeight: FontWeight.bold, color: text)),
      ],
    );
  }
}

class _FullImagePage extends StatelessWidget {
  final String url;
  final String title;

  const _FullImagePage({required this.url, required this.title});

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
