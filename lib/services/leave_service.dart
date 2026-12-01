import 'api_service.dart';

/// ═══════════════════════════════════════════════════════════════
/// 🌴 خدمة الإجازات والأرصدة — واجهة /api/leaves في الخادم.
///    المدة يحسبها الخادم بأيام العمل فقط، والاعتماد لمدير
///    فرع الموظف والأدمن، والمستخدم يزداد عند الاعتماد فقط.
/// ═══════════════════════════════════════════════════════════════
class LeaveService {
  /// استخراج رسالة الخادم العربية من استثناء ApiService
  static String errorMessage(Object e) {
    final s = e.toString();
    final match = RegExp(r'"message"\s*:\s*"([^"]+)"').firstMatch(s);
    if (match != null) return match.group(1)!;
    return 'حدث خطأ — تحقق من الاتصال وحاول مجددًا';
  }

  static List<Map<String, dynamic>> _list(dynamic res) {
    final data = (res as Map)['data'];
    if (data is List) {
      return data.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    }
    return [];
  }

  // ── الأنواع ────────────────────────────────────────────────
  static Future<List<Map<String, dynamic>>> types() async =>
      _list(await ApiService.get('leaves/types'));

  static Future<void> createType(Map<String, dynamic> body) async {
    await ApiService.post('leaves/types', body);
  }

  static Future<void> updateType(int id, Map<String, dynamic> body) async {
    await ApiService.put('leaves/types/$id', body);
  }

  // ── الأرصدة ────────────────────────────────────────────────
  static Future<List<Map<String, dynamic>>> myBalances(
          int empId, int year) async =>
      _list(await ApiService.get('leaves/balances/mine?empId=$empId&year=$year'));

  static Future<List<Map<String, dynamic>>> allBalances(int year,
          {int? branchId}) async =>
      _list(await ApiService.get(
          'leaves/balances?year=$year${branchId != null ? '&branchId=$branchId' : ''}'));

  static Future<void> adjustBalance(Map<String, dynamic> body) async {
    await ApiService.put('leaves/balances', body);
  }

  static Future<Map<String, dynamic>> rollover(int fromYear, String byName,
      {List<int>? empIds, int minServiceMonths = 0}) async {
    final res = await ApiService.post('leaves/rollover', {
      'fromYear': fromYear,
      'byName': byName,
      'minServiceMonths': minServiceMonths,
      if (empIds != null && empIds.isNotEmpty) 'empIds': empIds,
    });
    return Map<String, dynamic>.from(res as Map);
  }

  // ── الطلبات ────────────────────────────────────────────────
  static Future<Map<String, dynamic>> createRequest(
      Map<String, dynamic> body) async {
    final res = await ApiService.post('leaves/requests', body);
    return Map<String, dynamic>.from(res as Map);
  }

  static Future<List<Map<String, dynamic>>> myRequests(int empId) async =>
      _list(await ApiService.get('leaves/requests/mine?empId=$empId'));

  static Future<List<Map<String, dynamic>>> requests(
      {String status = 'pending', int? viewerUserId}) async {
    var url = 'leaves/requests?status=$status';
    if (viewerUserId != null) url += '&viewerUserId=$viewerUserId';
    return _list(await ApiService.get(url));
  }

  static Future<void> decide(int id, String status, String byName,
      {int? deciderUserId}) async {
    await ApiService.post('leaves/requests/$id/decide', {
      'status': status,
      'byName': byName,
      if (deciderUserId != null) 'deciderUserId': deciderUserId,
    });
  }

  static Future<void> cancel(int id, int empId) async {
    await ApiService.post('leaves/requests/$id/cancel', {'empId': empId});
  }
}

/// أسماء حالات طلب الإجازة
const leaveStatusLabels = {
  'pending': 'قيد الانتظار',
  'approved': 'معتمدة',
  'rejected': 'مرفوضة',
  'cancelled': 'ملغاة',
};
