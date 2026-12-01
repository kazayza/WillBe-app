import 'dart:math';

import 'package:shared_preferences/shared_preferences.dart';

import 'api_service.dart';

/// ═══════════════════════════════════════════════════════════════
/// 🕐 خدمة الحضور والانصراف — واجهة /api/checkin في الخادم.
///    معرّف الجهاز: رقم عشوائي يُولّد مرة واحدة ويُحفظ على الهاتف،
///    ويربطه الخادم بالموظف عند أول تسجيل ناجح.
/// ═══════════════════════════════════════════════════════════════
class CheckinService {
  static Future<String> deviceId() async {
    final prefs = await SharedPreferences.getInstance();
    var id = prefs.getString('willbe_device_id');
    if (id == null || id.isEmpty) {
      final rnd = Random.secure();
      id = List.generate(16, (_) => rnd.nextInt(256))
          .map((b) => b.toRadixString(16).padLeft(2, '0'))
          .join();
      await prefs.setString('willbe_device_id', id);
    }
    return id;
  }

  /// استخراج رسالة الخادم العربية من استثناء ApiService
  static String errorMessage(Object e) {
    final s = e.toString();
    final match = RegExp(r'"message"\s*:\s*"([^"]+)"').firstMatch(s);
    if (match != null) return match.group(1)!;
    return 'حدث خطأ — تحقق من الاتصال وحاول مجددًا';
  }

  static Future<Map<String, dynamic>> status(int empId) async {
    final dev = await deviceId();
    final res = await ApiService.get('checkin/status?empId=$empId&deviceId=$dev');
    return Map<String, dynamic>.from(res['data'] as Map);
  }

  static Future<Map<String, dynamic>> checkIn(
      int empId, double? lat, double? lng) async {
    final dev = await deviceId();
    final res = await ApiService.post('checkin/in', {
      'empId': empId,
      'deviceId': dev,
      'lat': lat,
      'lng': lng,
    });
    return Map<String, dynamic>.from(res as Map);
  }

  static Future<Map<String, dynamic>> checkOut(
      int empId, double? lat, double? lng) async {
    final dev = await deviceId();
    final res = await ApiService.post('checkin/out', {
      'empId': empId,
      'deviceId': dev,
      'lat': lat,
      'lng': lng,
    });
    return Map<String, dynamic>.from(res as Map);
  }

  // ── إعدادات الفروع والعطلات (الأدمن) ─────────────────────────
  static Future<List<Map<String, dynamic>>> branchesSettings() async {
    final res = await ApiService.get('checkin/branches-settings');
    final data = res['data'];
    if (data is List) {
      return data.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    }
    return [];
  }

  static Future<void> updateBranchSettings(
      int branchId, Map<String, dynamic> body) async {
    await ApiService.put('checkin/branches/$branchId/settings', body);
  }

  static Future<List<Map<String, dynamic>>> holidays() async {
    final res = await ApiService.get('checkin/holidays');
    final data = res['data'];
    if (data is List) {
      return data.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    }
    return [];
  }

  static Future<void> addHoliday(String date, String name,
      {String? byName}) async {
    await ApiService.post('checkin/holidays', {
      'date': date,
      'name': name,
      'byName': byName,
    });
  }

  static Future<void> deleteHoliday(int id, {String? byName}) async {
    final q = byName == null ? '' : '?byName=${Uri.encodeComponent(byName)}';
    await ApiService.delete('checkin/holidays/$id$q');
  }

  // ── طلبات الأذونات ───────────────────────────────────────────
  static Future<void> createPermission(Map<String, dynamic> body) async {
    await ApiService.post('checkin/permissions', body);
  }

  static Future<List<Map<String, dynamic>>> myPermissions(int empId) async {
    final res = await ApiService.get('checkin/permissions/mine?empId=$empId');
    final data = res['data'];
    if (data is List) {
      return data.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    }
    return [];
  }

  static Future<List<Map<String, dynamic>>> permissions(
      {String status = 'pending', int? viewerUserId}) async {
    final scope =
        viewerUserId != null ? '&viewerUserId=$viewerUserId' : '';
    final res =
        await ApiService.get('checkin/permissions?status=$status$scope');
    final data = res['data'];
    if (data is List) {
      return data.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    }
    return [];
  }

  static Future<void> decidePermission(
      int id, String status, String byName,
      {int? deciderUserId}) async {
    await ApiService.post('checkin/permissions/$id/decide', {
      'status': status,
      'byName': byName,
      if (deciderUserId != null) 'deciderUserId': deciderUserId,
    });
  }

  // ── عرض اليوم والتسجيل اليدوي (المدير) ───────────────────────
  static Future<Map<String, dynamic>> day(int branchId, String date) async {
    final res = await ApiService.get('checkin/day?branchId=$branchId&date=$date');
    return Map<String, dynamic>.from(res['data'] as Map);
  }

  static Future<void> manualEntry(Map<String, dynamic> body) async {
    await ApiService.post('checkin/manual', body);
  }

  // ── حقوق الحضور (الأدمن) ─────────────────────────────────────
  static Future<Map<String, dynamic>> rights(int empId) async {
    final res = await ApiService.get('checkin/employees/$empId/rights');
    return Map<String, dynamic>.from(res['data'] as Map);
  }

  static Future<void> updateRights(int empId, Map<String, dynamic> body) async {
    await ApiService.put('checkin/employees/$empId/rights', body);
  }
}
