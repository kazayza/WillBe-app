import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/foundation.dart';

class ApiService {
  // الرابط الأساسي
  static const String baseUrl = "https://willbee-backend.vercel.app/api";

  // ==================== HEADERS ====================
  /// توكن الجلسة المحفوظ مع بيانات الدخول (يُستخدم في ترويسة التفويض)
  static Future<String?> _storedToken() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString('user_data');
      if (raw == null) return null;
      final decoded = jsonDecode(raw);
      final t = decoded is Map ? decoded['token'] : null;
      return (t is String && t.isNotEmpty) ? t : null;
    } catch (_) {
      return null;
    }
  }

  /// ترويسة التفويض وحدها — للخدمات التي تبني طلباتها بنفسها
  static Future<Map<String, String>> authHeader() async {
    final t = await _storedToken();
    return t == null ? {} : {"Authorization": "Bearer $t"};
  }

  static Future<Map<String, String>> _getHeaders() async {
    return {
      "Content-Type": "application/json",
      "Accept": "application/json",
      ...await authHeader(),
    };
  }

  // ==================== AUTH ====================

  /// تسجيل الدخول
  static Future<Map<String, dynamic>> login(String username, String password) async {
    final url = Uri.parse('$baseUrl/users/login');

    try {
      final response = await http.post(
        url,
        headers: await _getHeaders(),
        body: jsonEncode({
          "UserName": username,
          "Password": password,
        }),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('user_data', jsonEncode(data));
        return data;
      } else {
        throw Exception(jsonDecode(response.body)['message'] ?? 'فشل الدخول');
      }
    } catch (e) {
      throw Exception('خطأ في الاتصال: $e');
    }
  }

  // ==================== GENERIC METHODS ====================

  /// GET Request
  static Future<dynamic> get(String endpoint) async {
    final url = Uri.parse('$baseUrl/$endpoint');

    try {
      final response = await http.get(url, headers: await _getHeaders());

      if (response.statusCode == 200) {
        return jsonDecode(response.body);
      } else {
        throw Exception('Error ${response.statusCode}: ${response.body}');
      }
    } catch (e) {
      debugPrint('GET Error [$endpoint]: $e');
      throw Exception('Network Error: $e');
    }
  }

  /// POST Request
  static Future<dynamic> post(String endpoint, Map<String, dynamic> data) async {
    final url = Uri.parse('$baseUrl/$endpoint');

    try {
      final response = await http.post(
        url,
        headers: await _getHeaders(),
        body: jsonEncode(data),
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        return jsonDecode(response.body);
      } else {
        throw Exception('Error ${response.statusCode}: ${response.body}');
      }
    } catch (e) {
      debugPrint('POST Error [$endpoint]: $e');
      throw Exception('Network Error: $e');
    }
  }

  /// PUT Request
  static Future<dynamic> put(String endpoint, Map<String, dynamic> data) async {
    final url = Uri.parse('$baseUrl/$endpoint');

    try {
      final response = await http.put(
        url,
        headers: await _getHeaders(),
        body: jsonEncode(data),
      );

      if (response.statusCode == 200) {
        return jsonDecode(response.body);
      } else {
        throw Exception('Error ${response.statusCode}: ${response.body}');
      }
    } catch (e) {
      debugPrint('PUT Error [$endpoint]: $e');
      throw Exception('Network Error: $e');
    }
  }

  /// DELETE Request (تدعم مع body أو بدون)
static Future<dynamic> delete(String endpoint, [Map<String, dynamic>? body]) async {
  try {
    if (body != null && body.isNotEmpty) {
      // DELETE with body
      final request = http.Request('DELETE', Uri.parse('$baseUrl/$endpoint'));
      request.headers.addAll(await _getHeaders());
      request.body = jsonEncode(body);

      final streamedResponse = await request.send();
      final response = await http.Response.fromStream(streamedResponse);

      if (response.statusCode >= 200 && response.statusCode < 300) {
        if (response.body.isNotEmpty) {
          return jsonDecode(response.body);
        }
        return {'success': true};
      } else {
        final error = jsonDecode(response.body);
        throw Exception(error['message'] ?? 'Error ${response.statusCode}');
      }
    } else {
      // DELETE without body
      final url = Uri.parse('$baseUrl/$endpoint');
      final response = await http.delete(
        url,
        headers: await _getHeaders(),
      );

      if (response.statusCode >= 200 && response.statusCode < 300) {
        if (response.body.isNotEmpty) {
          return jsonDecode(response.body);
        }
        return {'success': true};
      } else {
        throw Exception('Error ${response.statusCode}: ${response.body}');
      }
    }
  } catch (e) {
    debugPrint('DELETE Error [$endpoint]: $e');
    rethrow;
  }
}

  // ==================== EXPENSES - المصروفات ====================

  /// جلب كل المصروفات
  static Future<List<dynamic>> getExpenses() async {
    try {
      final response = await get('expenses');
      if (response is List) {
        return response;
      } else if (response is Map && response['data'] != null) {
        return response['data'];
      }
      return [];
    } catch (e) {
      debugPrint('Error loading expenses: $e');
      throw Exception('فشل تحميل المصروفات: $e');
    }
  }

  /// جلب مصروف واحد بالـ ID
  static Future<Map<String, dynamic>> getExpenseById(int id) async {
    try {
      final response = await get('expenses/$id');
      return response;
    } catch (e) {
      debugPrint('Error loading expense: $e');
      throw Exception('فشل تحميل المصروف: $e');
    }
  }

  /// إضافة مصروف جديد
  static Future<dynamic> addExpense(Map<String, dynamic> data) async {
    try {
      final response = await post('expenses', data);
      return response;
    } catch (e) {
      debugPrint('Error adding expense: $e');
      throw Exception('فشل إضافة المصروف: $e');
    }
  }

  /// تعديل مصروف
  static Future<dynamic> updateExpense(int id, Map<String, dynamic> data) async {
    try {
      final response = await put('expenses/$id', data);
      return response;
    } catch (e) {
      debugPrint('Error updating expense: $e');
      throw Exception('فشل تعديل المصروف: $e');
    }
  }

  /// حذف مصروف
  static Future<dynamic> deleteExpense(int id) async {
    try {
      final response = await delete('expenses/$id');
      return response;
    } catch (e) {
      debugPrint('Error deleting expense: $e');
      throw Exception('فشل حذف المصروف: $e');
    }
  }

  // ==================== EXPENSE KINDS - أنواع المصروفات ====================

  /// جلب أنواع المصروفات ✅ تم التصحيح
  static Future<List<dynamic>> getExpenseKinds() async {
    try {
      final response = await get('expenses/kinds');  // ✅ الصح
      if (response is List) {
        return response;
      } else if (response is Map && response['data'] != null) {
        return response['data'];
      }
      return [];
    } catch (e) {
      debugPrint('Error loading expense kinds: $e');
      return [];
    }
  }

  // ==================== BRANCHES - الفروع ====================

  /// جلب الفروع ✅ تم التصحيح
  static Future<List<dynamic>> getBranches() async {
    try {
      final response = await get('expenses/branches');  // ✅ الصح
      if (response is List) {
        return response;
      } else if (response is Map && response['data'] != null) {
        return response['data'];
      }
      return [];
    } catch (e) {
      debugPrint('Error loading branches: $e');
      return [];
    }
  }

  // ==================== EMPLOYEES - الموظفين ====================

  /// جلب كل الموظفين
  static Future<List<dynamic>> getEmployees() async {
    try {
      final response = await get('employees');
      if (response is List) {
        return response;
      }
      return [];
    } catch (e) {
      debugPrint('Error loading employees: $e');
      return [];
    }
  }

  /// جلب موظف واحد بالـ ID
  static Future<Map<String, dynamic>> getEmployeeById(int id) async {
    try {
      final response = await get('employees/$id');
      return response;
    } catch (e) {
      debugPrint('Error loading employee: $e');
      throw Exception('فشل تحميل بيانات الموظف');
    }
  }

  // ==================== CHILDREN - الأطفال ====================

  /// جلب الملف المالي لطفل
  static Future<List<dynamic>> getChildFinance(int childId) async {
    try {
      final response = await get('child-finance/$childId');
      if (response is List) return response;
      return [response];
    } catch (e) {
      debugPrint('Error loading child finance: $e');
      return [];
    }
  }

  // ==================== TRANSLATION - الترجمة ====================

  /// ترجمة الأسماء (مجانية)
  static Future<String> translateName(String arabicText) async {
    if (arabicText.trim().isEmpty) return "";

    try {
      final url = Uri.parse(
        'https://api.mymemory.translated.net/get?q=$arabicText&langpair=ar|en',
      );

      final response = await http.get(url);

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return data['responseData']['translatedText'] ?? "";
      }
    } catch (e) {
      debugPrint("Translation Error: $e");
    }
    return "";
  }

// ==================== CHANGE PASSWORD ====================

  /// تغيير كلمة المرور
  static Future<Map<String, dynamic>> changePassword({
    required int userId,
    required String currentPassword,
    required String newPassword,
  }) async {
    try {
      final response = await post('users/change-password', {
        'userId': userId,
        'currentPassword': currentPassword,
        'newPassword': newPassword,
      });
      return response;
    } catch (e) {
      debugPrint('Error changing password: $e');
      throw Exception('فشل تغيير كلمة المرور');
    }
  }

  // ==================== FCM TOKEN ====================

  /// تحديث FCM Token للمستخدم
  static Future<void> updateFcmToken(int userId, String token) async {
    try {
      await post('users/update-fcm-token', {
        'userId': userId,
        'fcmToken': token,
      });
      debugPrint('FCM Token updated successfully');
    } catch (e) {
      debugPrint('Error updating FCM token: $e');
    }
  }

    // ==================== NOTIFICATIONS - الإشعارات ====================

  /// جلب إشعارات المستخدم
  static Future<List<dynamic>> getNotifications(int userId) async {
    try {
      final response = await get('notifications/$userId');
      if (response is List) {
        return response;
      }
      return [];
    } catch (e) {
      debugPrint('Error loading notifications: $e');
      return [];
    }
  }

  /// تعليم إشعار كمقروء
  static Future<void> markNotificationAsRead(int notificationId) async {
    try {
      await put('notifications/$notificationId/read', {});
    } catch (e) {
      debugPrint('Error marking notification as read: $e');
    }
  }

  /// تعليم كل الإشعارات كمقروءة
  static Future<void> markAllNotificationsAsRead(int userId) async {
    try {
      await put('notifications/$userId/read-all', {});
    } catch (e) {
      debugPrint('Error marking all notifications as read: $e');
    }
  }
  

// ==================== ESHRAF - الجزاءات والمكافآت ====================

/// جلب أنواع المعاملات (خصومات وإضافات)
static Future<List<dynamic>> getEshrafTypes() async {
  try {
    final response = await get('general/eshraf-types');
    if (response is List) {
      return response;
    }
    return [];
  } catch (e) {
    debugPrint('Error loading eshraf types: $e');
    return [];
  }
}

/// إضافة جزاء أو مكافأة جديدة
static Future<dynamic> addEshraf(Map<String, dynamic> data) async {
  try {
     // ✅ إضافة التوقيت المحلي
    data['localTime'] = DateTime.now().toIso8601String();

    final response = await post('eshraf', data);
    return response;
  } catch (e) {
    debugPrint('Error adding eshraf: $e');
    throw Exception('فشل إضافة المعاملة: $e');
  }
}

/// جلب سجل معاملات موظف (جزاءات ومكافآت)
static Future<List<dynamic>> getEmployeePenalties(int empId) async {
  try {
    final response = await get('eshraf/$empId');
    if (response is List) {
      return response;
    }
    return [];
  } catch (e) {
    debugPrint('Error loading employee penalties: $e');
    return [];
  }
}

  /// حذف معاملة
  static Future<void> deleteEshraf(int id) async {
    await delete('eshraf/$id');
  }

  /// تعديل معاملة
  static Future<void> updateEshraf(int id, Map<String, dynamic> data) async {
     // ✅ إضافة التوقيت المحلي
  data['localTime'] = DateTime.now().toIso8601String();
    await put('eshraf/$id', data);
  }

    // ==================== ESHRAF HISTORY ====================

  /// بحث في سجل الجزاءات والمكافآت
  static Future<List<dynamic>> searchEshraf({
    int? empId,
    DateTime? fromDate,
    DateTime? toDate,
    String? kind,
  }) async {
    String query = 'eshraf/search?'; // ✅ الرابط الجديد

    if (empId != null) query += 'empId=$empId&';
    if (fromDate != null) query += 'fromDate=${fromDate.toIso8601String()}&';
    if (toDate != null) query += 'toDate=${toDate.toIso8601String()}&';
    if (kind != null) query += 'kind=$kind&';

    try {
      final response = await get(query); // استخدام get الموجودة في الكلاس
      if (response is List) {
        return response;
      }
      return [];
    } catch (e) {
      debugPrint('Error searching eshraf: $e');
      throw Exception('فشل البحث في السجلات');
    }
  }
  
    /// تسجيل سلفة مع أقساطها
  
static Future<dynamic> addLoanWithInstallments({
  required int empId,
  required double loanAmount,
  required DateTime loanDate,  // ✅ DateTime مش String
  required String user,
  String? notes,
  required List<Map<String, dynamic>> installments,
}) async {
  return await post('eshraf/loan', {
    'empId': empId,
    'loanAmount': loanAmount,
    'loanDate': loanDate.toIso8601String(),  // ✅ هنا بنحولها لـ String
    'notes': notes ?? '',
    'user': user,
    'installments': installments,
    'localTime': DateTime.now().toIso8601String(),
  });
}
  
  /// جلب عدد الإشعارات غير المقروءة
  static Future<int> getUnreadNotificationsCount(int userId) async {
    try {
      final notifications = await getNotifications(userId);
      return notifications.where((n) => n['IsRead'] == false || n['IsRead'] == 0).length;
    } catch (e) {
      debugPrint('Error getting unread count: $e');
      return 0;
    }
  }

    // ==================== GENERIC PATCH ====================

  /// PATCH Request
  static Future<dynamic> patch(String endpoint, Map<String, dynamic> data) async {
    final url = Uri.parse('$baseUrl/$endpoint');

    try {
      final response = await http.patch(
        url,
        headers: await _getHeaders(),
        body: jsonEncode(data),
      );

      if (response.statusCode >= 200 && response.statusCode < 300) {
        return jsonDecode(response.body);
      } else {
        throw Exception('Error ${response.statusCode}: ${response.body}');
      }
    } catch (e) {
      debugPrint('PATCH Error [$endpoint]: $e');
      throw Exception('Network Error: $e');
    }
  }

  // ==================== INSTALLMENTS - الأقساط ====================

/// إنشاء أقساط جديدة
static Future<dynamic> createInstallments({
  required int financeId,
  required List<Map<String, dynamic>> installments,
  required String userAdd,
  required DateTime addTime,
}) async {
  try {
    final response = await post('child-payments/installments', {
      'financeId': financeId,
      'installments': installments,
      'userAdd': userAdd,
      'addTime': addTime.toIso8601String(),
    });
    return {'success': true, 'message': response['message'] ?? 'تم إنشاء الأقساط بنجاح'};
  } catch (e) {
    debugPrint('Error creating installments: $e');
    return {'success': false, 'message': 'فشل إنشاء الأقساط: $e'};
  }
}

/// جلب أقساط اشتراك معين
static Future<List<dynamic>> getInstallmentsByFinanceId(int financeId) async {
  try {
    final response = await get('child-payments/installments/$financeId');
    if (response is List) {
      return response;
    }
    return [];
  } catch (e) {
    debugPrint('Error loading installments: $e');
    return [];
  }
}

/// تعديل قسط
static Future<dynamic> updateInstallment({
  required int id,
  required double amount,
  required DateTime date,
  String? notes,
  required String userEdit,
  required DateTime editTime,
}) async {
  try {
    final response = await put('child-payments/installments/$id', {
      'amount': amount,
      'date': date.toIso8601String(),
      'notes': notes,
      'useredit': userEdit,
      'editTime': editTime.toIso8601String(),
    });
    return {'success': true, 'message': response['message'] ?? 'تم تعديل القسط بنجاح'};
  } catch (e) {
    debugPrint('Error updating installment: $e');
    return {'success': false, 'message': 'فشل تعديل القسط: $e'};
  }
}

/// حذف قسط
static Future<dynamic> deleteInstallment(int id) async {
  try {
    final response = await delete('child-payments/installments/$id');
    return {'success': true, 'message': response['message'] ?? 'تم حذف القسط بنجاح'};
  } catch (e) {
    debugPrint('Error deleting installment: $e');
    return {'success': false, 'message': 'فشل حذف القسط: $e'};
  }
}

/// حذف كل أقساط اشتراك معين
static Future<dynamic> deleteAllInstallments(int financeId) async {
  try {
    final response = await delete('child-payments/installments/finance/$financeId');
    return {'success': true, 'message': response['message'] ?? 'تم حذف الأقساط بنجاح'};
  } catch (e) {
    debugPrint('Error deleting all installments: $e');
    return {'success': false, 'message': 'فشل حذف الأقساط: $e'};
  }
}

/// تسجيل دفع قسط
static Future<dynamic> payInstallment({
  required int id,
  String? notes,
  required String userEdit,
  required DateTime editTime,
}) async {
  try {
    final response = await put('child-payments/pay/$id', {
      'notes': notes,
      'useredit': userEdit,
      'editTime': editTime.toIso8601String(),
    });
    return {'success': true, 'message': response['message'] ?? 'تم تسجيل الدفع بنجاح'};
  } catch (e) {
    debugPrint('Error paying installment: $e');
    return {'success': false, 'message': 'فشل تسجيل الدفع: $e'};
  }
}

// ==================== SUBSCRIPTION PAYMENT - تحصيل اشتراك الدراسة ====================

/// جلب بيانات اشتراك طفل مع الأقساط والمدفوعات
static Future<Map<String, dynamic>> getChildSubscriptionDetails({
  required int childId,
  required int sessionId,
  String type = 'study',
}) async {
  try {
    
    final response = await get('incomes/subscription/$childId/$sessionId/$type');
    return {
      'success': true,
      'data': response['data'],
    };
  } catch (e) {
    debugPrint('Error getting subscription details: $e');
    return {
      'success': false,
      'message': 'فشل جلب بيانات الاشتراك: $e',
    };
  }
}

/// تحصيل اشتراك دراسة (مع تحديث القسط لو موجود)
static Future<Map<String, dynamic>> addSubscriptionPayment({
  required double amount,
  required int childId,
  required int branchId,
  required int sessionId,  // ⭐ العام المالي
  int? kindId,
  String? receiptNo,
  String? notes,
  int? installmentId,
  required String userAdd,
  required DateTime addTime,
  required DateTime payDate,
}) async {
  try {
    final response = await post('incomes/subscription', {
      'amount': amount,
      'childId': childId,
      'branchId': branchId,
      'sessionId': sessionId,  // ⭐ العام المالي
      'kindId': kindId ?? 6,
      'receiptNo': receiptNo,
      'notes': notes,
      'installmentId': installmentId,
      'userAdd': userAdd,
      'addTime': addTime.toIso8601String(),
      'payDate': payDate.toIso8601String(),
    });
    return {
      'success': true,
      'message': response['message'] ?? 'تم التحصيل بنجاح',
      'id': response['id'],
    };
  } catch (e) {
    debugPrint('Error adding subscription payment: $e');
    return {
      'success': false,
      'message': 'فشل التحصيل: $e',
    };
  }
}

/// تحصيل إيراد عام (كورسات، أنشطة، مبيعات)
static Future<Map<String, dynamic>> addGeneralIncome({
  required double amount,
  required int childId,
  required int branchId,
  required int kindId,
  int? sessionId,
  String? receiptNo,
  String? notes,
  required String userAdd,
  required DateTime addTime,
  required DateTime payDate,
  int? variantId, // 📦 متغير الصنف المباع (ربط المخزون)
  int? qty,       // 📦 الكمية المباعة
  double? unitPrice, // 🧾 سعر وحدة البيع (لبناء بيع آجل بإجمالي صحيح)
}) async {
  try {
    final response = await post('incomes/general', {
      'amount': amount,
      'childId': childId,
      'branchId': branchId,
      'kindId': kindId,
      'sessionId': sessionId,
      'receiptNo': receiptNo,
      'notes': notes,
      'userAdd': userAdd,
      'addTime': addTime.toIso8601String(),
      'payDate': payDate.toIso8601String(),
      if (variantId != null) 'variantId': variantId,
      if (qty != null) 'qty': qty,
      if (unitPrice != null) 'unitPrice': unitPrice,
    });
    return {
      'success': true,
      'message': response['message'] ?? 'تم التحصيل بنجاح',
      'id': response['id'],
      'freeApplied': response['freeApplied'] == true,
      'saleId': response['saleId'],
      'saleTotal': (response['saleTotal'] as num?)?.toDouble(),
      'saleRemaining': (response['saleRemaining'] as num?)?.toDouble(),
    };
  } catch (e) {
    debugPrint('Error adding general income: $e');
    return {
      'success': false,
      'message': 'فشل التحصيل: $e',
    };
  }
}

/// فحص تكرار رقم الإيصال الورقي قبل التحصيل (تنبيه لا منع)
static Future<Map<String, dynamic>> checkReceiptNumber(String receiptNo) async {
  try {
    final response = await get(
        'incomes/receipt-check?receiptNo=${Uri.encodeQueryComponent(receiptNo)}');
    if (response is Map) {
      return {
        'exists': response['exists'] == true,
        'datePay': response['datePay'],
        'childName': response['childName'],
      };
    }
    return {'exists': false};
  } catch (e) {
    debugPrint('Error checking receipt: $e');
    return {'exists': false};
  }
}

// ==================== INCOMES - الإيرادات ====================

/// جلب كل الإيرادات
static Future<List<dynamic>> getAllIncomes() async {
  try {
    final response = await get('incomes');
    if (response is List) return response;
    return [];
  } catch (e) {
    debugPrint('Error loading incomes: $e');
    return [];
  }
}

/// فلترة الإيرادات
static Future<List<dynamic>> filterIncomes({
  int? sessionId,
  int? branchId,
  int? kindId,
  int? childId,
  DateTime? fromDate,
  DateTime? toDate,
}) async {
  String query = 'incomes/filter?';
  if (sessionId != null) query += 'sessionId=$sessionId&';
  if (branchId != null) query += 'branchId=$branchId&';
  if (kindId != null) query += 'kindId=$kindId&';
  if (childId != null) query += 'childId=$childId&';
  if (fromDate != null) query += 'fromDate=${fromDate.toIso8601String()}&';
  if (toDate != null) query += 'toDate=${toDate.toIso8601String()}&';

  try {
    final response = await get(query);
    if (response is List) return response;
    return [];
  } catch (e) {
    debugPrint('Error filtering incomes: $e');
    return [];
  }
}

/// تعديل إيراد (يعيده الخادم إلى قائمة المراجعة تلقائيًا)
static Future<Map<String, dynamic>> updateIncome({
  required int id,
  required double amount,
  required int childId,
  required int branchId,
  required int kindId,
  int? sessionId,
  String? receiptNo,
  String? notes,
  required DateTime payDate,
  required String useredit,
  int? variantId, // 📦 عند غيابه يبقي الخادم أثر المخزون كما هو (وضع الحفاظ)
  int? qty,
}) async {
  try {
    final response = await put('incomes/$id', {
      'amount': amount,
      'childId': childId,
      'branchId': branchId,
      'kindId': kindId,
      'sessionId': sessionId,
      'receiptNo': receiptNo,
      'notes': notes,
      'payDate': payDate.toIso8601String(),
      'useredit': useredit,
      'editTime': DateTime.now().toIso8601String(),
      if (variantId != null) 'variantId': variantId,
      if (qty != null) 'qty': qty,
    });
    return {
      'success': true,
      'message': response['message'] ?? 'تم التعديل بنجاح',
    };
  } catch (e) {
    debugPrint('Error updating income: $e');
    return {
      'success': false,
      'message': 'فشل التعديل: $e',
    };
  }
}

/// إيرادات بانتظار المراجعة مع فلاتر البحث
static Future<List<dynamic>> getPendingReviewIncomes({
  String? childQuery,
  String? receiptNo,
  DateTime? fromDate,
  DateTime? toDate,
  int? branchId,
  int? kindId,
}) async {
  String query = 'incomes/pending-review?';
  if (childQuery != null && childQuery.isNotEmpty) {
    query += 'q=${Uri.encodeQueryComponent(childQuery)}&';
  }
  if (receiptNo != null && receiptNo.isNotEmpty) {
    query += 'receiptNo=${Uri.encodeQueryComponent(receiptNo)}&';
  }
  if (fromDate != null) query += 'fromDate=${fromDate.toIso8601String()}&';
  if (toDate != null) query += 'toDate=${toDate.toIso8601String()}&';
  if (branchId != null) query += 'branchId=$branchId&';
  if (kindId != null) query += 'kindId=$kindId&';
  try {
    final response = await get(query);
    if (response is List) return response;
    return [];
  } catch (e) {
    debugPrint('Error loading pending incomes: $e');
    return [];
  }
}

/// اعتماد مراجعة إيراد (done=true) أو إعادته للانتظار (done=false)
static Future<Map<String, dynamic>> reviewIncome(int id,
    {bool done = true}) async {
  try {
    final response = await post('incomes/$id/review', {'done': done ? 1 : 0});
    return {
      'success': response['success'] == true,
      'message': response['message'] ?? '',
    };
  } catch (e) {
    debugPrint('Error reviewing income: $e');
    return {'success': false, 'message': 'فشل المراجعة: $e'};
  }
}

/// مراجعة جماعية
static Future<Map<String, dynamic>> reviewIncomesBulk(List<int> ids) async {
  try {
    final response = await post('incomes/review-bulk', {'ids': ids});
    return {
      'success': response['success'] == true,
      'message': response['message'] ?? '',
    };
  } catch (e) {
    debugPrint('Error bulk reviewing: $e');
    return {'success': false, 'message': 'فشل المراجعة الجماعية: $e'};
  }
}

/// حذف إيراد
static Future<Map<String, dynamic>> deleteIncome(int id) async {
  try {
    final response = await delete('incomes/$id');
    return {
      'success': true,
      'message': response['message'] ?? 'تم الحذف بنجاح',
    };
  } catch (e) {
    debugPrint('Error deleting income: $e');
    return {
      'success': false,
      'message': 'فشل الحذف: $e',
    };
  }
}
   // ==================== CLASSES & ASSIGNMENT - الفصول والتوزيع ====================

/// 1. جلب لوحة تحكم الفصول (داشبورد)
static Future<List<dynamic>> getClassesDashboard(int branchId) async {
  try {
    final response = await get('classes/dashboard?branchId=$branchId');
    
    // ✅ التعامل مع الـ Response الجديد
    if (response is Map && response['success'] == true) {
      return response['data'] ?? [];
    }
    // للتوافق مع القديم لو رجع List مباشرة
    if (response is List) return response;
    
    return [];
  } catch (e) {
    debugPrint('Error loading classes dashboard: $e');
    throw Exception('فشل تحميل بيانات الفصول: $e');
  }
}

/// 2. تسكين أو نقل طالب
static Future<Map<String, dynamic>> assignStudentToClass({
  required int childId,
  required int classId,
  String? notes,
  int? sessionId,
  String? activityKind,
  required String userAdd,
}) async {
  try {
    final response = await post('classes/assign-student', {
      'childId': childId,
      'classId': classId,
      'notes': notes,
      'sessionId': sessionId,
      'activityKind': activityKind ?? 'دراسة',
      'userAdd': userAdd,
    });
    return {
      'success': response['success'] ?? true,
      'message': response['message'] ?? 'تم التسكين بنجاح',
    };
  } catch (e) {
    debugPrint('Error assigning student: $e');
    rethrow;
  }
}

/// 3. تعيين مدرس لفصل
static Future<Map<String, dynamic>> assignTeacherToClass({
  required int classId,
  required int empId,
  String? notes,
  required String userAdd,
}) async {
  try {
    final response = await post('classes/assign-teacher', {
      'classId': classId,
      'empId': empId,
      'notes': notes,
      'userAdd': userAdd,
    });
    return {
      'success': response['success'] ?? true,
      'message': response['message'] ?? 'تم تعيين المدرس بنجاح',
    };
  } catch (e) {
    debugPrint('Error assigning teacher: $e');
    rethrow;
  }
}

/// 4. إلغاء تكليف مدرس ✅ (Route جديد)
static Future<Map<String, dynamic>> removeTeacherFromClass(int assignId) async {
  try {
    final response = await patch('classes/teacher/$assignId/deactivate', {});
    return {
      'success': response['success'] ?? true,
      'message': response['message'] ?? 'تم إلغاء التكليف',
    };
  } catch (e) {
    debugPrint('Error removing teacher: $e');
    rethrow;
  }
}

/// 5. جلب الأطفال غير المسكنين
static Future<List<dynamic>> getUnassignedChildren(int branchId, {String? activityKind}) async {
  try {
    final activityQuery = activityKind != null ? '&activityKind=${Uri.encodeComponent(activityKind)}' : '';
    final response = await get('classes/unassigned?branchId=$branchId$activityQuery');
    
    // ✅ التعامل مع الـ Response الجديد
    if (response is Map && response['success'] == true) {
      return response['data'] ?? [];
    }
    if (response is List) return response;
    
    return [];
  } catch (e) {
    debugPrint('Error loading unassigned children: $e');
    return [];
  }
}

/// 5ب. بحث الأطفال داخل فرع بالاسم أو الهاتف (مع أماكن التسكين الحالية)
static Future<List<dynamic>> searchClassChildren(int branchId, String q) async {
  try {
    final response = await get('classes/search-children?branchId=$branchId&q=${Uri.encodeComponent(q)}');
    if (response is Map && response['success'] == true) {
      return response['data'] ?? [];
    }
    if (response is List) return response;
    return [];
  } catch (e) {
    debugPrint('Error searching children: $e');
    return [];
  }
}

/// 5ج. سجل فصول طفل واحد (كل حركاته بتواريخها)
static Future<List<dynamic>> getChildClassHistory(int childId) async {
  try {
    final response = await get('classes/child-history/$childId');
    if (response is Map && response['success'] == true) {
      return response['data'] ?? [];
    }
    if (response is List) return response;
    return [];
  } catch (e) {
    debugPrint('Error fetching child class history: $e');
    return [];
  }
}

/// 6. إضافة فصل جديد ✅ (Route جديد)
static Future<Map<String, dynamic>> addClass({
  required String className,
  required int branchId,
  required int capacity,
  String? notes,
  required String userAdd,
  int? levelId,
}) async {
  try {
    // ✅ الـ Route اتغير من 'classes/add' إلى 'classes/'
    final response = await post('classes', {
      'className': className,
      'branchId': branchId,
      'capacity': capacity,
      'notes': notes,
      'userAdd': userAdd,
      'levelId': levelId,
    });
    return {
      'success': response['success'] ?? true,
      'message': response['message'] ?? 'تم إضافة الفصل بنجاح',
      'classId': response['classId'],
    };
  } catch (e) {
    debugPrint('Error adding class: $e');
    rethrow;
  }
}

/// جلب قائمة أنواع الأنشطة (دراسة + أنشطة) 🆕
static Future<List<dynamic>> getClassActivities() async {
  try {
    final response = await get('classes/activities');
    if (response is Map && response['success'] == true) {
      return response['data'] ?? [];
    }
    if (response is List) return response;
    return [];
  } catch (e) {
    debugPrint('Error loading class activities: $e');
    return [];
  }
}

/// جلب قائمة أنواع الفصول (المستويات) مرتبة
static Future<List<dynamic>> getClassLevels() async {
  try {
    final response = await get('classes/levels');
    if (response is Map && response['success'] == true) {
      return response['data'] ?? [];
    }
    if (response is List) return response;
    return [];
  } catch (e) {
    debugPrint('Error loading class levels: $e');
    return [];
  }
}

/// إضافة نوع فصل جديد (يديره المالك من التطبيق)
static Future<Map<String, dynamic>> addClassLevel({
  required String levelName,
  int? sortOrder,
  required String userAdd,
}) async {
  try {
    final response = await post('classes/levels', {
      'levelName': levelName,
      'sortOrder': sortOrder,
      'userAdd': userAdd,
    });
    return {
      'success': response['success'] ?? false,
      'message': response['message'] ?? '',
      'data': response['data'],
    };
  } catch (e) {
    debugPrint('Error adding class level: $e');
    rethrow;
  }
}

/// جلب أرشيف الفصول الشامل 🆕
static Future<List<dynamic>> getClassesArchive({
  int? branchId,
  String? activityKind,
  String? fromDate,
  String? toDate,
}) async {
  try {
    String endpoint = 'classes/archive';
    final params = <String>[];
    if (branchId != null) params.add('branchId=$branchId');
    if (activityKind != null && activityKind.isNotEmpty) {
      params.add('activityKind=${Uri.encodeComponent(activityKind)}');
    }
    if (fromDate != null) params.add('fromDate=$fromDate');
    if (toDate != null) params.add('toDate=$toDate');
    if (params.isNotEmpty) endpoint += '?${params.join('&')}';

    final response = await get(endpoint);
    if (response is Map && response['success'] == true) {
      return response['data'] ?? [];
    }
    if (response is List) return response;
    return [];
  } catch (e) {
    debugPrint('Error loading classes archive: $e');
    return [];
  }
}

/// إفراغ الفصول (أرشفة) 🆕
static Future<Map<String, dynamic>> archiveClasses({
  required String scope,
  int? branchId,
  int? classId,
  String? activityKind,
  required String userEdit,
}) async {
  try {
    final response = await post('classes/archive', {
      'scope': scope,
      'branchId': branchId,
      'classId': classId,
      'activityKind': activityKind,
      'userEdit': userEdit,
    });
    return {
      'success': response['success'] ?? true,
      'message': response['message'] ?? 'تم الإفراغ',
      'archivedCount': response['archivedCount'] ?? 0,
    };
  } catch (e) {
    debugPrint('Error archiving classes: $e');
    rethrow;
  }
}

/// جلب الأنشطة النشطة الموجودة حالياً في فصل معين 🆕
static Future<List<dynamic>> getClassActiveActivities(int classId) async {
  try {
    final response = await get('classes/$classId/active-activities');
    if (response is Map && response['success'] == true) {
      return response['data'] ?? [];
    }
    if (response is List) return response;
    return [];
  } catch (e) {
    debugPrint('Error loading class active activities: $e');
    return [];
  }
}

/// حذف فصل (Soft Delete) 🆕
static Future<Map<String, dynamic>> deleteClass({
  required int classId,
  required String userEdit,
}) async {
  try {
    final response = await delete('classes/$classId', {
      'userEdit': userEdit,
    });
    return {
      'success': response['success'] ?? true,
      'message': response['message'] ?? 'تم حذف الفصل',
    };
  } catch (e) {
    debugPrint('Error deleting class: $e');
    rethrow;
  }
}

/// استرجاع فصل محذوف 🆕
static Future<Map<String, dynamic>> restoreClass({
  required int classId,
  required String userEdit,
}) async {
  try {
    final response = await post('classes/$classId/restore', {
      'userEdit': userEdit,
    });
    return {
      'success': response['success'] ?? true,
      'message': response['message'] ?? 'تم استرجاع الفصل',
    };
  } catch (e) {
    debugPrint('Error restoring class: $e');
    rethrow;
  }
}

/// جلب الفصول المحذوفة 🆕
static Future<List<dynamic>> getDeletedClasses({int? branchId}) async {
  try {
    String endpoint = 'classes/deleted';
    if (branchId != null) endpoint += '?branchId=$branchId';
    final response = await get(endpoint);
    if (response is Map && response['success'] == true) {
      return response['data'] ?? [];
    }
    if (response is List) return response;
    return [];
  } catch (e) {
    debugPrint('Error loading deleted classes: $e');
    return [];
  }
}

/// 7. تعديل بيانات فصل ✅ (Route جديد)
static Future<Map<String, dynamic>> updateClass({
  required int classId,
  required String className,
  required int capacity,
  String? notes,
  bool? isActive,
  required String userEdit,
  int? levelId,
}) async {
  try {
    // ✅ الـ Route اتغير من 'classes/update/$classId' إلى 'classes/$classId'
    final response = await put('classes/$classId', {
      'className': className,
      'capacity': capacity,
      'notes': notes,
      'isActive': isActive,
      'userEdit': userEdit,
      'levelId': levelId,
    });
    return {
      'success': response['success'] ?? true,
      'message': response['message'] ?? 'تم تعديل الفصل بنجاح',
    };
  } catch (e) {
    debugPrint('Error updating class: $e');
    rethrow;
  }
}

/// 8. جلب فصل واحد بالـ ID 🆕 (جديدة)
static Future<Map<String, dynamic>?> getClassById(int classId) async {
  try {
    final response = await get('classes/$classId');
    
    if (response is Map && response['success'] == true) {
      return response['data'];
    }
    return null;
  } catch (e) {
    debugPrint('Error loading class: $e');
    return null;
  }
}
 // ==================== CLASS DETAILS - تفاصيل الفصل ====================

/// جلب أطفال الفصل (المسكنين حالياً)
static Future<List<dynamic>> getClassChildren(int classId) async {
  try {
    final response = await get('classes/$classId/children');
    
    if (response is Map && response['success'] == true) {
      return response['data'] ?? [];
    }
    if (response is List) return response;
    
    return [];
  } catch (e) {
    debugPrint('Error loading class children: $e');
    throw Exception('فشل تحميل بيانات الأطفال: $e');
  }
}

/// جلب سجل الفصل (الأطفال السابقين)
static Future<List<dynamic>> getClassHistory(int classId) async {
  try {
    final response = await get('classes/$classId/history');
    
    if (response is Map && response['success'] == true) {
      return response['data'] ?? [];
    }
    if (response is List) return response;
    
    return [];
  } catch (e) {
    debugPrint('Error loading class history: $e');
    throw Exception('فشل تحميل السجل: $e');
  }
}

/// جلب الفصول المتاحة للنقل
static Future<List<dynamic>> getAvailableClassesForTransfer(int classId) async {
  try {
    final response = await get('classes/$classId/available-for-transfer');
    
    if (response is Map && response['success'] == true) {
      return response['data'] ?? [];
    }
    if (response is List) return response;
    
    return [];
  } catch (e) {
    debugPrint('Error loading available classes: $e');
    throw Exception('فشل تحميل الفصول: $e');
  }
}

/// نقل طفل لفصل آخر
static Future<Map<String, dynamic>> transferStudent({
  required int childId,
  required int fromClassId,
  required int toClassId,
  String? notes,
  String? activityKind,
  required String userAdd,
}) async {
  try {
    final response = await post('classes/transfer-student', {
      'childId': childId,
      'fromClassId': fromClassId,
      'toClassId': toClassId,
      'notes': notes,
      'activityKind': activityKind,
      'userAdd': userAdd,
    });
    return {
      'success': response['success'] ?? true,
      'message': response['message'] ?? 'تم النقل بنجاح',
    };
  } catch (e) {
    debugPrint('Error transferring student: $e');
    rethrow;
  }
}

/// إخراج طفل من الفصل
static Future<Map<String, dynamic>> removeStudentFromClass({
  required int historyId,
  required String userEdit,
}) async {
  try {
    final response = await delete('classes/student/$historyId', {
      'userEdit': userEdit,
    });
    return {
      'success': response['success'] ?? true,
      'message': response['message'] ?? 'تم الإخراج بنجاح',
    };
  } catch (e) {
    debugPrint('Error removing student: $e');
    rethrow;
  }
}

  // ==================== ATTENDANCE - الغياب ====================

  

  /// جلب إحصائيات الفصل
static Future<Map<String, dynamic>?> getClassStatistics(int classId) async {
  try {
    final response = await get('classes/$classId/statistics');
    
    if (response is Map && response['success'] == true) {
      return Map<String, dynamic>.from(response['data']);
    }
    return null;
  } catch (e) {
    debugPrint('Error loading class statistics: $e');
    return null;
  }
}
  // ==================== ATTENDANCE - الغياب ====================

  /// 1. جلب طلاب الفصل مع حالة الغياب ليوم محدد
  static Future<List<dynamic>> getStudentsForAttendance({
    required int classId,
    required DateTime date,
  }) async {
    try {
      final dateStr = date.toIso8601String().split('T')[0]; // بنبعت التاريخ بس YYYY-MM-DD
      final response = await get('absence/class-students?classId=$classId&date=$dateStr');
      if (response is List) return response;
      return [];
    } catch (e) {
      debugPrint('Error loading students for attendance: $e');
      throw Exception('فشل تحميل قائمة الطلاب');
    }
  }

  /// 2. تسجيل الغياب (للغائبين فقط)
   static Future<Map<String, dynamic>> saveAbsence({
    required DateTime date,
    required String user,
    required String actionTime,
    required List<Map<String, dynamic>> absentChildren,
    required int classId, // 👈 معامل جديد
  }) async {
    try {
      final response = await post('absence/save', {
        'date': date.toIso8601String(),
        'user': user,
        'actionTime': actionTime,
        'absentChildren': absentChildren,
        'classId': classId, // 👈 بنبعته هنا
      });
      return {'success': true, 'message': response['message']};
    } catch (e) {
      rethrow;
    }
  }
    /// تقرير الغياب (إضافي للتقارير)
   /// تقرير الغياب المتقدم
  static Future<List<dynamic>> getAbsenceReport({
    DateTime? fromDate,
    DateTime? toDate,
    int? branchId,
    int? classId,
    int? childId,
  }) async {
    String query = 'absence/report?';
    
    // بناء الرابط
    if (fromDate != null) query += 'fromDate=${fromDate.toIso8601String()}&';
    if (toDate != null) query += 'toDate=${toDate.toIso8601String()}&';
    if (branchId != null) query += 'branchId=$branchId&';
    if (classId != null) query += 'classId=$classId&';
    if (childId != null) query += 'childId=$childId&';

    try {
      final response = await get(query);
      if (response is List) return response;
      return [];
    } catch (e) {
      debugPrint('Error loading absence report: $e');
      return [];
    }
  }
    // ==================== FINANCIAL SETTINGS - الإعدادات المالية ====================

  /// جلب الأنواع (إيرادات أو مصروفات)
  static Future<List<dynamic>> getFinancialKinds({required bool isIncome}) async {
    final type = isIncome ? 'income-kinds' : 'expense-kinds';
    try {
      final response = await get('financial-settings/$type');
      if (response is List) return response;
      return [];
    } catch (e) {
      return [];
    }
  }

  /// إضافة نوع جديد
  static Future<void> addFinancialKind({required bool isIncome, required String name, required String group}) async {
    final type = isIncome ? 'income-kinds' : 'expense-kinds';
    await post('financial-settings/$type', {'name': name, 'group': group});
  }

  /// تعديل نوع
  static Future<void> updateFinancialKind({required bool isIncome, required int id, required String name, required String group}) async {
    final type = isIncome ? 'income-kinds' : 'expense-kinds';
    await put('financial-settings/$type/$id', {'name': name, 'group': group});
  }

  /// حذف نوع
  static Future<void> deleteFinancialKind({required bool isIncome, required int id}) async {
    final type = isIncome ? 'income-kinds' : 'expense-kinds';
    await delete('financial-settings/$type/$id');
  }
  
  // ==================== DEBTS - المديونيات ====================

/// جلب مديونيات كل الأطفال حسب العام المالي
static Future<List<dynamic>> getAllDebts(int sessionId) async {
  try {
    final response = await get('debts/all/$sessionId');
    if (response is Map && response['success'] == true) {
      return response['data'] ?? [];
    }
    if (response is List) return response;
    return [];
  } catch (e) {
    debugPrint('Error loading debts: $e');
    return [];
  }
}

/// جلب تفاصيل مديونية طفل واحد
static Future<Map<String, dynamic>> getChildDebtDetails({
  required int childId,
  required int sessionId,
}) async {
  try {
    final response = await get('debts/child/$childId/$sessionId');
    return {
      'success': true,
      'data': response['data'],
    };
  } catch (e) {
    debugPrint('Error loading child debt details: $e');
    return {
      'success': false,
      'message': 'فشل جلب تفاصيل المديونية: $e',
    };
  }
}

/// فحص الأقساط المتأخرة وإرسال إشعارات
static Future<Map<String, dynamic>> checkOverdueInstallments() async {
  try {
    final response = await get('debts/check-overdue');
    return {
      'success': true,
      'data': response['data'],
      'message': response['message'],
    };
  } catch (e) {
    debugPrint('Error checking overdue: $e');
    return {
      'success': false,
      'message': 'فشل فحص الأقساط: $e',
    };
  }
}

   /// جلب مؤشرات الأداء المالي (KPI)
  static Future<Map<String, dynamic>> getFinancialKPIs(int sessionId) async {
    try {
      final response = await get('debts/kpi/$sessionId');
      // الـ API بيرجع { success: true, data: { ... } }
      if (response['success'] == true) {
        return {
          'success': true,
          'data': response['data'],
        };
      } else {
        return {
          'success': false,
          'message': response['message'] ?? 'فشل جلب البيانات',
        };
      }
    } catch (e) {
      debugPrint('Error loading KPIs: $e');
      return {
        'success': false,
        'message': 'فشل الاتصال: $e',
      };
    }
  }
  
  // مؤشرات الأداء المتقدمة
// ✅ أضف الدالة دي في ApiService
static Future<Map<String, dynamic>> getAdvancedKPIs({
  required int sessionId,
  int? branchId,
  String? type,
}) async {
  try {
    String url = 'debts/advanced-kpi/$sessionId?';
    if (branchId != null) url += 'branchId=$branchId&';
    if (type != null) url += 'type=$type&';

    final response = await get(url);
    return response is Map<String, dynamic> 
        ? response 
        : {'success': false, 'message': 'Invalid response'};
  } catch (e) {
    debugPrint('Error fetching advanced KPIs: $e');
    return {'success': false, 'message': e.toString()};
  }
}
// كليندر الأقساط الشهرية
static Future<Map<String, dynamic>> getMonthlyCalendar({
  required int sessionId,
  int? branchId,
  String? type,
}) async {
  try {
    String url = 'debts/calendar/$sessionId?';
    if (branchId != null) url += 'branchId=$branchId&';
    if (type != null) url += 'type=$type&';

    final response = await get(url);
    return response is Map<String, dynamic>
        ? response
        : {'success': false, 'message': 'Invalid response'};
  } catch (e) {
    debugPrint('Error fetching calendar: $e');
    return {'success': false, 'message': e.toString()};
  }
}

// تفاصيل أقساط شهر معين
static Future<Map<String, dynamic>> getMonthDetails({
  required int sessionId,
  required int month,
  required int year,
  int? branchId,
  String? type,
}) async {
  try {
    String url = 'debts/calendar/$sessionId/$month/$year?';
    if (branchId != null) url += 'branchId=$branchId&';
    if (type != null) url += 'type=$type&';

    final response = await get(url);
    return response is Map<String, dynamic>
        ? response
        : {'success': false, 'message': 'Invalid response'};
  } catch (e) {
    debugPrint('Error fetching month details: $e');
    return {'success': false, 'message': e.toString()};
  }
}
// تفصيلة الشهر الحالي حسب الفروع
static Future<Map<String, dynamic>> getCurrentMonthBranches({
  required int sessionId,
  String? type,
}) async {
  try {
    String url = 'debts/current-month-branches/$sessionId?';
    if (type != null) url += 'type=$type&';

    final response = await get(url);
    return response is Map<String, dynamic>
        ? response
        : {'success': false, 'message': 'Invalid response'};
  } catch (e) {
    debugPrint('Error fetching current month branches: $e');
    return {'success': false, 'message': e.toString()};
  }
}

// جلب بيانات قسط معين بالـ ID
static Future<Map<String, dynamic>> getInstallmentDetails(int installmentId) async {
  try {
    final response = await get('debts/installment-details/$installmentId');
    return response is Map<String, dynamic>
        ? response
        : {'success': false, 'message': 'Invalid response'};
  } catch (e) {
    debugPrint('Error fetching installment details: $e');
    return {'success': false, 'message': e.toString()};
  }
}

/// جلب خطوط الباص
static Future<List<dynamic>> getBusLines() async {
  try {
    final response = await get('bus-lines');
    return response as List<dynamic>;
  } catch (e) {
    debugPrint('Error getting bus lines: $e');
    return [];
  }
}

/// جلب أطفال خط باص معين
static Future<Map<String, dynamic>> getBusLineChildren({
  required int busLineId,
  required int sessionId,
}) async {
  try {
    final response = await get('bus-lines/children/$busLineId/$sessionId');
    return {
      'success': true,
      'count': response['count'],
      'data': response['data'],
    };
  } catch (e) {
    debugPrint('Error getting bus children: $e');
    return {
      'success': false,
      'message': 'فشل جلب البيانات: $e',
    };
  }
}

/// إضافة خط باص جديد
static Future<Map<String, dynamic>> addBusLine(String busLine) async {
  try {
    final response = await post('bus-lines', {'busLine': busLine});
    return {
      'success': true,
      'message': response['message'] ?? 'تم الإضافة بنجاح',
      'id': response['id'],
    };
  } catch (e) {
    debugPrint('Error adding bus line: $e');
    return {
      'success': false,
      'message': 'فشل الإضافة: $e',
    };
  }
}

/// تعديل خط باص
static Future<Map<String, dynamic>> updateBusLine(int id, String busLine) async {
  try {
    final response = await put('bus-lines/$id', {'busLine': busLine});
    return {
      'success': true,
      'message': response['message'] ?? 'تم التعديل بنجاح',
    };
  } catch (e) {
    debugPrint('Error updating bus line: $e');
    return {
      'success': false,
      'message': 'فشل التعديل: $e',
    };
  }
}

// ==================== EMP ATTENDANCE DETAILS ====================

/// جلب تواريخ غياب موظف معين
static Future<Map<String, dynamic>> getEmpAbsenceDates({
  required int empId,
  int? month,
  int? year,
  DateTime? fromDate,
  DateTime? toDate,
}) async {
  try {
    String query = 'emp-attendance/emp-dates?empId=$empId';

    if (fromDate != null && toDate != null) {
      query += '&fromDate=${fromDate.toIso8601String().split('T')[0]}';
      query += '&toDate=${toDate.toIso8601String().split('T')[0]}';
    } else if (month != null && year != null) {
      query += '&month=$month&year=$year';
    }

    final response = await get(query);
    return {
      'success': true,
      'totalAbsence': response['totalAbsence'] ?? 0,
      'data': response['data'] ?? [],
    };
  } catch (e) {
    debugPrint('Error fetching emp absence dates: $e');
    return {
      'success': false,
      'totalAbsence': 0,
      'data': [],
    };
  }
}

// ==================== SALARY HISTORY ====================

/// جلب سجل رواتب موظف
static Future<List<dynamic>> getEmployeeSalaryHistory(int empId) async {
  try {
    final response = await get('employees/$empId/salary');
    if (response is List) return response;
    return [];
  } catch (e) {
    debugPrint('Error fetching salary history: $e');
    return [];
  }
}

/// إضافة زيادة راتب
static Future<Map<String, dynamic>> addEmployeeSalary({
  required int empId,
  required double baseSalary,
  required DateTime increseDate,
}) async {
  try {
    final response = await post('employees/$empId/salary', {
      'baseSalary': baseSalary,
      'increseDate': increseDate.toIso8601String(),
    });
    return {
      'success': true,
      'message': response['message'] ?? 'تم الإضافة بنجاح',
    };
  } catch (e) {
    debugPrint('Error adding salary: $e');
    return {
      'success': false,
      'message': 'فشل الإضافة: $e',
    };
  }
}

/// حذف سجل راتب
static Future<Map<String, dynamic>> deleteEmployeeSalary({
  required int empId,
  required int salaryId,
}) async {
  try {
    final response = await delete('employees/$empId/salary/$salaryId');
    return {
      'success': true,
      'message': response['message'] ?? 'تم الحذف بنجاح',
    };
  } catch (e) {
    debugPrint('Error deleting salary: $e');
    return {
      'success': false,
      'message': 'فشل الحذف: $e',
    };
  }
}
// ==================== LEADS ASSIGNEES ====================

/// جلب الموظفين المسؤولين عن العملاء (PRUser & HRUser)
static Future<List<dynamic>> getLeadsAssignees() async {
  try {
    final response = await get('users/leads-assignees');
    if (response is Map && response['success'] == true) {
      return response['data'] ?? [];
    }
    return [];
  } catch (e) {
    debugPrint('Error fetching leads assignees: $e');
    return [];
  }
}
// ==================== LEADS PHONE CHECK ====================

/// التحقق من تكرار رقم الموبايل
static Future<Map<String, dynamic>> checkLeadPhone(String phone) async {
  try {
    final cleanPhone = phone.replaceAll(RegExp(r'[\s\-\+]'), '');
    final response = await get('leads/check-phone?phone=$cleanPhone');
    return {
      'exists': response['exists'] ?? false,
      'message': response['message'] ?? '',
      'sourceType': response['sourceType'] ?? '',
      'data': response['data'],
    };
  } catch (e) {
    debugPrint('Error checking phone: $e');
    return {'exists': false, 'message': ''};
  }
}
// ==================== BIRTHDAYS ====================

/// جلب أعياد الميلاد القادمة (7 أيام)
static Future<List<dynamic>> getUpcomingBirthdays() async {
  try {
    final response = await get('children/birthdays/upcoming');
    if (response is List) return response;
    return [];
  } catch (e) {
    debugPrint('Error fetching upcoming birthdays: $e');
    return [];
  }
}
// ==================== SALARY INQUIRY ====================

/// جلب رواتب شهر معين مع فلاتر
static Future<Map<String, dynamic>> fetchPayroll({
  required int month,
  required int year,
  int? branchId,
  int? empId,
  String? user,
}) async {
  try {
    final response = await post('salaries/fetch', {
      'month': month,
      'year': year,
      'branchId': branchId,
      'empId': empId,
      'user': user,
    });

    return {
      'success': true,
      'status': response['status'] ?? 'draft',
      'expenseId': response['expenseId'],
      'data': response['data'] ?? [],
    };
  } catch (e) {
    debugPrint('Error fetching payroll: $e');
    return {
      'success': false,
      'status': 'error',
      'data': [],
    };
  }
}
/// جلب رواتب بفترة من-إلى
/// استعلام رواتب من الداتابيز فقط بدون حساب
static Future<Map<String, dynamic>> queryPayroll({
  required int fromMonth,
  required int fromYear,
  required int toMonth,
  required int toYear,
  int? branchId,
  int? empId,
}) async {
  try {
    String query = 'salaries/query?fromMonth=$fromMonth&fromYear=$fromYear&toMonth=$toMonth&toYear=$toYear';
if (branchId != null) query += '&branchId=$branchId';
if (empId != null) query += '&empId=$empId';

final response = await get(query);

    return {
      'success': true,
      'count': response['count'] ?? 0,
      'data': response['data'] ?? [],
    };
  } catch (e) {
    debugPrint('Error querying payroll: $e');
    return {'success': false, 'count': 0, 'data': []};
  }
}
// ==================== SESSIONS ====================

/// جلب السنوات المالية
static Future<List<dynamic>> getSessions() async {
  try {
    final response = await get('general/sessions');
    if (response is List) return response;
    return [];
  } catch (e) {
    debugPrint('Error loading sessions: $e');
    return [];
  }
}

// ==================== USERS MANAGEMENT ====================

/// جلب كل المستخدمين
static Future<List<dynamic>> getAllUsers() async {
  try {
    final response = await get('users');
    if (response is Map && response['data'] != null) {
      return response['data'] as List;
    }
    if (response is List) return response;
    return [];
  } catch (e) {
    debugPrint('Error loading users: $e');
    throw Exception('فشل تحميل المستخدمين');
  }
}

/// جلب مستخدم واحد + صلاحياته
static Future<Map<String, dynamic>> getUserById(int id) async {
  try {
    final response = await get('users/$id');
    return response;
  } catch (e) {
    debugPrint('Error loading user: $e');
    throw Exception('فشل تحميل بيانات المستخدم');
  }
}

/// جلب قائمة الشاشات + الأدوار
static Future<Map<String, dynamic>> getFormsAndRoles() async {
  try {
    final response = await get('users/forms');
    return response;
  } catch (e) {
    debugPrint('Error loading forms: $e');
    throw Exception('فشل تحميل الشاشات');
  }
}

/// إنشاء مستخدم جديد
static Future<Map<String, dynamic>> createUser(Map<String, dynamic> data) async {
  try {
    final response = await post('users', data);
    return response;
  } catch (e) {
    debugPrint('Error creating user: $e');
    throw Exception('فشل إنشاء المستخدم');
  }
}

/// تعديل مستخدم
static Future<Map<String, dynamic>> updateUser(int id, Map<String, dynamic> data) async {
  try {
    final response = await put('users/$id', data);
    return response;
  } catch (e) {
    debugPrint('Error updating user: $e');
    throw Exception('فشل تحديث المستخدم');
  }
}

/// تفعيل / تعطيل مستخدم
static Future<Map<String, dynamic>> toggleUserActive(int id, bool isActive,
    {String? actorName}) async {
  try {
    final response = await patch('users/$id/status',
        {'IsActive': isActive, 'actorName': actorName});
    return response;
  } catch (e) {
    debugPrint('Error toggling user status: $e');
    throw Exception('فشل تحديث حالة المستخدم');
  }
}

/// حذف مستخدم
static Future<Map<String, dynamic>> deleteUser(int id,
    {String? actorName}) async {
  try {
    final response = await delete('users/$id', {'actorName': actorName});
    return response;
  } catch (e) {
    debugPrint('Error deleting user: $e');
    throw Exception('فشل حذف المستخدم');
  }
}

/// 🚨 جلب الأطفال المحتاجين مراجعة بيانات
/// 🔀 تحويل طفل إلى فرع آخر (إغلاق تسجيلاته + تغيير فرعه + تسكين اختياري)
static Future<Map<String, dynamic>> transferChildBranch({
  required int childId,
  required int newBranchId,
  int? newClassId,
  String? userName,
}) async {
  try {
    final response = await post('children/$childId/transfer', {
      'newBranchId': newBranchId,
      'newClassId': newClassId,
      'userName': userName,
    });
    if (response is Map) return Map<String, dynamic>.from(response);
    return {'success': true};
  } catch (e) {
    debugPrint('Error transferring child: $e');
    throw Exception(
        e.toString().replaceFirst('Exception: ', '').trim().isEmpty
            ? 'فشل تحويل الطفل'
            : e.toString().replaceFirst('Exception: ', ''));
  }
}

/// 👥 جلب مجموعات الأطفال المكررين (بالرقم القومي أو بالاسم)
// فحص التكرار لحظيًا أثناء إضافة/تعديل طفل — يعيد قائمة المطابقات وأسبابها
static Future<List<dynamic>> checkChildDuplicate({
  String? nationalId,
  String? nameAr,
  String? nameEn,
  int? excludeId,
}) async {
  try {
    final params = <String>[];
    if (nationalId != null && nationalId.trim().isNotEmpty) {
      params.add('nationalId=${Uri.encodeComponent(nationalId.trim())}');
    }
    if (nameAr != null && nameAr.trim().isNotEmpty) {
      params.add('nameAr=${Uri.encodeComponent(nameAr.trim())}');
    }
    if (nameEn != null && nameEn.trim().isNotEmpty) {
      params.add('nameEn=${Uri.encodeComponent(nameEn.trim())}');
    }
    if (excludeId != null) params.add('excludeId=$excludeId');
    if (params.isEmpty) return [];
    final response = await get('children/check-duplicate?${params.join('&')}');
    if (response is Map && response['matches'] is List) {
      return List<dynamic>.from(response['matches']);
    }
    return [];
  } catch (e) {
    debugPrint('Error checking duplicate child: $e');
    return [];
  }
}

static Future<Map<String, dynamic>> getDuplicateChildren() async {
  try {
    final response = await get('children/duplicates');
    if (response is Map) {
      return Map<String, dynamic>.from(response);
    }
    return {'success': true, 'totalGroups': 0, 'groups': []};
  } catch (e) {
    debugPrint('Error loading duplicate children: $e');
    throw Exception('فشل تحميل الأسماء المكررة');
  }
}

static Future<Map<String, dynamic>> getChildrenNeedingReview() async {
  try {
    final response = await get('children/needs-review');
    if (response is Map) {
      return Map<String, dynamic>.from(response);
    }
    return {'success': true, 'total': 0, 'data': []};
  } catch (e) {
    debugPrint('Error loading children review: $e');
    throw Exception('فشل تحميل قائمة المراجعة');
  }
}

/// 📊 جلب ملخص الموظفين النشطين + إحصائيات الفروع
static Future<Map<String, dynamic>> getActiveEmployeesSummary() async {
  try {
    final response = await get('employees/active-summary');
    if (response is Map) {
      return Map<String, dynamic>.from(response);
    }
    return {'success': true, 'data': [], 'stats': [], 'totalEmployees': 0, 'totalBaseSalary': 0};
  } catch (e) {
    debugPrint('Error loading employees summary: $e');
    throw Exception('فشل تحميل ملخص الموظفين');
  }
}

/// إعادة تعيين كلمة مرور مستخدم (للمدير)
static Future<Map<String, dynamic>> resetUserPassword(int id, String newPassword) async {
  try {
    final response = await post('users/$id/reset-password', {'newPassword': newPassword});
    return response;
  } catch (e) {
    debugPrint('Error resetting password: $e');
    throw Exception('فشل إعادة تعيين كلمة المرور');
  }
}

/// 🏢 جلب الإدارات مع عدد الموظفين النشطين
static Future<List<dynamic>> getManagementsWithCount() async {
  try {
    final response = await get('system/managements');
    if (response is Map && response['success'] == true) {
      return response['data'] ?? [];
    }
    if (response is List) return response;
    return [];
  } catch (e) {
    debugPrint('Error loading managements: $e');
    return [];
  }
}

/// 🔔 جلب كل المستخدمين (لشاشة إرسال الإشعارات)
static Future<List<dynamic>> getAllUsersForNotification() async {
  try {
    final response = await get('system/notification-users');
    if (response is Map && response['success'] == true) {
      return response['data'] ?? [];
    }
    if (response is List) return response;
    return [];
  } catch (e) {
    debugPrint('Error loading users for notification: $e');
    return [];
  }
}

/// 🔔 إرسال إشعار لمستخدم معين
static Future<Map<String, dynamic>> sendNotificationToUser({
  required int userId,
  required String title,
  required String body,
}) async {
  try {
    final response = await post('users/send-notification', {
      'userId': userId,
      'title': title,
      'body': body,
    });
    return {'success': response['success'] ?? true, 'message': response['message'] ?? 'تم الإرسال'};
  } catch (e) {
    debugPrint('Error sending notification to user: $e');
    return {'success': false, 'message': 'فشل الإرسال: $e'};
  }
}

/// 🔔 إرسال إشعار حسب الصلاحية (Role)
static Future<Map<String, dynamic>> sendNotificationByRole({
  required String role,
  required String title,
  required String message,
}) async {
  try {
    final response = await post('system/notify-by-role', {
      'role': role,
      'title': title,
      'message': message,
    });
    return {'success': response['success'] ?? true, 'message': response['message'] ?? 'تم الإرسال'};
  } catch (e) {
    debugPrint('Error sending notification by role: $e');
    return {'success': false, 'message': 'فشل الإرسال: $e'};
  }
}

/// 🔔 إرسال إشعار للجميع
static Future<Map<String, dynamic>> sendNotificationToAll({
  required String title,
  required String body,
}) async {
  try {
    final response = await post('users/send-notification-all', {
      'title': title,
      'body': body,
    });
    return {'success': response['success'] ?? true, 'message': response['message'] ?? 'تم الإرسال'};
  } catch (e) {
    debugPrint('Error sending notification to all: $e');
    return {'success': false, 'message': 'فشل الإرسال: $e'};
  }
}

}
  