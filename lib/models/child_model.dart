class Child {
  final int id;
  final String fullNameArabic;
  final num? nationalID;
  final String? birthDate;
  final int? age;
  final bool status;
  final int? branchId;
  final String? branchName;
  final String? addTime;      // 👈 جديد - تاريخ الإضافة
  final int? sessionId;       // 👈 جديد - العام المالي
  final String? className;    // الفصل الحالي (من vw_ChildrenCurrentClass)
  final String? fatherMobile; // هاتف الأب — للبحث
  final String? motherMobile; // هاتف الأم — للبحث

  Child({
    required this.id,
    required this.fullNameArabic,
    this.nationalID,
    this.birthDate,
    this.age,
    required this.status,
    this.branchId,
    this.branchName,
    this.addTime,
    this.sessionId,
    this.className,
    this.fatherMobile,
    this.motherMobile,
  });

  factory Child.fromJson(Map<String, dynamic> json) {
    return Child(
      id: json['ID_Child'] ?? 0,
      fullNameArabic: json['FullNameArabic'] ?? 'بدون اسم',
      nationalID: json['NationalID'],
      birthDate: json['birthDate'] != null 
          ? json['birthDate'].toString().split('T')[0] 
          : null,
      age: json['Age'],
      branchId: json['Branch'],
      branchName: json['branchName'],
      status: json['Status'] == true || json['Status'] == 1,
      addTime: json['Addtime']?.toString(),
      sessionId: json['SessionID'],
      className: json['ClassName']?.toString(),
      fatherMobile: json['FatherMobile1']?.toString(),
      motherMobile: json['MotherMobile1']?.toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'FullNameArabic': fullNameArabic,
      'NationalID': nationalID,
      'birthDate': birthDate,
    };
  }
}