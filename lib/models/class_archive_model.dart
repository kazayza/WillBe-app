/// ═══════════════════════════════════════════════════════════════
/// 📦 موديل أرشيف الفصول (طفل مؤرشف في فصل معين)
/// ═══════════════════════════════════════════════════════════════
class ClassArchiveItem {
  final int recordId;
  final int childId;
  final int classId;
  final String? childName;
  final int? age;
  final String? className;
  final String? activityKind;
  final int? branchId;
  final String? branchName;
  final String? sessionName;
  final String? joinDate;
  final String? leaveDate;

  ClassArchiveItem({
    required this.recordId,
    required this.childId,
    required this.classId,
    this.childName,
    this.age,
    this.className,
    this.activityKind,
    this.branchId,
    this.branchName,
    this.sessionName,
    this.joinDate,
    this.leaveDate,
  });

  factory ClassArchiveItem.fromJson(Map<String, dynamic> json) {
    return ClassArchiveItem(
      recordId: json['RecordID'] ?? 0,
      childId: json['Child_ID'] ?? 0,
      classId: json['Class_ID'] ?? 0,
      childName: json['ChildName'],
      age: json['Age'],
      className: json['ClassName'],
      activityKind: json['ActivityKind'],
      branchId: json['BranchID'],
      branchName: json['branchName'],
      sessionName: json['SessionName'],
      joinDate: json['JoinDate']?.toString(),
      leaveDate: json['LeaveDate']?.toString(),
    );
  }
}
