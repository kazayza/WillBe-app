/// ═══════════════════════════════════════════════════════════════
/// 📦 موديلات ملخص الموظفين النشطين
/// ═══════════════════════════════════════════════════════════════

/// موظف نشط مع آخر أساسي
class ActiveEmployeeSummary {
  final int id;
  final String empName;
  final String? job;
  final String? mobile1;
  final int? branchId;
  final String? branchName;
  final String? workDescription;
  final double lastBaseSalary;
  final String? lastSalaryDate;
  final String? addTime;

  ActiveEmployeeSummary({
    required this.id,
    required this.empName,
    this.job,
    this.mobile1,
    this.branchId,
    this.branchName,
    this.workDescription,
    required this.lastBaseSalary,
    this.lastSalaryDate,
    this.addTime,
  });

  factory ActiveEmployeeSummary.fromJson(Map<String, dynamic> json) {
    return ActiveEmployeeSummary(
      id: json['ID'] ?? 0,
      empName: json['empName'] ?? 'بدون اسم',
      job: json['job'],
      mobile1: json['mobile1'],
      branchId: json['BranchID'],
      branchName: json['branchName'],
      workDescription: json['workdescription'],
      lastBaseSalary: (json['LastBaseSalary'] ?? 0).toDouble(),
      lastSalaryDate: json['LastSalaryDate']?.toString(),
      addTime: json['addTime']?.toString(),
    );
  }
}

/// إحصائية فرع (عدد الموظفين + إجمالي الأساسيات)
class BranchSalaryStat {
  final String branchName;
  final int? branchId;
  final int employeeCount;
  final double totalBaseSalary;

  BranchSalaryStat({
    required this.branchName,
    this.branchId,
    required this.employeeCount,
    required this.totalBaseSalary,
  });

  factory BranchSalaryStat.fromJson(Map<String, dynamic> json) {
    return BranchSalaryStat(
      branchName: json['branchName'] ?? 'بدون فرع',
      branchId: json['BranchID'],
      employeeCount: json['employeeCount'] ?? 0,
      totalBaseSalary: (json['totalBaseSalary'] ?? 0).toDouble(),
    );
  }
}
