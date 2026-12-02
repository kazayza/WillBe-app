/// ═══════════════════════════════════════════════════════════════
/// 📦 موديل الطفل المحتاج مراجعة بيانات
/// ═══════════════════════════════════════════════════════════════
class ChildReviewItem {
  final int id;
  final String fullNameArabic;
  final num? nationalID;
  final String? birthDate;
  final int? age;
  final int? branchId;
  final String? branchName;
  final String? className;
  final bool status;
  final String? addTime;

  // 🚩 أنواع المشاكل
  final bool missingAge;
  final bool invalidAge;
  final bool missingNationalID;
  final bool missingBirthDate;
  final bool missingClass;
  final int issueCount;

  ChildReviewItem({
    required this.id,
    required this.fullNameArabic,
    this.nationalID,
    this.birthDate,
    this.age,
    this.branchId,
    this.branchName,
    this.className,
    required this.status,
    this.addTime,
    required this.missingAge,
    required this.invalidAge,
    required this.missingNationalID,
    required this.missingBirthDate,
    required this.missingClass,
    required this.issueCount,
  });

  factory ChildReviewItem.fromJson(Map<String, dynamic> json) {
    return ChildReviewItem(
      id: json['ID_Child'] ?? 0,
      fullNameArabic: json['FullNameArabic'] ?? 'بدون اسم',
      nationalID: json['NationalID'],
      birthDate: json['birthDate'] != null
          ? json['birthDate'].toString().split('T')[0]
          : null,
      age: json['Age'],
      branchId: json['Branch'],
      branchName: json['branchName'],
      className: json['ClassName'],
      status: json['Status'] == true || json['Status'] == 1,
      addTime: json['Addtime']?.toString(),
      missingAge: json['MissingAge'] == true || json['MissingAge'] == 1,
      invalidAge: json['InvalidAge'] == true || json['InvalidAge'] == 1,
      missingNationalID:
          json['MissingNationalID'] == true || json['MissingNationalID'] == 1,
      missingBirthDate:
          json['MissingBirthDate'] == true || json['MissingBirthDate'] == 1,
      missingClass:
          json['MissingClass'] == true || json['MissingClass'] == 1,
      issueCount: json['issueCount'] ?? 0,
    );
  }
}

/// أنواع فلاتر المراجعة
enum ReviewFilter {
  all,
  missingAge,
  invalidAge,
  missingNationalID,
  missingBirthDate,
  missingClass,
}
