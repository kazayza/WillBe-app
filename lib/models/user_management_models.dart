// ═══════════════════════════════════════════════════════════════
// 📦 موديلات إدارة المستخدمين والصلاحيات
// ═══════════════════════════════════════════════════════════════

/// عنصر في قائمة المستخدمين
class UserListItem {
  final int userId;
  final String userName;
  final String fullName;
  final String mail;
  final String role;
  final int? empId;
  final String? empName;
  final bool isActive;

  UserListItem({
    required this.userId,
    required this.userName,
    required this.fullName,
    required this.mail,
    required this.role,
    this.empId,
    this.empName,
    required this.isActive,
  });

  factory UserListItem.fromJson(Map<String, dynamic> json) {
    return UserListItem(
      userId: json['UserId'] ?? 0,
      userName: json['UserName'] ?? '',
      fullName: json['FullName'] ?? '',
      mail: json['Mail'] ?? '',
      role: json['Role'] ?? '',
      empId: json['EmpID'],
      empName: json['empName'],
      isActive: json['IsActive'] == true || json['IsActive'] == 1,
    );
  }
}

/// شاشة (نموذج) في نظام الصلاحيات
class FormItem {
  final String fname;
  final String title;
  final String category;

  FormItem({
    required this.fname,
    required this.title,
    required this.category,
  });

  factory FormItem.fromJson(Map<String, dynamic> json) {
    return FormItem(
      fname: json['fname'] ?? '',
      title: json['title'] ?? '',
      category: json['category'] ?? '',
    );
  }
}

/// صلاحية مستخدم لشاشة معينة
class UserPermission {
  final String fname;
  bool canAdd;
  bool canEdit;
  bool canDelete;
  bool canView;
  bool canOpen;

  UserPermission({
    required this.fname,
    this.canAdd = false,
    this.canEdit = false,
    this.canDelete = false,
    this.canView = false,
    this.canOpen = false,
  });

  factory UserPermission.fromJson(Map<String, dynamic> json) {
    return UserPermission(
      fname: json['fname'] ?? '',
      canAdd: json['canAdd'] == true || json['canAdd'] == 1,
      canEdit: json['canEdit'] == true || json['canEdit'] == 1,
      canDelete: json['canDelete'] == true || json['canDelete'] == 1,
      canView: json['canview'] == true || json['canview'] == 1,
      canOpen: json['canOpen'] == true || json['canOpen'] == 1,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'fname': fname,
      'canAdd': canAdd,
      'canEdit': canEdit,
      'canDelete': canDelete,
      'canOpen': canOpen,
      'canview': canView,
    };
  }
}
