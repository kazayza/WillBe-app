import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';
import '../providers/theme_provider.dart';
import '../services/api_service.dart';
import '../services/update_service.dart';
import '../models/dashboard_model.dart';
import '../config/app_sections.dart';

// Screens imports
import 'login_screen.dart';
import 'children_list_screen.dart';
import 'child_form_screen.dart';
import 'employees_list_screen.dart';
import 'employee_attendance_screen.dart';
import 'expenses_list_screen.dart';
import 'section_screens_page.dart'; 
import 'change_password_screen.dart';
import 'font_settings_screen.dart';
import '../widgets/home_checkin_card.dart';
import 'notifications_screen.dart';
import 'tasks_list_screen.dart';
import 'add_expense_screen.dart';
import 'general_income_screen.dart';
import 'payroll_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'debts_screen.dart';
import 'children_review_screen.dart';
import 'stock_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with TickerProviderStateMixin {
  // ═══════════════════════════════════════════════════════════════════════════
  // المتغيرات
  // ═══════════════════════════════════════════════════════════════════════════
  
  DashboardStats? stats;
  bool isLoading = true;
  bool isRefreshing = false;
  int _pendingTasksCount = 0;
  int _unreadNotificationsCount = 0;
  List<Map<String, dynamic>> _todayBirthdays = [];
  List<Map<String, dynamic>> _upcomingBirthdays = [];
  final List<Map<String, dynamic>> _alerts = [];
  bool _hasUpdate = false; // 🆕 حالة وجود تحديث

  // Animation Controllers
  late AnimationController _fadeController;
  late AnimationController _slideController;
  late AnimationController _scaleController;
  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideAnimation;

  // Scroll Controller
  final ScrollController _scrollController = ScrollController();
  bool _isScrolled = false;

  // نظرة سريعة: تمرير أفقي + مؤشر النقاط
  final PageController _statsPageController = PageController();
  final ValueNotifier<int> _statsDotNotifier = ValueNotifier<int>(0);

  // الوصول السريع: اختيار المستخدم المحفوظ (معرّفات الإجراءات بالترتيب)
  List<String>? _quickIds;

  @override
  void initState() {
    super.initState();
    _setupAnimations();
    _setupScrollListener();
    _loadQuickIds();
    _loadAllData();
    _loadUnreadNotificationsCount();
  }

  Future<void> _loadQuickIds() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getStringList('qa_ids_v1');
      if (saved != null && mounted) setState(() => _quickIds = saved);
    } catch (_) {}
  }

  Future<void> _saveQuickIds(List<String> ids) async {
    setState(() => _quickIds = ids);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList('qa_ids_v1', ids);
    } catch (_) {}
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // إعداد الـ Animations
  // ═══════════════════════════════════════════════════════════════════════════

  void _setupAnimations() {
    _fadeController = AnimationController(
      duration: const Duration(milliseconds: 800),
      vsync: this,
    );

    _slideController = AnimationController(
      duration: const Duration(milliseconds: 600),
      vsync: this,
    );

    _scaleController = AnimationController(
      duration: const Duration(milliseconds: 400),
      vsync: this,
    );

    _fadeAnimation = Tween<double>(begin: 0, end: 1).animate(
      CurvedAnimation(parent: _fadeController, curve: Curves.easeOut),
    );

    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, 0.1),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _slideController, curve: Curves.easeOutCubic));
  }

  void _setupScrollListener() {
    _scrollController.addListener(() {
      if (_scrollController.offset > 50 && !_isScrolled) {
        setState(() => _isScrolled = true);
      } else if (_scrollController.offset <= 50 && _isScrolled) {
        setState(() => _isScrolled = false);
      }
    });
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // تحميل البيانات
  // ═══════════════════════════════════════════════════════════════════════════

  Future<void> _loadAllData() async {
    if (!mounted) return;
    
    setState(() => isLoading = true);

    await Future.wait([
      _loadStats(),
      _loadPendingTasks(),
      _loadTodayBirthdays(),
      _loadUpcomingBirthdays(),
      _loadAlerts(),
    ]);

    if (mounted) {
      setState(() => isLoading = false);
      _fadeController.forward();
      _slideController.forward();
      _checkForUpdates();
    }
  }

  // 🆕 فحص التحديث: يحدّث الشارة + يعرض الدايلوج لو فيه تحديث
  Future<void> _checkForUpdates() async {
    final hasUpdate = await UpdateService.hasUpdateAvailable();
    if (mounted && hasUpdate != _hasUpdate) {
      setState(() => _hasUpdate = hasUpdate);
    }

    // ✅ الدايلوج التلقائي لو فيه تحديث (زي ما كان)
    if (mounted && hasUpdate) {
      UpdateService.showUpdateDialogIfNeeded(context);
    }
  }

   Future<void> _loadUnreadNotificationsCount() async {
   final authProvider = Provider.of<AuthProvider>(context, listen: false);
   final userId = authProvider.user?.userId;
  
   if (userId != null) {
    final count = await ApiService.getUnreadNotificationsCount(userId);
    setState(() {
      _unreadNotificationsCount = count;
    });
    }
  }

  Future<void> _refreshData() async {
    if (isRefreshing) return;
    
    setState(() => isRefreshing = true);
    HapticFeedback.mediumImpact();

    await Future.wait([
      _loadStats(),
      _loadPendingTasks(),
      _loadTodayBirthdays(),
      _loadUpcomingBirthdays(),
    ]);

    if (mounted) {
      setState(() => isRefreshing = false);
    }
  }

  Future<void> _loadStats() async {
    try {
      final data = await ApiService.get('dashboard');
      if (mounted) {
        setState(() => stats = DashboardStats.fromJson(data));
      }
    } catch (e) {
      debugPrint('Error loading stats: $e');
    }
  }

  Future<void> _loadPendingTasks() async {
    try {
      final auth = Provider.of<AuthProvider>(context, listen: false);
      final empId = auth.empId;
      if (empId != null) {
        final data = await ApiService.get('tasks/$empId?status=Pending');
        if (mounted && data is List) {
          setState(() => _pendingTasksCount = data.length);
        }
      }
    } catch (e) {
      debugPrint('Error loading tasks: $e');
    }
  }

  Future<void> _loadTodayBirthdays() async {
    try {
      final data = await ApiService.get('children/birthdays/today');
      if (mounted && data is List) {
        setState(() => _todayBirthdays = data.cast<Map<String, dynamic>>());
      }
    } catch (e) {
      debugPrint('Error loading birthdays: $e');
    }
  }

  Future<void> _loadUpcomingBirthdays() async {
    try {
      final data = await ApiService.getUpcomingBirthdays();
      if (mounted && data is List) {
        setState(() => _upcomingBirthdays = data.cast<Map<String, dynamic>>());
      }
    } catch (e) {
      debugPrint('Error loading upcoming birthdays: $e');
    }
  }

  Future<void> _loadAlerts() async {
    // يمكن إضافة API لاحقاً
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // Helper Methods
  // ═══════════════════════════════════════════════════════════════════════════

  String _getTodayDate() {
    final now = DateTime.now();
    final days = ['الأحد', 'الإثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة', 'السبت'];
    final months = [
      'يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو',
      'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر'
    ];
    return '${days[now.weekday % 7]}، ${now.day} ${months[now.month - 1]}';
  }

  String _getInitials(String name) {
    final parts = name.trim().split(' ');
    if (parts.isEmpty) return "م";
    if (parts.length == 1) return parts[0].isNotEmpty ? parts[0][0] : "م";
    return "${parts[0][0]}${parts[1][0]}";
  }

  String _formatNumber(num number) {
    if (number >= 1000000) {
      return '${(number / 1000000).toStringAsFixed(1)}M';
    } else if (number >= 1000) {
      return '${(number / 1000).toStringAsFixed(1)}K';
    }
    return number.toStringAsFixed(0);
  }

  @override
  void dispose() {
    _fadeController.dispose();
    _slideController.dispose();
    _scaleController.dispose();
    _scrollController.dispose();
    _statsPageController.dispose();
    _statsDotNotifier.dispose();
    super.dispose();
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // Build Method
  // ═══════════════════════════════════════════════════════════════════════════

  @override
  Widget build(BuildContext context) {
    final auth = Provider.of<AuthProvider>(context);
    final user = auth.user;
    final themeProvider = Provider.of<ThemeProvider>(context);
    final isDark = themeProvider.isDark;

    // تغيير لون الـ Status Bar
    SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: _isScrolled ? (isDark ? Brightness.light : Brightness.dark) : Brightness.light,
    ));

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF0F0F1E) : const Color(0xFFF8FAFC),
      drawer: _buildDrawer(auth, user, isDark),
      body: isLoading
          ? _buildLoadingWidget(isDark)
          : RefreshIndicator(
              onRefresh: _refreshData,
              color: const Color(0xFF6366F1),
              backgroundColor: isDark ? const Color(0xFF1E1E2E) : Colors.white,
              child: CustomScrollView(
                controller: _scrollController,
                physics: const BouncingScrollPhysics(
                  parent: AlwaysScrollableScrollPhysics(),
                ),
                slivers: [
                  // ═══════════════════════════════════════════════════════
                  // الـ Header
                  // ═══════════════════════════════════════════════════════
                  _buildSliverAppBar(user, isDark, themeProvider),

                  // ═══════════════════════════════════════════════════════
                  // المحتوى الرئيسي
                  // ═══════════════════════════════════════════════════════
                  SliverToBoxAdapter(
                    child: FadeTransition(
                      opacity: _fadeAnimation,
                      child: SlideTransition(
                        position: _slideAnimation,
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(20, 0, 20, 30),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const SizedBox(height: 20),

                              // 🕐 بطاقة الحضور — أمام الموظف فور فتح التطبيق
                              if (user?.empId != null) ...[
                                HomeCheckinCard(
                                    empId: user!.empId!, isDark: isDark),
                                const SizedBox(height: 24),
                              ],

                              // 2️⃣ Stats Section
                              _buildStatsSection(isDark, auth),
                              const SizedBox(height: 28),

                              // 3️⃣ Quick Actions
                              _buildQuickActionsSection(isDark, auth),
                              const SizedBox(height: 28),

                              // 4️⃣ Alerts Section (لو فيه)
                              if (_todayBirthdays.isNotEmpty || _upcomingBirthdays.isNotEmpty || _pendingTasksCount > 0)
                                _buildAlertsSection(isDark),
                              if (_todayBirthdays.isNotEmpty || _upcomingBirthdays.isNotEmpty || _pendingTasksCount > 0)
                                const SizedBox(height: 28),

                              // 5️⃣ Main Sections
                              _buildMainSections(isDark, auth),
                              const SizedBox(height: 28),

                              // 6️⃣ Financial Overview
                              if (auth.canView('frm_income') || auth.canView('frm_expenses'))
                                _buildFinancialOverview(isDark),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
    );
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // 🎨 SLIVER APP BAR
  // ═══════════════════════════════════════════════════════════════════════════

  Widget _buildSliverAppBar(dynamic user, bool isDark, ThemeProvider themeProvider) {
    return SliverAppBar(
      expandedHeight: 150,
      floating: true,
      pinned: true,
      elevation: 0,
      backgroundColor: _isScrolled
          ? (isDark ? const Color(0xFF1A1A2E) : Colors.white)
          : Colors.transparent,
      flexibleSpace: FlexibleSpaceBar(
        background: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color(0xFF6366F1),
                Color(0xFF8B5CF6),
                Color(0xFFA855F7),
              ],
            ),
          ),
          child: Stack(
            children: [
              // Decorative circles
              Positioned(
                right: -50,
                top: -50,
                child: Container(
                  width: 200,
                  height: 200,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white.withOpacity(0.1),
                  ),
                ),
              ),
              Positioned(
                left: -30,
                bottom: -30,
                child: Container(
                  width: 120,
                  height: 120,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white.withOpacity(0.08),
                  ),
                ),
              ),

              // شعار الحضانة — علامة مائية فاتحة، مقصوص بدائرة
              // حتى لا تظهر حواف المربع (الملف بخلفية صلبة)
              Positioned(
                left: -38,
                top: -28,
                child: Opacity(
                  opacity: 0.13,
                  child: ClipOval(
                    child: Image.asset(
                      'assets/images/logo.png',
                      width: 185,
                      height: 185,
                      fit: BoxFit.cover,
                    ),
                  ),
                ),
              ),

              // Content — صورة المستخدم واسمه واسم الحضانة
              Positioned(
                bottom: 18,
                left: 20,
                right: 20,
                child: Row(
                  children: [
                    // Avatar with gradient border
                    Container(
                      padding: const EdgeInsets.all(2.5),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Colors.white, Color(0xFFEC4899)],
                        ),
                        borderRadius: BorderRadius.circular(19),
                      ),
                      child: HomeUserAvatar(
                        empId: user?.empId,
                        fullName: user?.fullName ?? "مستخدم",
                        isDark: isDark,
                      ),
                    ),
                    const SizedBox(width: 13),

                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Text(
                            "Will Be Kindergarten",
                            style: TextStyle(
                              color: Colors.white70,
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                              letterSpacing: 0.4,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            user?.fullName ?? "مستخدم",
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 19,
                              fontWeight: FontWeight.bold,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 7),
                          Row(
                            children: [
                              // Role Badge — زجاجي
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 9,
                                  vertical: 3.5,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white.withOpacity(0.22),
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(
                                      Icons.verified_rounded,
                                      color: Colors.white,
                                      size: 12,
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      user?.role ?? "مستخدم",
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 7),

                              // Date — زجاجي
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 9,
                                  vertical: 3.5,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white.withOpacity(0.22),
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(
                                      Icons.calendar_today_rounded,
                                      color: Colors.white,
                                      size: 11,
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      _getTodayDate(),
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),

      // Leading - Menu
      leading: Builder(
        builder: (context) => Padding(
          padding: const EdgeInsets.all(8),
          child: _buildAppBarButton(
            icon: Icons.menu_rounded,
            onTap: () => Scaffold.of(context).openDrawer(),
            isScrolled: _isScrolled,
            isDark: isDark,
          ),
        ),
      ),

      // Actions
      actions: [
        // Notifications
        _buildAppBarButton(
          icon: Icons.notifications_outlined,
          badge: _unreadNotificationsCount,
          onTap: () => _showNotificationsSheet(isDark),
          isScrolled: _isScrolled,
          isDark: isDark,
        ),
        const SizedBox(width: 4),

        // Theme Toggle
        _buildAppBarButton(
          icon: isDark ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
          onTap: () {
            HapticFeedback.lightImpact();
            themeProvider.toggleTheme();
          },
          isScrolled: _isScrolled,
          isDark: isDark,
        ),
        const SizedBox(width: 12),
      ],
    );
  }

  Widget _buildAppBarButton({
    required IconData icon,
    required VoidCallback onTap,
    int? badge,
    required bool isScrolled,
    required bool isDark,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: isScrolled
              ? (isDark ? Colors.grey[800] : Colors.grey[100])
              : Colors.white.withOpacity(0.2),
          borderRadius: BorderRadius.circular(12),
          border: isScrolled
              ? null
              : Border.all(color: Colors.white.withOpacity(0.3)),
        ),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Icon(
              icon,
              color: isScrolled
                  ? (isDark ? Colors.white : Colors.grey[700])
                  : Colors.white,
              size: 22,
            ),
            if (badge != null && badge > 0)
              Positioned(
                right: -6,
                top: -6,
                child: Container(
                  padding: const EdgeInsets.all(4),
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      colors: [Color(0xFFFF6B6B), Color(0xFFEE5A5A)],
                    ),
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    badge > 9 ? '9+' : badge.toString(),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 9,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // 👋 WELCOME CARD
  // ═══════════════════════════════════════════════════════════════════════════

  // ═══════════════════════════════════════════════════════════════════════════
  // 📊 STATS SECTION
  // ═══════════════════════════════════════════════════════════════════════════

  Widget _buildStatsSection(bool isDark, AuthProvider auth) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Header
        _buildSectionHeader(
          title: "نظرة سريعة",
          icon: Icons.analytics_rounded,
          color: const Color(0xFF6366F1),
          isDark: isDark,
          trailing: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: const Color(0xFF10B981).withOpacity(0.1),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 6,
                  height: 6,
                  decoration: const BoxDecoration(
                    color: Color(0xFF10B981),
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  "مباشر",
                  style: TextStyle(
                    fontSize: 11,
                    color: isDark
                        ? const Color(0xFF34D399)
                        : const Color(0xFF059669),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),

        // Stats — بطاقة كاملة لكل مؤشر، تُقلب بالسحب، وبداخلها
        // مقارنات حقيقية بالشهر الماضي من السيرفر
        Builder(builder: (context) {
          final st = stats;
          final pages = <Widget>[];
          if (auth.canView('frm_Child')) {
            pages.add(_buildPagerStatCard(
              title: "الأطفال",
              value: (st?.childrenCount ?? 0).toString(),
              icon: Icons.child_care_rounded,
              gradient: AppColors.childrenGradient,
              details: [
                if (st?.newChildrenThisMonth != null)
                  _pagerChip(Icons.person_add_alt_1_rounded,
                      "جديد هذا الشهر: +${st!.newChildrenThisMonth}"),
                if ((st?.employeesCount ?? 0) > 0)
                  _pagerChip(Icons.groups_rounded,
                      "متوسط ${(st!.childrenCount / st.employeesCount).toStringAsFixed(1)} طفل لكل موظف"),
              ],
            ));
          }
          if (auth.canView('Employee List')) {
            pages.add(_buildPagerStatCard(
              title: "الموظفين",
              value: (st?.employeesCount ?? 0).toString(),
              icon: Icons.groups_rounded,
              gradient: AppColors.hrGradient,
              details: [
                if ((st?.childrenCount ?? 0) > 0 && (st?.employeesCount ?? 0) > 0)
                  _pagerChip(Icons.child_care_rounded,
                      "يخدمون ${st!.childrenCount} طفل — ${(st.childrenCount / st.employeesCount).toStringAsFixed(1)} لكل موظف"),
              ],
            ));
          }
          if (auth.canView('frm_income')) {
            final inc = st?.monthlyIncome ?? 0;
            final exp = st?.monthlyExpense ?? 0;
            pages.add(_buildPagerStatCard(
              title: "إيرادات الشهر",
              value: _formatNumber(inc),
              suffix: "ج.م",
              icon: Icons.trending_up_rounded,
              gradient: AppColors.incomeGradient,
              details: [
                if (st?.prevMonthlyIncome != null) ...[
                  _compareChip(
                      current: inc,
                      prev: st!.prevMonthlyIncome!,
                      upIsGood: true),
                  _pagerChip(Icons.history_rounded,
                      "الشهر الماضي: ${_formatNumber(st.prevMonthlyIncome!)} ج.م"),
                ],
              ],
              extra: (inc > 0 && auth.canView('frm_expenses'))
                  ? _shareBar(exp / inc, "المصروفات من الإيرادات")
                  : null,
            ));
          }
          if (auth.canView('frm_expenses')) {
            final exp = st?.monthlyExpense ?? 0;
            final inc = st?.monthlyIncome ?? 0;
            pages.add(_buildPagerStatCard(
              title: "مصروفات الشهر",
              value: _formatNumber(exp),
              suffix: "ج.م",
              icon: Icons.trending_down_rounded,
              gradient: AppColors.expenseGradient,
              details: [
                if (st?.prevMonthlyExpense != null) ...[
                  _compareChip(
                      current: exp,
                      prev: st!.prevMonthlyExpense!,
                      upIsGood: false),
                  _pagerChip(Icons.history_rounded,
                      "الشهر الماضي: ${_formatNumber(st.prevMonthlyExpense!)} ج.م"),
                ],
                if (inc > 0 && auth.canView('frm_income'))
                  _pagerChip(Icons.pie_chart_rounded,
                      "تمثل ${(exp / inc * 100).toStringAsFixed(0)}% من إيرادات الشهر"),
              ],
            ));
          }
          if (auth.canView('frm_income')) {
            final net = st?.netProfit ?? 0;
            final inc = st?.monthlyIncome ?? 0;
            final prevNet = (st?.prevMonthlyIncome != null &&
                    st?.prevMonthlyExpense != null)
                ? st!.prevMonthlyIncome! - st.prevMonthlyExpense!
                : null;
            pages.add(_buildPagerStatCard(
              title: "صافي الشهر",
              value: _formatNumber(net),
              suffix: "ج.م",
              icon: Icons.account_balance_wallet_rounded,
              gradient: net >= 0
                  ? const [Color(0xFF059669), Color(0xFF10B981)]
                  : const [Color(0xFFE11D48), Color(0xFFF43F5E)],
              details: [
                if (inc > 0)
                  _pagerChip(Icons.percent_rounded,
                      "هامش الربح ${(net / inc * 100).toStringAsFixed(0)}% من الإيرادات"),
                if (prevNet != null)
                  _compareChip(current: net, prev: prevNet, upIsGood: true),
              ],
            ));
          }
          if (auth.canView('frm_Stock') && st?.stockValue != null) {
            pages.add(_buildPagerStatCard(
              title: "قيمة المخزون",
              value: _formatNumber(st!.stockValue!),
              suffix: "ج.م",
              icon: Icons.inventory_2_rounded,
              gradient: const [Color(0xFF0D9488), Color(0xFF0F766E)],
              details: [
                _pagerChip(Icons.sell_rounded, "بآخر تكلفة شراء"),
                if (st.stockTotalQty != null)
                  _pagerChip(Icons.inventory_rounded,
                      "إجمالي ${_formatNumber(st.stockTotalQty!)} قطعة"),
                if ((st.stockAlertCount ?? 0) > 0)
                  _pagerChip(
                    Icons.warning_amber_rounded,
                    "${st.stockAlertCount} صنف قارب النفاد أو نفد",
                    color: const Color(0xFFF59E0B),
                  ),
              ],
            ));
          }
          if (pages.isEmpty) return const SizedBox.shrink();
          final textScale =
              MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 1.35);
          return Column(
            children: [
              SizedBox(
                height: 182 * textScale,
                child: PageView(
                  controller: _statsPageController,
                  onPageChanged: (i) {
                    if (i != _statsDotNotifier.value) {
                      _statsDotNotifier.value = i;
                    }
                  },
                  children: pages,
                ),
              ),
              if (pages.length > 1) ...[
                const SizedBox(height: 12),
                ValueListenableBuilder<int>(
                  valueListenable: _statsDotNotifier,
                  builder: (context, dot, _) => Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(pages.length, (i) {
                      final active = i == dot;
                      return AnimatedContainer(
                        duration: const Duration(milliseconds: 250),
                        margin: const EdgeInsets.symmetric(horizontal: 2.5),
                        width: active ? 18 : 6,
                        height: 6,
                        decoration: BoxDecoration(
                          color: active
                              ? const Color(0xFF6366F1)
                              : (isDark
                                  ? Colors.white24
                                  : const Color(0xFFD1D5DB)),
                          borderRadius: BorderRadius.circular(3),
                        ),
                      );
                    }),
                  ),
                ),
              ],
            ],
          );
        }),
      ],
    );
  }

  // بطاقة مؤشر كاملة العرض داخل البيجر: عنوان وقيمة كبيرة
  // وشارات تفاصيل وشريط نسبة اختياري
  Widget _buildPagerStatCard({
    required String title,
    required String value,
    required IconData icon,
    required List<Color> gradient,
    String? suffix,
    List<Widget> details = const [],
    Widget? extra,
  }) {
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: gradient,
        ),
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: gradient[0].withOpacity(0.32),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: Colors.white, size: 20),
              ),
              const SizedBox(width: 10),
              Text(
                title,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const Spacer(),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: Text(
                    value,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 32,
                      fontWeight: FontWeight.bold,
                      height: 1.05,
                    ),
                  ),
                ),
              ),
              if (suffix != null) ...[
                const SizedBox(width: 6),
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text(
                    suffix,
                    style: TextStyle(
                      color: Colors.white.withOpacity(0.75),
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ],
          ),
          if (details.isNotEmpty) ...[
            const SizedBox(height: 11),
            Wrap(spacing: 7, runSpacing: 7, children: details),
          ],
          if (extra != null) ...[
            const SizedBox(height: 12),
            extra,
          ],
        ],
      ),
    );
  }

  // شارة تفاصيل زجاجية صغيرة داخل بطاقة المؤشر
  Widget _pagerChip(IconData icon, String text, {Color? color}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: (color ?? Colors.white).withOpacity(color == null ? 0.18 : 0.38),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: Colors.white, size: 12),
          const SizedBox(width: 4),
          Text(
            text,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 10.5,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  // شارة المقارنة بالشهر الماضي — خضراء إن كان التغير جيدًا وحمراء إن كان سيئًا
  Widget _compareChip({
    required num current,
    required num prev,
    required bool upIsGood,
  }) {
    if (prev == 0) {
      return _pagerChip(Icons.history_rounded, "لا بيانات للشهر الماضي");
    }
    final pct = (current - prev) / prev * 100;
    final up = pct >= 0;
    final good = up == upIsGood;
    final pctText =
        pct.abs() >= 10 ? pct.abs().toStringAsFixed(0) : pct.abs().toStringAsFixed(1);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: (good ? const Color(0xFF10B981) : const Color(0xFFEF4444))
            .withOpacity(0.35),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            up ? Icons.trending_up_rounded : Icons.trending_down_rounded,
            color: Colors.white,
            size: 13,
          ),
          const SizedBox(width: 4),
          Text(
            "$pctText% عن الشهر الماضي",
            style: const TextStyle(
              color: Colors.white,
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  // شريط نسبة رفيع أسفل بطاقة المؤشر
  Widget _shareBar(num ratio, String label) {
    final r = ratio.toDouble().clamp(0.0, 1.0);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              label,
              style: TextStyle(
                color: Colors.white.withOpacity(0.8),
                fontSize: 10.5,
              ),
            ),
            const Spacer(),
            Text(
              "${(r * 100).toStringAsFixed(0)}%",
              style: const TextStyle(
                color: Colors.white,
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        const SizedBox(height: 5),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: r,
            minHeight: 6,
            backgroundColor: Colors.white.withOpacity(0.25),
            valueColor: const AlwaysStoppedAnimation<Color>(Colors.white),
          ),
        ),
      ],
    );
  }

  Widget _buildSectionHeader({
    required String title,
    required IconData icon,
    required Color color,
    required bool isDark,
    Widget? trailing,
    VoidCallback? onTap,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: color.withOpacity(0.1),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: color, size: 18),
            ),
            const SizedBox(width: 10),
            Text(
              title,
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.bold,
                color: isDark ? Colors.white : Colors.black87,
              ),
            ),
          ],
        ),
        if (trailing != null) trailing,
        if (onTap != null)
          GestureDetector(
            onTap: onTap,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: color.withOpacity(0.1),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    "عرض الكل",
                    style: TextStyle(
                      fontSize: 12,
                      color: color,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Icon(Icons.arrow_forward_ios_rounded, size: 12, color: color),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildLoadingWidget(bool isDark) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: isDark
              ? [const Color(0xFF0F0F1E), const Color(0xFF1A1A2E)]
              : [const Color(0xFFF8FAFC), const Color(0xFFE2E8F0)],
        ),
      ),
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: isDark
                    ? const Color(0xFF1E1E2E)
                    : Colors.white,
                borderRadius: BorderRadius.circular(24),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF6366F1).withOpacity(0.2),
                    blurRadius: 30,
                  ),
                ],
              ),
              child: const CircularProgressIndicator(
                strokeWidth: 3,
                valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF6366F1)),
              ),
            ),
            const SizedBox(height: 24),
            Text(
              "جاري تحميل البيانات...",
              style: TextStyle(
                color: isDark ? Colors.grey[400] : Colors.grey[600],
                fontSize: 16,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // ⚡ QUICK ACTIONS SECTION
  // ═══════════════════════════════════════════════════════════════════════════

  // الإجراءات المتاحة لهذا المستخدم من المجموعة الكاملة (حسب الصلاحية)
  List<QuickAction> _availablePool(AuthProvider auth) {
    return AppSections.allQuickActions
        .where((a) => auth.canView(a.formName))
        .toList();
  }

  // المعروض: اختيار المستخدم المحفوظ أو الافتراضية، بنفس الترتيب
  List<QuickAction> _selectedQuickActions(AuthProvider auth) {
    final pool = _availablePool(auth);
    final ids =
        _quickIds ?? AppSections.quickActions.map((a) => a.id).toList();
    final result = <QuickAction>[];
    for (final id in ids) {
      final match = pool.where((a) => a.id == id);
      if (match.isNotEmpty) result.add(match.first);
    }
    return result;
  }

  Widget _buildQuickActionsSection(bool isDark, AuthProvider auth) {
    final pool = _availablePool(auth);
    if (pool.isEmpty) return const SizedBox.shrink();
    final selected = _selectedQuickActions(auth);
    final hasMore = pool.length > selected.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionHeader(
          title: "الوصول السريع",
          icon: Icons.flash_on_rounded,
          color: const Color(0xFFF59E0B),
          isDark: isDark,
          trailing: GestureDetector(
            onTap: () => _showQuickEditSheet(isDark, auth),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
              decoration: BoxDecoration(
                color: const Color(0xFF6366F1).withOpacity(0.1),
                borderRadius: BorderRadius.circular(20),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.tune_rounded,
                      size: 14, color: Color(0xFF6366F1)),
                  SizedBox(width: 5),
                  Text("تعديل",
                      style: TextStyle(
                          fontSize: 12,
                          color: Color(0xFF6366F1),
                          fontWeight: FontWeight.bold)),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),

        // Quick Actions Grid — اختيار المستخدم + بلاطة «المزيد»
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 4,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            // أطول قليلًا كلما كبر خط المستخدم حتى لا يفيض العنوان
            childAspectRatio: 0.85 /
                ((MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 1.4) -
                            1) *
                        0.7 +
                    1),
          ),
          itemCount: selected.length + (hasMore ? 1 : 0),
          itemBuilder: (context, index) {
            if (index == selected.length) {
              return _buildMoreTile(isDark, auth);
            }
            return _buildQuickActionItem(
              action: selected[index],
              isDark: isDark,
              index: index,
            );
          },
        ),
      ],
    );
  }

  Widget _buildMoreTile(bool isDark, AuthProvider auth) {
    return GestureDetector(
      onTap: () => _showAllActionsSheet(isDark, auth),
      child: Container(
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF26263A) : const Color(0xFFF3F4F6),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
              color: isDark ? Colors.white12 : const Color(0xFFD1D5DB)),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.apps_rounded,
                color: isDark ? Colors.white70 : const Color(0xFF6B7280),
                size: 26),
            const SizedBox(height: 9),
            Text("المزيد",
                style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color:
                        isDark ? Colors.white70 : const Color(0xFF6B7280))),
          ],
        ),
      ),
    );
  }

  Widget _miniActionIcon(QuickAction a) {
    return Container(
      width: 38,
      height: 38,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: a.gradient,
        ),
        borderRadius: BorderRadius.circular(11),
      ),
      child: Icon(a.icon, color: Colors.white, size: 19),
    );
  }

  // ورقة «المزيد»: كل الإجراءات المتاحة للتنقل
  void _showAllActionsSheet(bool isDark, AuthProvider auth) {
    final pool = _availablePool(auth);
    showModalBottomSheet(
      context: context,
      backgroundColor: isDark ? const Color(0xFF1E1E2E) : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 26),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text("كل الإجراءات",
                style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: isDark ? Colors.white : Colors.black87)),
            const SizedBox(height: 14),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 4,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                childAspectRatio: 0.85,
              ),
              itemCount: pool.length,
              itemBuilder: (c, i) => _buildQuickActionItem(
                action: pool[i],
                isDark: isDark,
                index: i,
                onTapOverride: () {
                  Navigator.pop(ctx);
                  _navigateToScreen(pool[i].formName);
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ورقة «تعديل»: اختيار حتى ٨ إجراءات وترتيبها بالسحب
  void _showQuickEditSheet(bool isDark, AuthProvider auth) {
    final pool = _availablePool(auth);
    List<QuickAction> temp = List.of(_selectedQuickActions(auth));
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: isDark ? const Color(0xFF1E1E2E) : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final unselected =
              pool.where((a) => !temp.any((t) => t.id == a.id)).toList();
          final titleColor = isDark ? Colors.white : Colors.black87;
          return SizedBox(
            height: MediaQuery.of(ctx).size.height * 0.82,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 12, 4),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text("تخصيص الوصول السريع",
                            style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: titleColor)),
                      ),
                      TextButton(
                        onPressed: () {
                          _saveQuickIds(temp.map((e) => e.id).toList());
                          Navigator.pop(ctx);
                        },
                        child: const Text("حفظ",
                            style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF6366F1))),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: Text(
                        "اسحب للترتيب — تظهر حتى ٨ أزرار (${temp.length}/8)",
                        style: TextStyle(
                            fontSize: 12,
                            color: isDark ? Colors.white54 : Colors.black54)),
                  ),
                ),
                const SizedBox(height: 6),
                Expanded(
                  child: ReorderableListView.builder(
                    itemCount: temp.length,
                    onReorder: (o, n) {
                      setSheetState(() {
                        if (n > o) n--;
                        final it = temp.removeAt(o);
                        temp.insert(n, it);
                      });
                    },
                    itemBuilder: (c, i) => ListTile(
                      key: ValueKey(temp[i].id),
                      leading: _miniActionIcon(temp[i]),
                      title: Text(temp[i].title,
                          style: TextStyle(color: titleColor)),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            icon: const Icon(Icons.remove_circle_outline,
                                color: Colors.red),
                            onPressed: () =>
                                setSheetState(() => temp.removeAt(i)),
                          ),
                          const Icon(Icons.drag_handle_rounded,
                              color: Colors.grey),
                        ],
                      ),
                    ),
                  ),
                ),
                const Divider(height: 1),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 10, 20, 4),
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: Text("إضافة إجراء",
                        style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.bold,
                            color: titleColor)),
                  ),
                ),
                Expanded(
                  child: unselected.isEmpty
                      ? Center(
                          child: Text("كل الإجراءات المتاحة مضافة",
                              style: TextStyle(
                                  color: isDark
                                      ? Colors.white54
                                      : Colors.black54)),
                        )
                      : ListView.builder(
                          itemCount: unselected.length,
                          itemBuilder: (c, i) => ListTile(
                            leading: _miniActionIcon(unselected[i]),
                            title: Text(unselected[i].title,
                                style: TextStyle(color: titleColor)),
                            trailing: IconButton(
                              icon: Icon(Icons.add_circle_rounded,
                                  color: temp.length >= 8
                                      ? Colors.grey
                                      : const Color(0xFF6366F1)),
                              onPressed: temp.length >= 8
                                  ? null
                                  : () => setSheetState(
                                      () => temp.add(unselected[i])),
                            ),
                          ),
                        ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildQuickActionItem({
    required QuickAction action,
    required bool isDark,
    required int index,
    VoidCallback? onTapOverride,
  }) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 400 + (index * 60)),
      curve: Curves.easeOutBack,
      builder: (context, value, child) {
        return Transform.scale(
          scale: value,
          child: child,
        );
      },
      child: GestureDetector(
        onTap: () {
          HapticFeedback.lightImpact();
          if (onTapOverride != null) {
            onTapOverride();
          } else {
            _navigateToScreen(action.formName);
          }
        },
        child: Container(
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1E1E2E) : Colors.white,
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: action.gradient[0].withOpacity(0.2),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // Icon Container
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: action.gradient,
                  ),
                  borderRadius: BorderRadius.circular(14),
                  boxShadow: [
                    BoxShadow(
                      color: action.gradient[0].withOpacity(0.4),
                      blurRadius: 8,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Icon(
                  action.icon,
                  color: Colors.white,
                  size: 22,
                ),
              ),
              const SizedBox(height: 10),

              // Title
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Text(
                  action.title,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: isDark ? Colors.white : Colors.black87,
                  ),
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // 🔔 ALERTS SECTION
  // ═══════════════════════════════════════════════════════════════════════════

  Widget _buildAlertsSection(bool isDark) {
    final List<_AlertItem> alerts = [];

    // إضافة تنبيه أعياد الميلاد
    if (_todayBirthdays.isNotEmpty) {
      alerts.add(_AlertItem(
        icon: Icons.cake_rounded,
        title: "أعياد ميلاد اليوم 🎂",
        subtitle: "${_todayBirthdays.length} ${_todayBirthdays.length == 1 ? 'طفل' : 'أطفال'}",
        gradient: [const Color(0xFFEC4899), const Color(0xFFF472B6)],
        onTap: () => _showBirthdaysSheet(isDark),
      ));
    }

    if (_upcomingBirthdays.isNotEmpty) {
      alerts.add(_AlertItem(
        icon: Icons.upcoming_rounded,
        title: "أعياد ميلاد قادمة 🎈",
        subtitle: "${_upcomingBirthdays.length} خلال الأسبوع القادم",
        gradient: [const Color(0xFF8B5CF6), const Color(0xFFA78BFA)],
        onTap: () => _showUpcomingBirthdaysSheet(isDark),
      ));
    }

    // إضافة تنبيه المهام المعلقة
    if (_pendingTasksCount > 0) {
      alerts.add(_AlertItem(
        icon: Icons.pending_actions_rounded,
        title: "مهام معلقة",
        subtitle: "$_pendingTasksCount ${_pendingTasksCount == 1 ? 'مهمة' : 'مهام'} تحتاج متابعة",
        gradient: [const Color(0xFFF59E0B), const Color(0xFFFBBF24)],
       onTap: () {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (context) => const TasksListScreen()),
      );
    },
      ));
    }

    if (alerts.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionHeader(
          title: "تنبيهات اليوم",
          icon: Icons.notifications_active_rounded,
          color: const Color(0xFFEF4444),
          isDark: isDark,
        ),
        const SizedBox(height: 16),

        // Alerts List
        ...alerts.asMap().entries.map((entry) {
          return Padding(
            padding: EdgeInsets.only(bottom: entry.key < alerts.length - 1 ? 12 : 0),
            child: _buildAlertCard(
              alert: entry.value,
              isDark: isDark,
              index: entry.key,
            ),
          );
        }),
      ],
    );
  }

  Widget _buildAlertCard({
    required _AlertItem alert,
    required bool isDark,
    required int index,
  }) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 500 + (index * 100)),
      curve: Curves.easeOutCubic,
      builder: (context, value, child) {
        return Transform.translate(
          offset: Offset(30 * (1 - value), 0),
          child: Opacity(opacity: value, child: child),
        );
      },
      child: GestureDetector(
        onTap: () {
          HapticFeedback.lightImpact();
          alert.onTap();
        },
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.centerRight,
              end: Alignment.centerLeft,
              colors: [
                alert.gradient[0].withOpacity(isDark ? 0.2 : 0.1),
                alert.gradient[1].withOpacity(isDark ? 0.1 : 0.05),
              ],
            ),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: alert.gradient[0].withOpacity(0.3),
              width: 1,
            ),
          ),
          child: Row(
            children: [
              // Icon
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  gradient: LinearGradient(colors: alert.gradient),
                  borderRadius: BorderRadius.circular(14),
                  boxShadow: [
                    BoxShadow(
                      color: alert.gradient[0].withOpacity(0.3),
                      blurRadius: 8,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: Icon(
                  alert.icon,
                  color: Colors.white,
                  size: 22,
                ),
              ),
              const SizedBox(width: 14),

              // Content
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      alert.title,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: isDark ? Colors.white : Colors.black87,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      alert.subtitle,
                      style: TextStyle(
                        fontSize: 12,
                        color: isDark ? Colors.grey[400] : Colors.grey[600],
                      ),
                    ),
                  ],
                ),
              ),

              // Arrow
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: alert.gradient[0].withOpacity(0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  Icons.arrow_forward_ios_rounded,
                  color: alert.gradient[0],
                  size: 14,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // 📂 MAIN SECTIONS
  // ═══════════════════════════════════════════════════════════════════════════

  Widget _buildMainSections(bool isDark, AuthProvider auth) {
    // فلترة الأقسام حسب الصلاحيات
    final availableSections = AppSections.all.where((section) {
      // يظهر القسم لو المستخدم عنده صلاحية لأي شاشة فيه
      return section.permissionKeys.any((key) => auth.canView(key));
    }).toList();

    if (availableSections.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionHeader(
          title: "الأقسام الرئيسية",
          icon: Icons.dashboard_rounded,
          color: const Color(0xFF8B5CF6),
          isDark: isDark,
        ),
        const SizedBox(height: 16),

        // Sections Grid
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            crossAxisSpacing: 14,
            mainAxisSpacing: 14,
            childAspectRatio: .95,
          ),
          itemCount: availableSections.length,
          itemBuilder: (context, index) {
            final section = availableSections[index];
            // حساب عدد الشاشات المتاحة للمستخدم في هذا القسم
            final availableScreensCount = section.screens
                .where((screen) => auth.canView(screen.formName))
                .length;

            return _buildSectionCard(
              section: section,
              screensCount: availableScreensCount,
              isDark: isDark,
              index: index,
            );
          },
        ),
      ],
    );
  }

Widget _buildSectionCard({
  required AppSection section,
  required int screensCount,
  required bool isDark,
  required int index,
}) {
  return TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: 1),
    duration: Duration(milliseconds: 500 + (index * 80)),
    curve: Curves.easeOutCubic,
    builder: (context, value, child) {
      return Transform.translate(
        offset: Offset(0, 30 * (1 - value)),
        child: Opacity(opacity: value, child: child),
      );
    },
    child: GestureDetector(
      onTap: () {
        HapticFeedback.mediumImpact();
        _openSectionPage(section);
      },
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF1E1E2E) : Colors.white,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: section.gradient[0].withOpacity(0.15),
            width: 1.5,
          ),
          boxShadow: [
            BoxShadow(
              color: section.gradient[0].withOpacity(0.12),
              blurRadius: 20,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // Icon with gradient background (أكبر وفي النص)
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: section.gradient,
                ),
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: section.gradient[0].withOpacity(0.4),
                    blurRadius: 12,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Icon(
                section.icon,
                color: Colors.white,
                size: 32,
              ),
            ),

            const SizedBox(height: 16),

            // Title
            Text(
              section.title,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.bold,
                color: isDark ? Colors.white : Colors.black87,
              ),
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            
            const SizedBox(height: 6),

            // Subtitle
            Text(
              section.subtitle,
              style: TextStyle(
                fontSize: 11,
                color: isDark ? Colors.grey[500] : Colors.grey[600],
              ),
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    ),
  );
}

  // ═══════════════════════════════════════════════════════════════════════════
  // 💵 FINANCIAL OVERVIEW
  // ═══════════════════════════════════════════════════════════════════════════

  Widget _buildFinancialOverview(bool isDark) {
    final income = stats?.monthlyIncome ?? 0;
    final expense = stats?.monthlyExpense ?? 0;
    final profit = income - expense;
    final profitPercentage = income > 0 ? ((profit / income) * 100) : 0;

    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E1E2E) : Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: isDark
                ? Colors.black.withOpacity(0.3)
                : Colors.grey.withOpacity(0.1),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF10B981), Color(0xFF059669)],
                      ),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.account_balance_wallet_rounded,
                      color: Colors.white,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    "الملخص المالي",
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                      color: isDark ? Colors.white : Colors.black87,
                    ),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: const Color(0xFF6366F1).withOpacity(0.1),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  "هذا الشهر",
                  style: TextStyle(
                    fontSize: 11,
                    color: isDark
                        ? const Color(0xFF818CF8)
                        : const Color(0xFF6366F1),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 24),

          // Income & Expense Bars
          _buildFinancialBar(
            title: "الإيرادات",
            value: income,
            maxValue: income > expense ? income : expense,
            color: const Color(0xFF10B981),
            isDark: isDark,
          ),
          const SizedBox(height: 16),
          _buildFinancialBar(
            title: "المصروفات",
            value: expense,
            maxValue: income > expense ? income : expense,
            color: const Color(0xFFEF4444),
            isDark: isDark,
          ),

          const SizedBox(height: 24),

          // Divider
          Container(
            height: 1,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  Colors.transparent,
                  isDark ? Colors.grey[700]! : Colors.grey[300]!,
                  Colors.transparent,
                ],
              ),
            ),
          ),

          const SizedBox(height: 20),

          // Profit Section
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.centerRight,
                end: Alignment.centerLeft,
                colors: profit >= 0
                    ? [
                        const Color(0xFF10B981).withOpacity(isDark ? 0.2 : 0.1),
                        const Color(0xFF10B981).withOpacity(isDark ? 0.1 : 0.05),
                      ]
                    : [
                        const Color(0xFFEF4444).withOpacity(isDark ? 0.2 : 0.1),
                        const Color(0xFFEF4444).withOpacity(isDark ? 0.1 : 0.05),
                      ],
              ),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: profit >= 0
                    ? const Color(0xFF10B981).withOpacity(0.3)
                    : const Color(0xFFEF4444).withOpacity(0.3),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                // Profit Info
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          profit >= 0
                              ? Icons.trending_up_rounded
                              : Icons.trending_down_rounded,
                          color: profit >= 0
                              ? const Color(0xFF10B981)
                              : const Color(0xFFEF4444),
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          profit >= 0 ? "صافي الربح" : "صافي الخسارة",
                          style: TextStyle(
                            fontSize: 13,
                            color: isDark ? Colors.grey[400] : Colors.grey[600],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      "${_formatNumber(profit.abs())} ج.م",
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                        color: profit >= 0
                            ? const Color(0xFF10B981)
                            : const Color(0xFFEF4444),
                      ),
                    ),
                  ],
                ),

                // Percentage Badge
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: profit >= 0
                          ? [const Color(0xFF10B981), const Color(0xFF059669)]
                          : [const Color(0xFFEF4444), const Color(0xFFDC2626)],
                    ),
                    borderRadius: BorderRadius.circular(14),
                    boxShadow: [
                      BoxShadow(
                        color: profit >= 0
                            ? const Color(0xFF10B981).withOpacity(0.4)
                            : const Color(0xFFEF4444).withOpacity(0.4),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Column(
                    children: [
                      Icon(
                        profit >= 0
                            ? Icons.arrow_upward_rounded
                            : Icons.arrow_downward_rounded,
                        color: Colors.white,
                        size: 16,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        "${profitPercentage.abs().toStringAsFixed(1)}%",
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFinancialBar({
    required String title,
    required num value,
    required num maxValue,
    required Color color,
    required bool isDark,
  }) {
    final percentage = maxValue > 0 ? (value / maxValue) : 0.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              title,
              style: TextStyle(
                fontSize: 13,
                color: isDark ? Colors.grey[400] : Colors.grey[600],
              ),
            ),
            Text(
              "${_formatNumber(value)} ج.م",
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: isDark ? Colors.white : Colors.black87,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),

        // Progress Bar
        Stack(
          children: [
            // Background
            Container(
              height: 10,
              decoration: BoxDecoration(
                color: color.withOpacity(0.15),
                borderRadius: BorderRadius.circular(10),
              ),
            ),

            // Progress
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: percentage.toDouble()),
              duration: const Duration(milliseconds: 1000),
              curve: Curves.easeOutCubic,
              builder: (context, animValue, child) {
                return FractionallySizedBox(
                  widthFactor: animValue.clamp(0.0, 1.0),
                  child: Container(
                    height: 10,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [color, color.withOpacity(0.7)],
                      ),
                      borderRadius: BorderRadius.circular(10),
                      boxShadow: [
                        BoxShadow(
                          color: color.withOpacity(0.4),
                          blurRadius: 6,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ],
    );
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // 🎂 BIRTHDAYS SHEET
  // ═══════════════════════════════════════════════════════════════════════════

  void _showBirthdaysSheet(bool isDark) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) {
        return Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.7,
          ),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1E1E2E) : Colors.white,
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(30),
              topRight: Radius.circular(30),
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Handle
              Container(
                margin: const EdgeInsets.only(top: 12),
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: isDark ? Colors.grey[700] : Colors.grey[300],
                  borderRadius: BorderRadius.circular(10),
                ),
              ),

              // Header
              Padding(
                padding: const EdgeInsets.all(20),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFFEC4899), Color(0xFFF472B6)],
                        ),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Icon(
                        Icons.cake_rounded,
                        color: Colors.white,
                        size: 24,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            "🎂 أعياد ميلاد اليوم",
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: isDark ? Colors.white : Colors.black87,
                            ),
                          ),
                          Text(
                            "${_todayBirthdays.length} ${_todayBirthdays.length == 1 ? 'طفل' : 'أطفال'}",
                            style: TextStyle(
                              fontSize: 13,
                              color: isDark ? Colors.grey[400] : Colors.grey[600],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              Divider(
                height: 1,
                color: isDark ? Colors.grey[800] : Colors.grey[200],
              ),

              // List
              Flexible(
                child: ListView.builder(
                  shrinkWrap: true,
                  padding: const EdgeInsets.all(16),
                  itemCount: _todayBirthdays.length,
                  itemBuilder: (context, index) {
                    final child = _todayBirthdays[index];
                    return _buildBirthdayListItem(
                      name: child['childName'] ?? 'طفل',
                      age: child['age']?.toString() ?? '?',
                      isDark: isDark,
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  void _showUpcomingBirthdaysSheet(bool isDark) {
  showModalBottomSheet(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (ctx) {
      return Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.7,
        ),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF1E1E2E) : Colors.white,
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(30),
            topRight: Radius.circular(30),
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              margin: const EdgeInsets.only(top: 12),
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: isDark ? Colors.grey[700] : Colors.grey[300],
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(20),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF8B5CF6), Color(0xFFA78BFA)],
                      ),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Icon(Icons.upcoming_rounded,
                        color: Colors.white, size: 24),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          "🎈 أعياد ميلاد قادمة",
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: isDark ? Colors.white : Colors.black87,
                          ),
                        ),
                        Text(
                          "${_upcomingBirthdays.length} خلال الأسبوع القادم",
                          style: TextStyle(
                            fontSize: 13,
                            color: isDark ? Colors.grey[400] : Colors.grey[600],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Divider(
              height: 1,
              color: isDark ? Colors.grey[800] : Colors.grey[200],
            ),
            Flexible(
              child: ListView.builder(
                shrinkWrap: true,
                padding: const EdgeInsets.all(16),
                itemCount: _upcomingBirthdays.length,
                itemBuilder: (context, index) {
                  final child = _upcomingBirthdays[index];
                  final daysUntil = child['daysUntilBirthday'] ?? 0;
                  return Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: isDark
                          ? const Color(0xFF252836)
                          : const Color(0xFFF5F3FF),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 50,
                          height: 50,
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [Color(0xFF8B5CF6), Color(0xFFA78BFA)],
                            ),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Center(
                            child: Text(
                              (child['childName'] ?? '؟')[0],
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 20,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                child['childName'] ?? '',
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.bold,
                                  color: isDark ? Colors.white : Colors.black87,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                daysUntil == 0
                                    ? 'اليوم! 🎂'
                                    : daysUntil == 1
                                        ? 'بكرة 🎈'
                                        : 'بعد $daysUntil أيام',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: daysUntil == 0
                                      ? const Color(0xFFEC4899)
                                      : (isDark
                                          ? Colors.grey[400]
                                          : Colors.grey[600]),
                                  fontWeight: daysUntil <= 1
                                      ? FontWeight.bold
                                      : FontWeight.normal,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 6),
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [Color(0xFF8B5CF6), Color(0xFFA78BFA)],
                            ),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            '${(child['age'] ?? 0) + 1} سنة',
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      );
    },
  );
}

  Widget _buildBirthdayListItem({
    required String name,
    required String age,
    required bool isDark,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark
            ? const Color(0xFF252836)
            : const Color(0xFFFCE7F3),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          // Avatar
          Container(
            width: 50,
            height: 50,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFFF472B6), Color(0xFFEC4899)],
              ),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Center(
              child: Text(
                name.isNotEmpty ? name[0] : "؟",
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 20,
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
                  name,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: isDark ? Colors.white : Colors.black87,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  "أصبح عمره $age سنة 🎉",
                  style: TextStyle(
                    fontSize: 12,
                    color: isDark ? Colors.grey[400] : Colors.grey[600],
                  ),
                ),
              ],
            ),
          ),

          // Badge
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFFEC4899), Color(0xFFF472B6)],
              ),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text("🎂", style: TextStyle(fontSize: 12)),
                const SizedBox(width: 4),
                Text(
                  age,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // 🧭 NAVIGATION HELPERS
  // ═══════════════════════════════════════════════════════════════════════════

  void _navigateToScreen(String formName) {
    // هنا ربط أسماء الشاشات بالـ Routes
    // يمكنك تعديل هذا حسب الشاشات الموجودة عندك

    switch (formName) {
      case 'frm_Child':
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const ChildrenListScreen()),
        );
        break;

      case 'frm_ChildNew':
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const ChildFormScreen()),
        );
        break;

      case 'Employee List':
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const EmployeesListScreen()),
        );
        break;

      case 'frm_absenseEmp':
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const EmployeeAttendanceScreen()),
        );
        break;

      case 'frm_expenses':
      Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const ExpensesListScreen()),
        );
        break;
      case 'frm_expSingle':
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const AddExpenseScreen()),
        );
        break;
       case 'frm_income':
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const GeneralIncomeScreen()),
        );
        break;
       case 'frm_salary':
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) =>  const PayrollScreen()),
        );
        break;

       //GeneralIncomeScreen
      // أضف باقي الشاشات هنا...

      case 'frm_PaymentCHildAll':
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const DebtsScreen()),
        );
        break;

      case 'frm_ChildrenReview':
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const ChildrenReviewScreen()),
        );
        break;

      case 'frm_Stock':
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const StockScreen()),
        );
        break;

      default:
        _showComingSoonDialog(formName);
    }
  }

  void _openSectionPage(AppSection section) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => SectionScreensPage(section: section),
      ),
    );
  }

  void _showComingSoonDialog(String formName) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.info_outline, color: Colors.white),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                "شاشة '$formName' قيد التطوير",
                style: const TextStyle(fontWeight: FontWeight.w500),
              ),
            ),
          ],
        ),
        backgroundColor: const Color(0xFF6366F1),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        margin: const EdgeInsets.all(16),
      ),
    );
  }
  
    // ═══════════════════════════════════════════════════════════════════════════
  // 📱 DRAWER
  // ═══════════════════════════════════════════════════════════════════════════

Widget _buildDrawer(AuthProvider auth, dynamic user, bool isDark) {
  return Drawer(
    backgroundColor: Colors.transparent,
    elevation: 0,
    child: Container(
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF0F0F1E) : Colors.white,
        borderRadius: const BorderRadius.only(
          topLeft: Radius.circular(30),
          bottomLeft: Radius.circular(30),
        ),
      ),
      child: Column(
        children: [
          // Header
          Container(
            width: double.infinity,
            padding: EdgeInsets.fromLTRB(
              24,
              MediaQuery.of(context).padding.top + 30,
              24,
              30,
            ),
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF6366F1), Color(0xFF8B5CF6), Color(0xFFA855F7)],
              ),
              borderRadius: BorderRadius.only(
                topLeft: Radius.circular(30),
                bottomRight: Radius.circular(50),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Avatar
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(22),
                  ),
                  child: Container(
                    width: 70,
                    height: 70,
                    decoration: BoxDecoration(
                      color: const Color(0xFF6366F1).withOpacity(0.1),
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Center(
                      child: Text(
                        _getInitials(user?.fullName ?? "م"),
                        style: const TextStyle(
                          fontSize: 26,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF6366F1),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  user?.fullName ?? "مستخدم",
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.verified_rounded, color: Colors.white, size: 16),
                      const SizedBox(width: 8),
                      Text(
                        user?.role ?? "مستخدم",
                        style: const TextStyle(fontSize: 13, color: Colors.white),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Menu Items
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
              children: [
                // لوحة التحكم
                _buildDrawerItem(
                  icon: Icons.dashboard_rounded,
                  title: "لوحة التحكم",
                  color: const Color(0xFF6366F1),
                  isDark: isDark,
                  isSelected: true,
                  onTap: () => Navigator.pop(context),
                ),

                const SizedBox(height: 20),

                // ═══════════════════════════════════════════════════════
                // عنوان الأقسام
                // ═══════════════════════════════════════════════════════
                _buildDrawerSectionTitle("الأقسام", isDark),
                const SizedBox(height: 10),
                
                // Dynamic Sections
                ...AppSections.all.where((section) {
                  return section.permissionKeys.any((key) => auth.canView(key));
                }).map((section) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: _buildDrawerItem(
                      icon: section.icon,
                      title: section.title,
                      color: section.gradient[0],
                      isDark: isDark,
                      onTap: () {
                        Navigator.pop(context);
                        _openSectionPage(section);
                      },
                    ),
                  );
                }),

                const SizedBox(height: 20),

                // ═══════════════════════════════════════════════════════
                // عنوان الإعدادات
                // ═══════════════════════════════════════════════════════
                _buildDrawerSectionTitle("الإعدادات", isDark),
                const SizedBox(height: 10),

                // 🔄 تحديث التطبيق (مع شارة حمراء لو فيه تحديث)
                _buildDrawerItem(
                  icon: Icons.system_update_rounded,
                  title: "تحديث التطبيق",
                  color: const Color(0xFF10B981),
                  isDark: isDark,
                  showBadge: _hasUpdate,
                  onTap: () {
                    Navigator.pop(context);
                    UpdateService.checkForUpdate(context);
                  },
                ),

                // 🔤 إعدادات الخط والحجم
                _buildDrawerItem(
                  icon: Icons.format_size_rounded,
                  title: "الخط وحجمه",
                  color: const Color(0xFF6366F1),
                  isDark: isDark,
                  onTap: () {
                    Navigator.pop(context);
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const FontSettingsScreen(),
                      ),
                    );
                  },
                ),

                // تغيير كلمة المرور
                _buildDrawerItem(
                  icon: Icons.lock_reset_rounded,
                  title: "تغيير كلمة المرور",
                  color: const Color(0xFF8B5CF6),
                  isDark: isDark,
                  onTap: () {
                    Navigator.pop(context);
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const ChangePasswordScreen(),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),

          // Logout Button
          Padding(
            padding: const EdgeInsets.all(16),
            child: GestureDetector(
              onTap: () => _showLogoutDialog(auth, isDark),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 16),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFFEF4444), Color(0xFFDC2626)],
                  ),
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFFEF4444).withOpacity(0.3),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.logout_rounded, color: Colors.white, size: 20),
                    SizedBox(width: 10),
                    Text(
                      "تسجيل الخروج",
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}


Widget _buildDrawerSectionTitle(String title, bool isDark) {
  return Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
    child: Row(
      children: [
        Container(
          width: 4,
          height: 16,
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFF6366F1), Color(0xFF8B5CF6)],
            ),
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 10),
        Text(
          title,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: isDark ? Colors.grey[500] : Colors.grey[600],
            letterSpacing: 0.5,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Container(
            height: 1,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  isDark ? Colors.grey[700]! : Colors.grey[300]!,
                  Colors.transparent,
                ],
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

  Widget _buildDrawerItem({
    required IconData icon,
    required String title,
    required Color color,
    required bool isDark,
    required VoidCallback onTap,
    bool isSelected = false,
    bool showBadge = false,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: isSelected ? color.withOpacity(0.1) : null,
          borderRadius: BorderRadius.circular(16),
          border: isSelected ? Border.all(color: color.withOpacity(0.3)) : null,
        ),
        child: Row(
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: isSelected ? color : color.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, color: isSelected ? Colors.white : color, size: 20),
                ),
                if (showBadge)
                  Positioned(
                    top: -4,
                    left: -4,
                    child: Container(
                      width: 12,
                      height: 12,
                      decoration: BoxDecoration(
                        color: const Color(0xFFEF4444),
                        shape: BoxShape.circle,
                        border: Border.all(
                            color: isDark ? const Color(0xFF1E1E2E) : Colors.white,
                            width: 2),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(width: 14),
            Text(
              title,
              style: TextStyle(
                fontSize: 14,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                color: isSelected ? color : (isDark ? Colors.white : Colors.black87),
              ),
            ),
            const Spacer(),
            if (showBadge)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFFEF4444),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Text(
                  'جديد',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  void _showLogoutDialog(AuthProvider auth, bool isDark) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: isDark ? const Color(0xFF1E1E2E) : Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          "تسجيل الخروج",
          style: TextStyle(color: isDark ? Colors.white : Colors.black87),
        ),
        content: Text(
          "هل أنت متأكد؟",
          style: TextStyle(color: isDark ? Colors.grey[400] : Colors.grey[600]),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text("إلغاء"),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(ctx);
              await auth.logout();
              if (context.mounted) {
                Navigator.of(context).pushAndRemoveUntil(
                  MaterialPageRoute(builder: (_) => const LoginScreen()),
                  (route) => false,
                );
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFEF4444),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            child: const Text("خروج", style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

void _showNotificationsSheet(bool isDark) async {
  await Navigator.push(
    context,
    MaterialPageRoute(builder: (context) => const NotificationsScreen()),
  );
  // ✅ لما يرجع من صفحة الإشعارات، حدّث العدد
  _loadUnreadNotificationsCount();
}

  // ═══════════════════════════════════════════════════════════════════════════
  // 🔔 NOTIFICATIONS SHEET
  // ═══════════════════════════════════════════════════════════════════════════



  Widget _buildNotificationListItem({
    required String title,
    required String message,
    required String time,
    required IconData icon,
    required Color color,
    required bool isDark,
    bool isNew = false,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isNew
            ? color.withOpacity(isDark ? 0.1 : 0.05)
            : (isDark ? const Color(0xFF252836) : Colors.grey[50]),
        borderRadius: BorderRadius.circular(16),
        border: isNew ? Border.all(color: color.withOpacity(0.3)) : null,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: color.withOpacity(0.15),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: color, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: isDark ? Colors.white : Colors.black87,
                      ),
                    ),
                    if (isNew)
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: color,
                          shape: BoxShape.circle,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  message,
                  style: TextStyle(
                    fontSize: 12,
                    color: isDark ? Colors.grey[400] : Colors.grey[600],
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  time,
                  style: TextStyle(
                    fontSize: 11,
                    color: isDark ? Colors.grey[600] : Colors.grey[400],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// 📦 ALERT ITEM MODEL
// ═══════════════════════════════════════════════════════════════════════════

class _AlertItem {
  final IconData icon;
  final String title;
  final String subtitle;
  final List<Color> gradient;
  final VoidCallback onTap;

  _AlertItem({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.gradient,
    required this.onTap,
  });
}