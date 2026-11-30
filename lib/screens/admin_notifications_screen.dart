import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/theme_provider.dart';
import '../services/api_service.dart';

/// ═══════════════════════════════════════════════════════════════
/// 📢 شاشة إشعارات النظام (للأدمن فقط)
///    إرسال إشعارات push لمستخدم معين / صلاحية معينة / الكل
///    قائمة المستخدمين تعرض النشطين فقط (الخادم يرشّح بـ IsActive)
/// ═══════════════════════════════════════════════════════════════
class AdminNotificationsScreen extends StatefulWidget {
  const AdminNotificationsScreen({super.key});

  @override
  State<AdminNotificationsScreen> createState() =>
      _AdminNotificationsScreenState();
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

  // ═══════════════ لوحة الألوان — كحلي وذهبي ═══════════════
  static const _navy = Color(0xFF16233F);
  static const _green = Color(0xFF159A66);
  static const _red = Color(0xFFC93B3B);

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
    if (_titleController.text.trim().isEmpty ||
        _messageController.text.trim().isEmpty) {
      _showSnackBar('العنوان والرسالة مطلوبان', isError: true);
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
      _showSnackBar(result['message'] ?? 'تم الإرسال بنجاح');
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
        backgroundColor: isError ? _red : _green,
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

  String _userName(dynamic u) =>
      u['FullName']?.toString() ?? u['UserName']?.toString() ?? '';

  /// نص ملخص المستقبلين قبل الإرسال
  (String, bool) get _summary {
    switch (_targetType) {
      case 'role':
        if (_selectedRole == null) {
          return ('اختر الصلاحية لمعرفة من سيصلهم الإشعار', false);
        }
        final count =
            _users.where((u) => u['Role']?.toString() == _selectedRole).length;
        return ('سيصل هذا الإشعار إلى $count من مستخدمي صلاحية «$_selectedRole»', true);
      case 'user':
        if (_selectedUserId == null) {
          return ('اختر المستخدم لمعرفة من سيصله الإشعار', false);
        }
        final user = _users.firstWhere(
          (u) => (u['UserId'] as num?)?.toInt() == _selectedUserId,
          orElse: () => null,
        );
        return ('سيصل هذا الإشعار إلى: ${_userName(user)} فقط', true);
      default:
        return ('سيصل هذا الإشعار إلى كل المستخدمين النشطين (${_users.length})', true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Provider.of<ThemeProvider>(context).isDark;
    final bg = isDark ? const Color(0xFF0E1420) : const Color(0xFFF2F4F9);
    final surface = isDark ? const Color(0xFF1A2438) : Colors.white;
    final muted = isDark ? const Color(0xFF212D47) : const Color(0xFFEEF2F9);
    final text = isDark ? Colors.white : _navy;
    final sub = isDark ? const Color(0xFF9DB0CC) : const Color(0xFF5A6B8A);
    final border =
        isDark ? const Color(0xFF2A3A5C) : const Color(0xFFC9D3E4);

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: _navy,
        foregroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded,
              color: Colors.white, size: 19),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          'إشعارات النظام',
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // ═══════════ بطاقة التأليف ═══════════
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
                color: surface, borderRadius: BorderRadius.circular(28)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('إشعار جديد',
                    style: TextStyle(
                        fontSize: 15, fontWeight: FontWeight.w800, color: text)),
                const SizedBox(height: 13),
                _fieldLabel('عنوان الإشعار', sub),
                _buildTextField(
                  _titleController,
                  'مثال: اجتماع أولياء الأمور',
                  Icons.title_rounded,
                  isDark,
                  muted,
                  text,
                ),
                const SizedBox(height: 13),
                _fieldLabel('نص الإشعار', sub),
                _buildTextField(
                  _messageController,
                  'اكتب نص الإشعار هنا...',
                  Icons.message_rounded,
                  isDark,
                  muted,
                  text,
                  maxLines: 4,
                ),
                const SizedBox(height: 6),
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: Text('${_messageController.text.length} حرف',
                      style: TextStyle(fontSize: 10, color: sub)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // ═══════════ بطاقة الهدف ═══════════
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
                color: surface, borderRadius: BorderRadius.circular(28)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('إرسال إلى',
                    style: TextStyle(
                        fontSize: 15, fontWeight: FontWeight.w800, color: text)),
                const SizedBox(height: 13),
                // زر مقسّم
                Container(
                  decoration: BoxDecoration(
                    color: muted,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  padding: const EdgeInsets.all(3),
                  child: Row(
                    children: [
                      ('all', 'الكل'),
                      ('role', 'صلاحية'),
                      ('user', 'مستخدم'),
                    ].map((t) {
                      final selected = _targetType == t.$1;
                      return Expanded(
                        child: GestureDetector(
                          onTap: () => setState(() => _targetType = t.$1),
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            decoration: BoxDecoration(
                              color: selected ? _navy : Colors.transparent,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(t.$2,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: selected ? Colors.white : sub)),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),
                if (_isLoadingUsers) ...[
                  const SizedBox(height: 18),
                  const Center(
                    child: SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                          strokeWidth: 2.5, color: _navy),
                    ),
                  ),
                ] else if (_targetType == 'role') ...[
                  const SizedBox(height: 13),
                  DropdownButtonFormField<String>(
                    initialValue: _selectedRole,
                    isExpanded: true,
                    decoration: _inputDecoration('اختر الصلاحية', muted, border),
                    hint: const Text('اختر الصلاحية'),
                    items: _roles.map<DropdownMenuItem<String>>((r) {
                      return DropdownMenuItem<String>(
                          value: r, child: Text(r));
                    }).toList(),
                    onChanged: (v) => setState(() => _selectedRole = v),
                  ),
                ] else if (_targetType == 'user') ...[
                  const SizedBox(height: 13),
                  DropdownButtonFormField<int>(
                    initialValue: _selectedUserId,
                    isExpanded: true,
                    decoration: _inputDecoration('اختر المستخدم', muted, border),
                    hint: const Text('اختر المستخدم'),
                    items: _users.map<DropdownMenuItem<int>>((u) {
                      final name = _userName(u);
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
                  const SizedBox(height: 9),
                  Text(
                      'يظهر المستخدمون النشطون فقط — ${_users.length} مستخدمًا نشطًا',
                      style: TextStyle(fontSize: 11, color: sub)),
                ],
                const SizedBox(height: 13),
                // ملخص المستقبلين
                Builder(builder: (_) {
                  final (summaryText, ready) = _summary;
                  return Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 15, vertical: 12),
                    decoration: BoxDecoration(
                      color: ready
                          ? (isDark
                              ? const Color(0xFF14382A)
                              : const Color(0xFFE4F6EE))
                          : muted,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 30,
                          height: 30,
                          decoration: BoxDecoration(
                            color: ready
                                ? _green.withOpacity(0.18)
                                : sub.withOpacity(0.15),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(
                              ready
                                  ? Icons.check_rounded
                                  : Icons.info_outline_rounded,
                              size: 16,
                              color: ready ? _green : sub),
                        ),
                        const SizedBox(width: 9),
                        Expanded(
                          child: Text(summaryText,
                              style: TextStyle(
                                  fontSize: 12,
                                  color: text,
                                  fontWeight:
                                      ready ? FontWeight.w700 : FontWeight.normal)),
                        ),
                      ],
                    ),
                  );
                }),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // ═══════════ زر الإرسال ═══════════
          SizedBox(
            height: 56,
            child: ElevatedButton(
              onPressed: _isSending ? null : _send,
              style: ElevatedButton.styleFrom(
                backgroundColor: _navy,
                disabledBackgroundColor: _navy.withOpacity(0.55),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(999)),
                elevation: 0,
              ),
              child: _isSending
                  ? const SizedBox(
                      width: 24,
                      height: 24,
                      child: CircularProgressIndicator(
                          color: Colors.white, strokeWidth: 2.5),
                    )
                  : const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.send_rounded, color: Colors.white, size: 19),
                        SizedBox(width: 9),
                        Text(
                          'إرسال الإشعار',
                          style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: Colors.white),
                        ),
                      ],
                    ),
            ),
          ),
          const SizedBox(height: 11),
          Text('يصل الإشعار كتنبيه فوري على هاتف المستقبل',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 11, color: sub)),
        ],
      ),
    );
  }

  Widget _fieldLabel(String label, Color sub) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(label, style: TextStyle(fontSize: 11, color: sub)),
    );
  }

  Widget _buildTextField(
    TextEditingController controller,
    String hint,
    IconData icon,
    bool isDark,
    Color fill,
    Color text, {
    int maxLines = 1,
  }) {
    return TextField(
      controller: controller,
      maxLines: maxLines,
      onChanged: (_) => setState(() {}),
      style: TextStyle(color: text, fontSize: 14),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: const TextStyle(color: Color(0xFF8494B3), fontSize: 13),
        prefixIcon: Icon(icon, color: _navy, size: 19),
        filled: true,
        fillColor: fill,
        border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide.none),
        enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide.none),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: _navy, width: 1.5),
        ),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      ),
    );
  }

  InputDecoration _inputDecoration(String hint, Color fill, Color border) {
    return InputDecoration(
      hintText: hint,
      filled: true,
      fillColor: fill,
      border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
      enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: _navy, width: 1.5),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
    );
  }
}
