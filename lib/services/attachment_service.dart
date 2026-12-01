import 'dart:io';

import 'package:http/http.dart' as http;

import 'api_service.dart';

/// ═══════════════════════════════════════════════════════════════
/// 📎 خدمة المرفقات — صور ومستندات الأطفال والموظفين
///    الرفع مباشرة إلى Cloudflare R2 برابط موقّع من الخادم،
///    والخادم يحفظ مرجع الملف فقط.
/// ═══════════════════════════════════════════════════════════════
class AttachmentService {
  /// جلب مرفقات جهة (طفل/موظف) — كل مرجع معه رابط عرض صالح ساعة
  static Future<List<dynamic>> list(String ownerType, int ownerId) async {
    try {
      final res = await ApiService.get(
          'attachments?ownerType=$ownerType&ownerId=$ownerId');
      if (res is Map && res['success'] == true) {
        return (res['data'] as List?) ?? [];
      }
      if (res is List) return res;
      return [];
    } catch (e) {
      return [];
    }
  }

  /// رفع ملف كامل: رابط موقّع ← رفع مباشر إلى R2 ← حفظ المرجع
  /// يعيد بيانات المرفق المحفوظ أو null عند الفشل
  static Future<Map<String, dynamic>?> uploadFile({
    required String ownerType,
    required int ownerId,
    required String category,
    required String filePath,
    required String fileName,
    required String contentType,
    String? uploadedBy,
  }) async {
    try {
      final bytes = await File(filePath).readAsBytes();

      final presign = await ApiService.post('attachments/presign', {
        'ownerType': ownerType,
        'ownerId': ownerId,
        'category': category,
        'contentType': contentType,
      });
      if (presign is! Map || presign['success'] != true) return null;
      final data = presign['data'];
      if (data is! Map) return null;
      final uploadUrl = data['uploadUrl']?.toString();
      final objectKey = data['objectKey']?.toString();
      if (uploadUrl == null || objectKey == null) return null;

      final put = await http.put(
        Uri.parse(uploadUrl),
        headers: {'Content-Type': contentType},
        body: bytes,
      );
      if (put.statusCode != 200) return null;

      final saved = await ApiService.post('attachments', {
        'ownerType': ownerType,
        'ownerId': ownerId,
        'category': category,
        'objectKey': objectKey,
        'fileName': fileName,
        'contentType': contentType,
        'fileSize': bytes.length,
        'uploadedBy': uploadedBy,
      });
      if (saved is Map && saved['success'] == true) {
        return Map<String, dynamic>.from(saved['data'] ?? {});
      }
      return null;
    } catch (e) {
      return null;
    }
  }

  /// روابط الصور الشخصية لمجموعة جهات في طلب واحد — لاستخدام القوائم
  static Future<Map<int, String>> photosFor(
      String ownerType, List<int> ids) async {
    if (ids.isEmpty) return {};
    try {
      final res = await ApiService.get(
          'attachments/photos?ownerType=$ownerType&ids=${ids.join(',')}');
      if (res is Map && res['success'] == true && res['data'] is Map) {
        final out = <int, String>{};
        (res['data'] as Map).forEach((k, v) {
          final id = int.tryParse(k.toString());
          if (id != null && v != null) out[id] = v.toString();
        });
        return out;
      }
      return {};
    } catch (e) {
      return {};
    }
  }

  /// حذف مرفق (ملفه ومرجعه)
  static Future<bool> delete(int attachmentId) async {
    try {
      final res = await ApiService.delete('attachments/$attachmentId');
      return res is Map && res['success'] == true;
    } catch (e) {
      return false;
    }
  }

  /// نوع المحتوى من امتداد الملف
  static String contentTypeFor(String path) {
    final lower = path.toLowerCase();
    if (lower.endsWith('.png')) return 'image/png';
    if (lower.endsWith('.webp')) return 'image/webp';
    if (lower.endsWith('.pdf')) return 'application/pdf';
    return 'image/jpeg';
  }

  static bool isImage(String? contentType) =>
      contentType != null && contentType.startsWith('image/');
}
