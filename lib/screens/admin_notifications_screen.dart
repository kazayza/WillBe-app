import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/theme_provider.dart';
import '../services/api_service.dart';

/// ═══════════════════════════════════════════════════════════════
/// 📢 شاشة إشعارات النظام (للأدمن فقط)
///    إرسال إشعارات push لمستخدم معين / صلاحية معينة / الكل
/// ═══════════════════════════════════════════════════════════════
class AdminNotificationsScreen extends StatefulWidget {
  const AdminNotificationsScreen({super.key});

  @override
  State<AdminNotificationsScreen> createState() => _AdminNotificationsScreenState();
}

class _AdminNotificationsScreenState extends State<AdminNotificationsScreen> {
  final _titleController = TextEditingController();
  final _messageController = TextEditingController();

  List<dynamic> _users = [];
  List<String> _roles = [];

  String _targetType = 'all'; // all | role | user
  String? _selectedRole;
  int? _selectedUserId;

  bool _isLoadingUsers = true;
  bool _isSending = false;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() => _isLoadingUsers = true);
    try {
      final users = await ApiService.getAllUsersForNotification();
      // استخراج الأدوار الفريدة
      final rolesSet = <String>{};
      for (var u in users) {
        final role = u['Role']?.toString();
        if (role != null && role.isNotEmpty) rolesSet.add(role);
      }
      setState(() {
        _users = users;
        _roles = rolesSet.toList()..sort();
        _isLoadingUsers = false;
      });
    } catch (e) {
      setState(() => _isLoadingUsers = false);
    }
  }

  Future<void> _send() async {
    if (_titleController.text.trim().isEmpty || _messageController.text.trim().isEmpty) {
      _showSnackBar('العنوان والرسالة مطلوبين', isError: true);
      return;
    }

    setState(() => _isSending = true);

    final title = _titleController.text.trim();
    final message = _messageController.text.trim();

    Map<String, dynamic> result;

    switch (_targetType) {
      case 'user':
        if (_selectedUserId == null) {
          setState(() => _isSending = false);
          _showSnackBar('اختر المستخدم أولاً', isError: true);
          return;
        }
        result = await ApiService.sendNotificationToUser(
          userId: _selectedUserId!,
          title: title,
          body: message,
        );
        break;
      case 'role':
        if (_selectedRole == null) {
          setState(() => _isSending = false);
          _showSnackBar('اختر الصلاحية أولاً', isError: true);
          return;
        }
        result = await ApiService.sendNotificationByRole(
          role: _selectedRole!,
          title: title,
          message: message,
        );
        break;
      default: // all
        result = await ApiService.sendNotificationToAll(
          title: title,
          body: message,
        );
        break;
    }

    setState(() => _isSending = false);

    if (result['success'] == true) {
      _showSnackBar(result['message'] ?? 'تم الإرسال بنجاح ✅');
      _titleController.clear();
      _messageController.clear();
    } else {
      _showSnackBar(result['message'] ?? 'فشل الإرسال', isError: true);
    }
  }

  void _showSnackBar(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message, textAlign: TextAlign.center),
        backgroundColor: isError ? const Color(0xFFEF4444) : const Color(0xFF10B981),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        margin: const EdgeInsets.all(16),
      ),
    );
  }

  @override
  void dispose() {
    _titleController.dispose();
    _messageController.dispose();
    super.dispose();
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
          'إشعارات النظام',
          style: TextStyle(color: textColor, fontWeight: FontWeight.bold),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // عنوان + رسالة
          _buildTextField(_titleController, 'عنوان الإشعار', Icons.title_rounded, isDark),
          const SizedBox(height: 14),
          _buildTextField(
            _messageController,
            'نص الإشعار',
            Icons.message_rounded,
            isDark,
            maxLines: 4,
          ),
          const SizedBox(height: 20),

          // اختيار الهدف
          Text('إرسال إلى:', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: textColor)),
          const SizedBox(height: 12),

          // الكل
          _targetCard('all', 'كل المستخدمين', Icons.public_rounded, isDark, cardColor, textColor),
          // صلاحية معينة
          _targetCard('role', 'صلاحية معينة', Icons.badge_rounded, isDark, cardColor, textColor),
          if (_targetType == 'role') ...[
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              initialValue: _selectedRole,
              isExpanded: true,
              decoration: _inputDecoration(isDark),
              hint: const Text('اختر الصلاحية'),
              items: _roles.map<DropdownMenuItem<String>>((r) {
                return DropdownMenuItem<String>(value: r, child: Text(r));
              }).toList(),
              onChanged: (v) => setState(() => _selectedRole = v),
            ),
          ],
          // مستخدم معين
          _targetCard('user', 'مستخدم معين', Icons.person_rounded, isDark, cardColor, textColor),
          if (_targetType == 'user') ...[
            const SizedBox(height: 10),
            DropdownButtonFormField<int>(
              initialValue: _selectedUserId,
              isExpanded: true,
              decoration: _inputDecoration(isDark),
              hint: const Text('اختر المستخدم'),
              items: _users.map<DropdownMenuItem<int>>((u) {
                final name = u['FullName']?.toString() ?? u['UserName']?.toString() ?? '';
                final role = u['Role']?.toString() ?? '';
                final userId = (u['UserId'] as num?)?.toInt() ?? 0;
                return DropdownMenuItem<int>(
                  value: userId,
                  child: Text(
                    role.isEmpty ? name : '$name ($role)',
                    overflow: TextOverflow.ellipsis,
                  ),
                );
              }).toList(),
              onChanged: (v) => setState(() => _selectedUserId = v),
            ),
          ],

          const SizedBox(height: 24),

          // زر الإرسال
          Container(
            height: 56,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              gradient: _isSending
                  ? LinearGradient(colors: [Colors.grey[400]!, Colors.grey[500]!])
                  : const LinearGradient(colors: [Color(0xFFEF4444), Color(0xFFDC2626)]),
            ),
            child: ElevatedButton(
              onPressed: _isSending ? null : _send,
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.transparent,
                shadowColor: Colors.transparent,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              ),
              child: _isSending
                  ? const SizedBox(
                      width: 24,
                      height: 24,
                      child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5),
                    )
                  : const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.send_rounded, color: Colors.white),
                        SizedBox(width: 10),
                        Text(
                          'إرسال الإشعار',
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white),
                        ),
                      ],
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTextField(
    TextEditingController controller,
    String label,
    IconData icon,
    bool isDark, {
    int maxLines = 1,
  }) {
    return TextField(
      controller: controller,
      maxLines: maxLines,
      style: TextStyle(color: isDark ? Colors.white : Colors.black87, fontSize: 15),
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon, color: const Color(0xFFEF4444)),
        filled: true,
        fillColor: isDark ? const Color(0xFF1E1E2E) : Colors.white,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: isDark ? Colors.grey[800]! : Colors.grey[200]!),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0xFFEF4444), width: 2),
        ),
      ),
    );
  }

  Widget _targetCard(String value, String label, IconData icon, bool isDark, Color cardColor, Color textColor) {
    final selected = _targetType == value;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: GestureDetector(
        onTap: () => setState(() => _targetType = value),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            color: selected ? const Color(0xFFEF4444).withOpacity(0.1) : cardColor,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected ? const Color(0xFFEF4444) : Colors.transparent,
              width: 1.5,
            ),
          ),
          child: Row(
            children: [
              Icon(icon, size: 20, color: selected ? const Color(0xFFEF4444) : Colors.grey),
              const SizedBox(width: 12),
              Text(
                label,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: selected ? FontWeight.bold : FontWeight.normal,
                  color: textColor,
                ),
              ),
              const Spacer(),
              if (selected)
                const Icon(Icons.check_circle_rounded, color: Color(0xFFEF4444), size: 20)
              else
                Icon(Icons.circle_outlined, color: Colors.grey[400], size: 20),
            ],
          ),
        ),
      ),
    );
  }

  InputDecoration _inputDecoration(bool isDark) {
    return InputDecoration(
      filled: true,
      fillColor: isDark ? const Color(0xFF1E1E2E) : Colors.white,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: isDark ? Colors.grey[800]! : Colors.grey[200]!),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Color(0xFFEF4444), width: 2),
      ),
    );
  }
}
