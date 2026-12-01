import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:local_auth/local_auth.dart';

import 'checkin_service.dart';

/// ═══════════════════════════════════════════════════════════════
/// 🕐 خطوات تسجيل الحضور/الانصراف المشتركة بين بطاقة الرئيسية
///    وشاشة الحضور: بصمة الهاتف ← الموقع ← الخادم يتحقق ويسجل.
///    تُرجع null عند النجاح أو إلغاء الموظف للبصمة بنفسه،
///    وتُرجع نص الخطأ عند التعذر. رسالة النجاح تأتي عبر onSuccess.
/// ═══════════════════════════════════════════════════════════════
Future<String?> runBiometricCheckin(
  BuildContext context, {
  required int empId,
  required bool isCheckIn,
  required bool exemptFromLocation,
  required void Function(String message) onSuccess,
}) async {
  try {
    return await _run(
      empId: empId,
      isCheckIn: isCheckIn,
      exemptFromLocation: exemptFromLocation,
      onSuccess: onSuccess,
    );
  } on PlatformException catch (e) {
    // أعطال البصمة/النظام تصل استثناءً لا نتيجة — لا بد أن تظهر رسالة
    if (e.code == 'NotEnrolled' || e.code == 'PasscodeNotSet') {
      return 'لا توجد بصمة أو قفل شاشة مسجل على هذا الهاتف — فعّله من إعدادات الهاتف أولًا';
    }
    if (e.code == 'LockedOut' || e.code == 'PermanentlyLockedOut') {
      return 'التحقق بالبصمة مقفل مؤقتًا لكثرة المحاولات — افتح هاتفك بقفل الشاشة ثم حاول مجددًا';
    }
    return 'تعذر تشغيل التحقق بالبصمة على هذا الهاتف — حاول مجددًا';
  } on TimeoutException {
    return 'انتهت مهلة تحديد الموقع — تأكد أن الموقع مفعّل وحاول مجددًا';
  } catch (e) {
    return CheckinService.errorMessage(e);
  }
}

Future<String?> _run({
  required int empId,
  required bool isCheckIn,
  required bool exemptFromLocation,
  required void Function(String message) onSuccess,
}) async {
  // ١) البصمة على الهاتف نفسه — لا تغادره أبدًا
  final auth = LocalAuthentication();
  final supported = await auth.isDeviceSupported();
  if (!supported) {
    return 'هذا الهاتف لا يدعم التحقق بالبصمة أو قفل الشاشة — فعّل قفل شاشة آمنًا أولًا';
  }
  final ok = await auth.authenticate(
    localizedReason:
        isCheckIn ? 'أكد هويتك لتسجيل الحضور' : 'أكد هويتك لتسجيل الانصراف',
    options: const AuthenticationOptions(
      biometricOnly: false,
      stickyAuth: true,
    ),
  );
  if (!ok) return null; // ألغى الموظف التحقق بنفسه

  // ٢) الموقع — إلا المعفيين منه
  double? lat;
  double? lng;
  if (!exemptFromLocation) {
    final enabled = await Geolocator.isLocationServiceEnabled();
    if (!enabled) return 'خدمة الموقع مغلقة — فعّلها ثم حاول مجددًا';
    var perm = await Geolocator.checkPermission();
    if (perm == LocationPermission.denied) {
      perm = await Geolocator.requestPermission();
    }
    if (perm == LocationPermission.denied ||
        perm == LocationPermission.deniedForever) {
      return 'التطبيق يحتاج إذن الوصول إلى موقعك للتحقق أنك داخل الفرع';
    }
    final pos = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        timeLimit: Duration(seconds: 20),
      ),
    );
    if (pos.isMocked) {
      return 'تم رصد موقع وهمي — أغلق أي تطبيق لتزييف الموقع وحاول مجددًا';
    }
    lat = pos.latitude;
    lng = pos.longitude;
  }

  // ٣) الخادم يتحقق (الحق + الجهاز + النطاق) ويسجل
  try {
    final res = isCheckIn
        ? await CheckinService.checkIn(empId, lat, lng)
        : await CheckinService.checkOut(empId, lat, lng);
    onSuccess((res['message'] ?? 'تم التسجيل بنجاح').toString());
    return null;
  } catch (e) {
    return CheckinService.errorMessage(e);
  }
}
