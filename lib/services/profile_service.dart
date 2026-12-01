import 'api_service.dart';

/// ═══════════════════════════════════════════════════════════════
/// 👤 خدمة «ملفي» — واجهة /api/profile في الخادم.
///    بيانات الموظف الخاصة به وحده: أرصدته وحضوره وآخر
///    مرتب محسوب له ومكافآته وسلفه. قراءة فقط.
/// ═══════════════════════════════════════════════════════════════
class ProfileService {
  /// حضور شهر بعينه — لشاشة «سجل حضوري الكامل»
  static Future<Map<String, dynamic>> attendance(
      int empId, int year, int month) async {
    final res = await ApiService.get(
        'profile/attendance?empId=$empId&year=$year&month=$month');
    return Map<String, dynamic>.from((res as Map)['data'] as Map);
  }

  static String errorMessage(Object e) {
    final s = e.toString();
    final match = RegExp(r'"message"\s*:\s*"([^"]+)"').firstMatch(s);
    if (match != null) return match.group(1)!;
    return 'حدث خطأ — تحقق من الاتصال وحاول مجددًا';
  }

  static Future<Map<String, dynamic>> myProfile(int empId) async {
    final res = await ApiService.get('profile/me?empId=$empId');
    return Map<String, dynamic>.from((res as Map)['data'] as Map);
  }
}
