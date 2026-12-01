import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/user_management_models.dart';
import '../providers/auth_provider.dart';
import '../providers/theme_provider.dart';
import '../services/api_service.dart';
import 'user_form_screen.dart';

/// ═══════════════════════════════════════════════════════════════
/// 👥 شاشة قائمة المستخدمين (إدارة المستخدمين والصلاحيات)
/// ═══════════════════════════════════════════════════════════════
class UsersListScreen extends StatefulWidget {
  const UsersListScreen({super.key});

  @override
  State<UsersListScreen> createState() => _UsersListScreenState();
}

// أنواع الفلترة
enum _UserFilter { all, active, inactive }

class _UsersListScreenState extends State<UsersListScreen> {
  List<UserListItem> _users = [];
  _UserFilter _filter = _UserFilter.all;
  String _searchQuery = '';
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadUsers();
  }

  Future<void> _loadUsers() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final data = await ApiService.getAllUsers();
      setState(() {
        _users = data.map((e) => UserListItem.fromJson(e)).toList();
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _error = e.toString().replaceAll('Exception:', '').trim();
        _isLoading = false;
      });
    }
  }

  // ─────────────── إحصائيات ───────────────
  int get _totalCount => _users.length;
  int get _activeCount => _users.where((u) => u.isActive).length;
  int get _inactiveCount => _users.where((u) => !u.isActive).length;

  // ─────────────── الفلترة + البحث ───────────────
  List<UserListItem> get _filteredUsers {
    return _users.where((u) {
      // فلتر الحالة
      final matchesFilter = switch (_filter) {
        _UserFilter.all => true,
        _UserFilter.active => u.isActive,
        _UserFilter.inactive => !u.isActive,
      };

      if (!matchesFilter) return false;

      // البحث بالاسم أو اسم المستخدم
      if (_searchQuery.trim().isEmpty) return true;
      final q = _searchQuery.trim().toLowerCase();
      return u.fullName.toLowerCase().contains(q) ||
          u.userName.toLowerCase().contains(q);
    }).toList();
  }

  // ─────────────── عمليات ───────────────
  Future<void> _toggleActive(UserListItem user, bool value) async {
    try {
      await ApiService.toggleUserActive(user.userId, value,
          actorName: Provider.of<AuthProvider>(context, listen: false)
              .user
              ?.fullName);
      _showSnackBar(value ? 'تم تفعيل المستخدم' : 'تم تعطيل المستخدم',
          color: const Color(0xFF10B981));
      _loadUsers();
    } catch (e) {
      _showSnackBar('فشل تحديث حالة المستخدم', color: const Color(0xFFEF4444));
    }
  }

  Future<void> _deleteUser(UserListItem user) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('حذف مستخدم'),
        content: Text(
          'هل أنت متأكد من حذف المستخدم "${user.fullName.isEmpty ? user.userName : user.fullName}" نهائياً؟',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('إلغاء'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFEF4444)),
            child: const Text('حذف', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    try {
      await ApiService.deleteUser(user.userId,
          actorName: Provider.of<AuthProvider>(context, listen: false)
              .user
              ?.fullName);
      _showSnackBar('تم حذف المستخدم بنجاح', color: const Color(0xFF10B981));
      _loadUsers();
    } catch (e) {
      _showSnackBar('فشل حذف المستخدم', color: const Color(0xFFEF4444));
    }
  }

  Future<void> _resetPassword(UserListItem user) async {
    final controller = TextEditingController();
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text('إعادة تعيين كلمة مرور "${user.fullName.isEmpty ? user.userName : user.fullName}"'),
        content: TextField(
          controller: controller,
          obscureText: true,
          autofocus: true,
          decoration: InputDecoration(
            labelText: 'كلمة المرور الجديدة',
            prefixIcon: const Icon(Icons.lock_reset_rounded, color: Color(0xFF6366F1)),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('إلغاء'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF6366F1)),
            child: const Text('حفظ', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (result == null || result.isEmpty) return;

    try {
      await ApiService.resetUserPassword(user.userId, result);
      _showSnackBar('تم إعادة تعيين كلمة المرور بنجاح', color: const Color(0xFF10B981));
    } catch (e) {
      _showSnackBar('فشل إعادة تعيين كلمة المرور', color: const Color(0xFFEF4444));
    }
  }

  void _showSnackBar(String message, {required Color color}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message, textAlign: TextAlign.center),
        backgroundColor: color,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        margin: const EdgeInsets.all(16),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Provider.of<ThemeProvider>(context).isDark;
    final bg = isDark ? const Color(0xFF0F0F1E) : const Color(0xFFF5F7FA);

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        elevation: 0,
        backgroundColor: Colors.transparent,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new_rounded,
              color: isDark ? Colors.white : Colors.black87),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'المستخدمين',
          style: TextStyle(
            color: isDark ? Colors.white : const Color(0xFF1F2937),
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          final result = await Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const UserFormScreen()),
          );
          if (result == true) _loadUsers();
        },
        backgroundColor: const Color(0xFF6366F1),
        icon: const Icon(Icons.person_add_rounded, color: Colors.white),
        label: const Text(
          'مستخدم جديد',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                _buildHeader(isDark),
                _buildSearchAndFilter(isDark),
                Expanded(child: _buildList(isDark)),
              ],
            ),
    );
  }

  // ═══════════════ الهيدر: إحصائيات المستخدمين ═══════════════
  Widget _buildHeader(bool isDark) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 4, 16, 0),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF6366F1), Color(0xFF8B5CF6)],
        ),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF6366F1).withOpacity(0.35),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Row(
        children: [
          _statCard('إجمالي المستخدمين', _totalCount, Icons.people_rounded,
              Colors.white),
          _statDivider(),
          _statCard('نشط', _activeCount, Icons.check_circle_rounded,
              const Color(0xFFA7F3D0)),
          _statDivider(),
          _statCard('موقوف', _inactiveCount, Icons.block_rounded,
              const Color(0xFFFECACA)),
        ],
      ),
    );
  }

  Widget _statCard(String label, int count, IconData icon, Color color) {
    return Expanded(
      child: Column(
        children: [
          Icon(icon, color: color, size: 26),
          const SizedBox(height: 8),
          Text(
            '$count',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 24,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.white.withOpacity(0.85),
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }

  Widget _statDivider() {
    return Container(
      width: 1,
      height: 55,
      color: Colors.white.withOpacity(0.25),
    );
  }

  // ═══════════════ البحث + الفلترة ═══════════════
  Widget _buildSearchAndFilter(bool isDark) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: Column(
        children: [
          // حقل البحث
          TextField(
            onChanged: (v) => setState(() => _searchQuery = v),
            decoration: InputDecoration(
              hintText: 'بحث بالاسم أو اسم المستخدم...',
              prefixIcon: const Icon(Icons.search_rounded, color: Color(0xFF6366F1)),
              suffixIcon: _searchQuery.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.clear_rounded),
                      onPressed: () => setState(() => _searchQuery = ''),
                    )
                  : null,
              filled: true,
              fillColor: isDark ? const Color(0xFF1E1E2E) : Colors.white,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide.none,
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide(
                  color: isDark ? Colors.white.withOpacity(0.08) : Colors.black.withOpacity(0.05),
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          // أزرار الفلترة
          Row(
            children: [
              _filterChip(_UserFilter.all, 'الكل', _totalCount, isDark),
              const SizedBox(width: 8),
              _filterChip(_UserFilter.active, 'نشط', _activeCount, isDark),
              const SizedBox(width: 8),
              _filterChip(_UserFilter.inactive, 'موقوف', _inactiveCount, isDark),
            ],
          ),
        ],
      ),
    );
  }

  Widget _filterChip(_UserFilter filter, String label, int count, bool isDark) {
    final selected = _filter == filter;
    Color accent;
    switch (filter) {
      case _UserFilter.active:
        accent = const Color(0xFF10B981);
        break;
      case _UserFilter.inactive:
        accent = const Color(0xFFEF4444);
        break;
      default:
        accent = const Color(0xFF6366F1);
    }

    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _filter = filter),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: selected
                ? accent
                : (isDark ? const Color(0xFF1E1E2E) : Colors.white),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected ? accent : (isDark ? Colors.white.withOpacity(0.08) : Colors.black.withOpacity(0.06)),
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: selected ? Colors.white : (isDark ? Colors.white70 : Colors.grey[700]),
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: selected
                      ? Colors.white.withOpacity(0.2)
                      : accent.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  '$count',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: selected ? Colors.white : accent,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ═══════════════ القائمة ═══════════════
  Widget _buildList(bool isDark) {
    if (_error != null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.error_outline_rounded, size: 60, color: Colors.grey[400]),
            const SizedBox(height: 16),
            Text(_error!, style: TextStyle(color: Colors.grey[600])),
            const SizedBox(height: 16),
            ElevatedButton(onPressed: _loadUsers, child: const Text('إعادة المحاولة')),
          ],
        ),
      );
    }

    final list = _filteredUsers;

    if (list.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.search_off_rounded, size: 80, color: Colors.grey[300]),
            const SizedBox(height: 16),
            Text(
              _filter == _UserFilter.all ? 'لا يوجد مستخدمين' : 'لا توجد نتائج مطابقة',
              style: TextStyle(color: Colors.grey[500], fontSize: 16),
            ),
          ],
        ),
      );
    }

    final cardColor = isDark ? const Color(0xFF1E1E2E) : Colors.white;

    return RefreshIndicator(
      onRefresh: _loadUsers,
      child: ListView.builder(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
        itemCount: list.length,
        itemBuilder: (context, index) {
          return _buildUserCard(list[index], isDark, cardColor);
        },
      ),
    );
  }

  Widget _buildUserCard(UserListItem user, bool isDark, Color cardColor) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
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
      ),
      child: Row(
        children: [
          // Avatar
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: user.isActive
                    ? const [Color(0xFF6366F1), Color(0xFF8B5CF6)]
                    : [Colors.grey[400]!, Colors.grey[500]!],
              ),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Center(
              child: Text(
                user.fullName.isNotEmpty ? user.fullName.characters.first : '؟',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
          const SizedBox(width: 14),

          // Info
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  user.fullName.isNotEmpty ? user.fullName : user.userName,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: isDark ? Colors.white : const Color(0xFF1F2937),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '@${user.userName}',
                  style: TextStyle(fontSize: 13, color: Colors.grey[500]),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    _roleBadge(user.role),
                    if (!user.isActive) ...[
                      const SizedBox(width: 8),
                      _inactiveBadge(),
                    ],
                  ],
                ),
              ],
            ),
          ),

          // Actions
          Column(
            children: [
              Switch(
                value: user.isActive,
                activeColor: const Color(0xFF10B981),
                onChanged: (v) => _toggleActive(user, v),
              ),
              PopupMenuButton<String>(
                icon: Icon(Icons.more_vert_rounded, color: Colors.grey[500]),
                onSelected: (value) async {
                  if (value == 'edit') {
                    final result = await Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => UserFormScreen(userId: user.userId)),
                    );
                    if (result == true) _loadUsers();
                  } else if (value == 'reset') {
                    _resetPassword(user);
                  } else if (value == 'delete') {
                    _deleteUser(user);
                  }
                },
                itemBuilder: (context) => [
                  const PopupMenuItem(
                    value: 'edit',
                    child: Row(children: [
                      Icon(Icons.edit_rounded, size: 18, color: Color(0xFF6366F1)),
                      SizedBox(width: 8),
                      Text('تعديل'),
                    ]),
                  ),
                  const PopupMenuItem(
                    value: 'reset',
                    child: Row(children: [
                      Icon(Icons.lock_reset_rounded, size: 18, color: Color(0xFFF59E0B)),
                      SizedBox(width: 8),
                      Text('إعادة تعيين كلمة المرور'),
                    ]),
                  ),
                  const PopupMenuItem(
                    value: 'delete',
                    child: Row(children: [
                      Icon(Icons.delete_rounded, size: 18, color: Color(0xFFEF4444)),
                      SizedBox(width: 8),
                      Text('حذف'),
                    ]),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _roleBadge(String role) {
    Color color;
    switch (role) {
      case 'Admin':
        color = const Color(0xFF8B5CF6);
        break;
      case 'AccountantUser':
        color = const Color(0xFF10B981);
        break;
      case 'PRUser':
        color = const Color(0xFF4FACFE);
        break;
      case 'HRUser':
        color = const Color(0xFFF59E0B);
        break;
      default:
        color = const Color(0xFF6B7280);
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        role,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.bold,
          color: color,
        ),
      ),
    );
  }

  Widget _inactiveBadge() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xFFEF4444).withOpacity(0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: const Text(
        'موقوف',
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.bold,
          color: Color(0xFFEF4444),
        ),
      ),
    );
  }
}
