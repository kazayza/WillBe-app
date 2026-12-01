import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../models/user_management_models.dart';
import '../providers/auth_provider.dart';
import '../providers/theme_provider.dart';
import '../services/api_service.dart';

/// ═══════════════════════════════════════════════════════════════
/// 👤 شاشة إضافة / تعديل مستخدم + مصفوفة الصلاحيات
/// ═══════════════════════════════════════════════════════════════
class UserFormScreen extends StatefulWidget {
  final int? userId; // null = إنشاء جديد

  const UserFormScreen({super.key, this.userId});

  @override
  State<UserFormScreen> createState() => _UserFormScreenState();
}

class _UserFormScreenState extends State<UserFormScreen> {
  final _formKey = GlobalKey<FormState>();

  final _userNameController = TextEditingController();
  final _passwordController = TextEditingController();
  final _fullNameController = TextEditingController();
  final _mailController = TextEditingController();

  String? _selectedRole;
  int? _selectedEmpId;
  bool _isActive = true;

  List<FormItem> _forms = [];
  List<String> _roles = [];
  List<dynamic> _employees = [];
  Map<String, UserPermission> _permissions = {};

  bool _isLoading = true;
  bool _isSaving = false;

  bool get _isEdit => widget.userId != null;

  @override
  void initState() {
    super.initState();
    _loadInitialData();
  }

  Future<void> _loadInitialData() async {
    try {
      // جلب الشاشات والأدوار + الموظفين
      final Map<String, dynamic> formsRoles = await ApiService.getFormsAndRoles();
      final List<dynamic> employees = await ApiService.getEmployees();

      setState(() {
        _forms = (formsRoles['forms'] as List)
            .map((e) => FormItem.fromJson(e as Map<String, dynamic>))
            .toList();
        _roles = (formsRoles['roles'] as List).map((e) => e.toString()).toList();

        // تهيئة الصلاحيات الافتراضية (كلها false)
        for (var f in _forms) {
          _permissions[f.fname] = UserPermission(fname: f.fname);
        }

        _employees = employees;
      });

      // لو تعديل، جلب بيانات المستخدم الحالية
      if (_isEdit) {
        await _loadUserData();
      }

      setState(() => _isLoading = false);
    } catch (e) {
      setState(() => _isLoading = false);
      _showSnackBar('فشل تحميل البيانات', error: true);
    }
  }

  Future<void> _loadUserData() async {
    try {
      final data = await ApiService.getUserById(widget.userId!);
      final user = data['user'];

      _userNameController.text = user['UserName'] ?? '';
      _fullNameController.text = user['FullName'] ?? '';
      _mailController.text = user['Mail'] ?? '';
      _selectedRole = user['Role'];
      _selectedEmpId = user['EmpID'];
      _isActive = user['IsActive'] == true || user['IsActive'] == 1;

      // تحميل الصلاحيات الموجودة
      if (data['permissions'] != null) {
        for (var p in data['permissions']) {
          final perm = UserPermission.fromJson(p);
          _permissions[perm.fname] = perm;
        }
      }
    } catch (e) {
      _showSnackBar('فشل تحميل بيانات المستخدم', error: true);
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    HapticFeedback.lightImpact();
    FocusScope.of(context).unfocus();
    setState(() => _isSaving = true);

    try {
      // تجهيز الصلاحيات للإرسال
      final permissions = _permissions.values
          .where((p) => p.canAdd || p.canEdit || p.canDelete || p.canView)
          .map((p) => p.toJson())
          .toList();

      final payload = {
        'UserName': _userNameController.text.trim(),
        'Password': _passwordController.text.trim(),
        'FullName': _fullNameController.text.trim(),
        'Mail': _mailController.text.trim(),
        'Role': _selectedRole,
        'EmpID': _selectedEmpId,
        'IsActive': _isActive,
        'permissions': permissions,
        'actorName': Provider.of<AuthProvider>(context, listen: false)
            .user
            ?.fullName,
      };

      if (_isEdit) {
        await ApiService.updateUser(widget.userId!, payload);
      } else {
        await ApiService.createUser(payload);
      }

      if (mounted) {
        _showSnackBar(_isEdit ? 'تم تحديث المستخدم بنجاح' : 'تم إنشاء المستخدم بنجاح');
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isSaving = false);
        _showSnackBar(
          e.toString().replaceAll('Exception:', '').trim(),
          error: true,
        );
      }
    }
  }

  void _showSnackBar(String message, {bool error = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message, textAlign: TextAlign.center),
        backgroundColor: error ? const Color(0xFFEF4444) : const Color(0xFF10B981),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        margin: const EdgeInsets.all(16),
      ),
    );
  }

  void _grantAllPermissions() {
    setState(() {
      for (var f in _forms) {
        _permissions[f.fname] = UserPermission(
          fname: f.fname,
          canView: true,
          canOpen: true,
          canAdd: true,
          canEdit: true,
          canDelete: true,
        );
      }
    });
    _showSnackBar('تم منح كل الصلاحيات');
  }

  void _revokeAllPermissions() {
    setState(() {
      for (var f in _forms) {
        _permissions[f.fname] = UserPermission(fname: f.fname);
      }
    });
    _showSnackBar('تم إلغاء كل الصلاحيات');
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Provider.of<ThemeProvider>(context).isDark;
    final bg = isDark ? const Color(0xFF0F0F1E) : const Color(0xFFF5F7FA);
    final cardColor = isDark ? const Color(0xFF1E1E2E) : Colors.white;
    final textColor = isDark ? Colors.white : const Color(0xFF1F2937);

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        elevation: 0,
        backgroundColor: Colors.transparent,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new_rounded, color: textColor),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          _isEdit ? 'تعديل مستخدم' : 'مستخدم جديد',
          style: TextStyle(color: textColor, fontWeight: FontWeight.bold),
        ),
        actions: [
          if (_isEdit)
            TextButton.icon(
              onPressed: _isSaving ? null : _save,
              icon: const Icon(Icons.save_rounded, color: Color(0xFF6366F1)),
              label: const Text('حفظ', style: TextStyle(color: Color(0xFF6366F1), fontWeight: FontWeight.bold)),
            ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
                children: [
                  _buildBasicInfoSection(isDark, cardColor, textColor),
                  const SizedBox(height: 16),
                  _buildPermissionsSection(isDark, cardColor, textColor),
                  const SizedBox(height: 24),
                  _buildSaveButton(),
                ],
              ),
            ),
    );
  }

  // ─────────────── قسم البيانات الأساسية ───────────────
  Widget _buildBasicInfoSection(bool isDark, Color cardColor, Color textColor) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _cardDecoration(cardColor, isDark),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('البيانات الأساسية', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: textColor)),
          const SizedBox(height: 16),

          _buildTextField(
            controller: _userNameController,
            label: 'اسم المستخدم *',
            icon: Icons.person_rounded,
            validator: (v) => v == null || v.trim().isEmpty ? 'اسم المستخدم مطلوب' : null,
          ),
          const SizedBox(height: 14),

          _buildTextField(
            controller: _passwordController,
            label: _isEdit ? 'كلمة المرور (اتركها فارغة لعدم التغيير)' : 'كلمة المرور *',
            icon: Icons.lock_rounded,
            obscure: true,
            validator: (v) {
              if (!_isEdit && (v == null || v.trim().isEmpty)) {
                return 'كلمة المرور مطلوبة';
              }
              return null;
            },
          ),
          const SizedBox(height: 14),

          _buildTextField(
            controller: _fullNameController,
            label: 'الاسم الكامل',
            icon: Icons.badge_rounded,
          ),
          const SizedBox(height: 14),

          _buildTextField(
            controller: _mailController,
            label: 'البريد الإلكتروني',
            icon: Icons.email_rounded,
            keyboardType: TextInputType.emailAddress,
          ),
          const SizedBox(height: 14),

          _buildRoleDropdown(textColor),
          const SizedBox(height: 14),

          _buildEmployeeDropdown(textColor),
          const SizedBox(height: 14),

          // مفتاح النشاط
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text('حساب نشط', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: textColor)),
            subtitle: Text(
              _isActive ? 'يمكن للمستخدم تسجيل الدخول' : 'الحساب موقوف',
              style: TextStyle(fontSize: 12, color: Colors.grey[500]),
            ),
            value: _isActive,
            activeColor: const Color(0xFF10B981),
            onChanged: (v) => setState(() => _isActive = v),
          ),
        ],
      ),
    );
  }

  Widget _buildRoleDropdown(Color textColor) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('الدور', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: textColor)),
        const SizedBox(height: 8),
        DropdownButtonFormField<String>(
          initialValue: _selectedRole,
          isExpanded: true,
          decoration: _inputDecoration(),
          hint: const Text('اختر الدور', overflow: TextOverflow.ellipsis),
          items: _roles.map((r) {
            return DropdownMenuItem(
              value: r,
              child: Text(r, overflow: TextOverflow.ellipsis),
            );
          }).toList(),
          onChanged: (v) => setState(() => _selectedRole = v),
        ),
      ],
    );
  }

  Widget _buildEmployeeDropdown(Color textColor) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('ربط بموظف (اختياري)', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: textColor)),
        const SizedBox(height: 8),
        DropdownButtonFormField<int>(
          initialValue: _selectedEmpId,
          isExpanded: true,
          decoration: _inputDecoration(),
          hint: const Text('اختر الموظف', overflow: TextOverflow.ellipsis),
          items: _employees.map((e) {
            final id = (e['ID'] as num?)?.toInt();
            final name = (e['empName'] ?? 'موظف ${e['ID']}').toString();
            return DropdownMenuItem(
              value: id,
              child: Text(name, overflow: TextOverflow.ellipsis, maxLines: 1),
            );
          }).toList(),
          onChanged: (v) => setState(() => _selectedEmpId = v),
        ),
      ],
    );
  }

  // ─────────────── قسم الصلاحيات ───────────────
  Widget _buildPermissionsSection(bool isDark, Color cardColor, Color textColor) {
    // تجميع الشاشات حسب التصنيف
    final grouped = <String, List<FormItem>>{};
    for (var f in _forms) {
      grouped.putIfAbsent(f.category, () => []).add(f);
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _cardDecoration(cardColor, isDark),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text('الصلاحيات', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: textColor)),
              ),
              TextButton(
                onPressed: _grantAllPermissions,
                child: const Text('منح الكل', style: TextStyle(color: Color(0xFF10B981), fontWeight: FontWeight.bold)),
              ),
              TextButton(
                onPressed: _revokeAllPermissions,
                child: const Text('إلغاء الكل', style: TextStyle(color: Color(0xFFEF4444), fontWeight: FontWeight.bold)),
              ),
            ],
          ),
          const SizedBox(height: 4),

          // وسيلة إيضاح
          _buildLegend(isDark),

          const SizedBox(height: 8),

          ...grouped.entries.map((entry) {
            return _buildCategoryTile(entry.key, entry.value, isDark, textColor);
          }),
        ],
      ),
    );
  }

  Widget _buildLegend(bool isDark) {
    final color = isDark ? Colors.white70 : Colors.black54;
    return Row(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        _legendItem('عرض', color),
        _legendItem('إضافة', color),
        _legendItem('تعديل', color),
        _legendItem('حذف', color),
      ],
    );
  }

  Widget _legendItem(String label, Color color) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: Text(label, style: TextStyle(fontSize: 11, color: color)),
    );
  }

  Widget _buildCategoryTile(String category, List<FormItem> forms, bool isDark, Color textColor) {
    return Theme(
      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        tilePadding: EdgeInsets.zero,
        title: Text(
          category,
          style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: textColor),
        ),
        iconColor: const Color(0xFF6366F1),
        collapsedIconColor: Colors.grey,
        children: forms.map((f) => _buildPermissionRow(f, isDark, textColor)).toList(),
      ),
    );
  }

  Widget _buildPermissionRow(FormItem form, bool isDark, Color textColor) {
    final perm = _permissions[form.fname] ?? UserPermission(fname: form.fname);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          // اسم الشاشة
          Expanded(
            flex: 3,
            child: Text(
              form.title,
              style: TextStyle(fontSize: 13, color: textColor),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          // checkboxes: عرض، إضافة، تعديل، حذف
          _permCheckbox(perm.canView, (v) => setState(() => perm.canView = v), isDark),
          _permCheckbox(perm.canAdd, (v) => setState(() => perm.canAdd = v), isDark),
          _permCheckbox(perm.canEdit, (v) => setState(() => perm.canEdit = v), isDark),
          _permCheckbox(perm.canDelete, (v) => setState(() => perm.canDelete = v), isDark),
        ],
      ),
    );
  }

  Widget _permCheckbox(bool value, ValueChanged<bool> onChanged, bool isDark) {
    return Expanded(
      child: Center(
        child: Checkbox(
          value: value,
          activeColor: const Color(0xFF6366F1),
          onChanged: (v) => onChanged(v ?? false),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
        ),
      ),
    );
  }

  Widget _buildSaveButton() {
    return SizedBox(
      width: double.infinity,
      height: 56,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          gradient: _isSaving
              ? LinearGradient(colors: [Colors.grey[400]!, Colors.grey[500]!])
              : const LinearGradient(colors: [Color(0xFF6366F1), Color(0xFF8B5CF6)]),
          boxShadow: _isSaving
              ? null
              : [
                  BoxShadow(
                    color: const Color(0xFF6366F1).withOpacity(0.4),
                    blurRadius: 20,
                    offset: const Offset(0, 10),
                  ),
                ],
        ),
        child: ElevatedButton(
          onPressed: _isSaving ? null : _save,
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.transparent,
            shadowColor: Colors.transparent,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          ),
          child: _isSaving
              ? const SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5),
                )
              : Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(_isEdit ? Icons.save_rounded : Icons.person_add_rounded, color: Colors.white),
                    const SizedBox(width: 10),
                    Text(
                      _isEdit ? 'حفظ التعديلات' : 'إنشاء المستخدم',
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white),
                    ),
                  ],
                ),
        ),
      ),
    );
  }

  // ─────────────── Helpers ───────────────
  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    bool obscure = false,
    TextInputType? keyboardType,
    String? Function(String?)? validator,
  }) {
    return TextFormField(
      controller: controller,
      obscureText: obscure,
      keyboardType: keyboardType,
      validator: validator,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon, color: const Color(0xFF6366F1)),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: Colors.grey[300]!),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0xFF6366F1), width: 2),
        ),
      ),
    );
  }

  InputDecoration _inputDecoration() {
    return InputDecoration(
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: Colors.grey[300]!),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Color(0xFF6366F1), width: 2),
      ),
    );
  }

  BoxDecoration _cardDecoration(Color cardColor, bool isDark) {
    return BoxDecoration(
      color: cardColor,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(
        color: isDark ? Colors.white.withOpacity(0.08) : Colors.black.withOpacity(0.05),
      ),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withOpacity(isDark ? 0.2 : 0.05),
          blurRadius: 12,
          offset: const Offset(0, 4),
        ),
      ],
    );
  }
}
