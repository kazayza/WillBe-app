class DashboardStats {
  final int childrenCount;
  final int employeesCount;
  final num monthlyIncome;
  final num monthlyExpense;
  final num netProfit;

  // حقول المقارنة — اختيارية: غيابها (سيرفر قديم) يخفي سطور المقارنة فقط
  final num? prevMonthlyIncome;
  final num? prevMonthlyExpense;
  final int? newChildrenThisMonth;
  final num? stockValue;
  final num? stockTotalQty;
  final int? stockAlertCount;

  DashboardStats({
    required this.childrenCount,
    required this.employeesCount,
    required this.monthlyIncome,
    required this.monthlyExpense,
    required this.netProfit,
    this.prevMonthlyIncome,
    this.prevMonthlyExpense,
    this.newChildrenThisMonth,
    this.stockValue,
    this.stockTotalQty,
    this.stockAlertCount,
  });

  factory DashboardStats.fromJson(Map<String, dynamic> json) {
    return DashboardStats(
      childrenCount: json['childrenCount'] ?? 0,
      employeesCount: json['employeesCount'] ?? 0,
      monthlyIncome: json['monthlyIncome'] ?? 0,
      monthlyExpense: json['monthlyExpense'] ?? 0,
      netProfit: json['netProfit'] ?? 0,
      prevMonthlyIncome: json['prevMonthlyIncome'],
      prevMonthlyExpense: json['prevMonthlyExpense'],
      newChildrenThisMonth: json['newChildrenThisMonth'],
      stockValue: json['stockValue'],
      stockTotalQty: json['stockTotalQty'],
      stockAlertCount: json['stockAlertCount'],
    );
  }
}
