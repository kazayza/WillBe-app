import 'api_service.dart';

/// ═══════════════════════════════════════════════════════════════
/// 📦 خدمة المخازن — واجهة /api/inventory في الخادم.
///    الأصناف ومتغيراتها، المخزون الحالي لكل فرع، والجرد الافتتاحي.
/// ═══════════════════════════════════════════════════════════════
class InvVariant {
  final int id;
  final int itemId;
  final String label;
  final bool isActive;
  InvVariant({required this.id, required this.itemId, required this.label, required this.isActive});
  factory InvVariant.fromJson(Map<String, dynamic> j) => InvVariant(
        id: j['VariantID'] as int,
        itemId: j['ItemID'] as int,
        label: j['VariantLabel']?.toString() ?? '',
        isActive: j['IsActive'] == true || j['IsActive'] == 1,
      );
}

class InvItem {
  final int id;
  final String name;
  final int? kindId;
  final String? kindName;
  final String unit;
  final double price;
  final int minAlert;
  final bool freeFirst;
  final bool isActive;
  final List<InvVariant> variants;
  InvItem({
    required this.id, required this.name, this.kindId, this.kindName,
    required this.unit, required this.price, required this.minAlert,
    required this.freeFirst, required this.isActive, required this.variants,
  });
  factory InvItem.fromJson(Map<String, dynamic> j) => InvItem(
        id: j['ItemID'] as int,
        name: j['ItemName']?.toString() ?? '',
        kindId: j['IncomeKindID'] as int?,
        kindName: j['KindName']?.toString(),
        unit: j['UnitName']?.toString() ?? 'قطعة',
        price: (j['DefaultPrice'] as num?)?.toDouble() ?? 0,
        minAlert: (j['MinAlert'] as num?)?.toInt() ?? 5,
        freeFirst: j['FreeFirstPerChild'] == true || j['FreeFirstPerChild'] == 1,
        isActive: j['IsActive'] == true || j['IsActive'] == 1,
        variants: ((j['variants'] as List?) ?? [])
            .map((v) => InvVariant.fromJson(Map<String, dynamic>.from(v as Map)))
            .toList(),
      );
}

class StockRow {
  final int itemId;
  final String itemName;
  final int variantId;
  final String variantLabel;
  final int qty;
  final double lastCost;
  final int minAlert;
  final bool low;
  final bool out;
  final bool freeFirst;
  StockRow({
    required this.itemId, required this.itemName, required this.variantId,
    required this.variantLabel, required this.qty, required this.lastCost,
    required this.minAlert, required this.low, required this.out, required this.freeFirst,
  });
  factory StockRow.fromJson(Map<String, dynamic> j) => StockRow(
        itemId: j['ItemID'] as int,
        itemName: j['ItemName']?.toString() ?? '',
        variantId: j['VariantID'] as int,
        variantLabel: j['VariantLabel']?.toString() ?? '',
        qty: (j['Qty'] as num?)?.toInt() ?? 0,
        lastCost: (j['LastCost'] as num?)?.toDouble() ?? 0,
        minAlert: (j['MinAlert'] as num?)?.toInt() ?? 5,
        low: j['lowStock'] == true,
        out: j['outOfStock'] == true,
        freeFirst: j['FreeFirstPerChild'] == true || j['FreeFirstPerChild'] == 1,
      );
}

class TransferRow {
  final int id;
  final String itemName;
  final String variantLabel;
  final int fromBranchId;
  final String fromBranchName;
  final int toBranchId;
  final String toBranchName;
  final int qtySent;
  final int? qtyReceived;
  final String status; // sent / received / received_short
  final String? sentBy;
  final String? receivedBy;
  final DateTime? sentAt;
  final DateTime? receivedAt;
  TransferRow({
    required this.id, required this.itemName, required this.variantLabel,
    required this.fromBranchId, required this.fromBranchName,
    required this.toBranchId, required this.toBranchName,
    required this.qtySent, this.qtyReceived, required this.status,
    this.sentBy, this.receivedBy, this.sentAt, this.receivedAt,
  });
  bool get isPending => status == 'sent';
  bool get isShort => status == 'received_short';
  factory TransferRow.fromJson(Map<String, dynamic> j) => TransferRow(
        id: j['TransferID'] as int,
        itemName: j['ItemName']?.toString() ?? '',
        variantLabel: j['VariantLabel']?.toString() ?? '',
        fromBranchId: j['FromBranchID'] as int,
        fromBranchName: j['FromBranchName']?.toString() ?? '',
        toBranchId: j['ToBranchID'] as int,
        toBranchName: j['ToBranchName']?.toString() ?? '',
        qtySent: (j['QtySent'] as num?)?.toInt() ?? 0,
        qtyReceived: (j['QtyReceived'] as num?)?.toInt(),
        status: j['Status']?.toString() ?? 'sent',
        sentBy: j['SentBy']?.toString(),
        receivedBy: j['ReceivedBy']?.toString(),
        sentAt: DateTime.tryParse(j['SentAt']?.toString() ?? ''),
        receivedAt: DateTime.tryParse(j['ReceivedAt']?.toString() ?? ''),
      );
}

class InventoryService {
  static String errorMessage(Object e) {
    final s = e.toString();
    final match = RegExp(r'"message"\s*:\s*"([^"]+)"').firstMatch(s);
    if (match != null) return match.group(1)!;
    return 'حدث خطأ — حاول مرة أخرى';
  }

  static Future<List<InvItem>> getItems() async {
    final res = await ApiService.get('inventory/items');
    return (res as List)
        .map((e) => InvItem.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  static Future<int?> createItem(Map<String, dynamic> body) async {
    final res = await ApiService.post('inventory/items', body);
    return (res as Map)['itemId'] as int?;
  }

  static Future<void> updateItem(int id, Map<String, dynamic> body) async {
    await ApiService.put('inventory/items/$id', body);
  }

  static Future<void> addVariant(int itemId, String label) async {
    await ApiService.post('inventory/items/$itemId/variants', {'label': label});
  }

  static Future<int> bulkVariants(int itemId, List<String> labels) async {
    final res = await ApiService.post('inventory/items/$itemId/variants/bulk', {'labels': labels});
    return ((res as Map)['added'] as num?)?.toInt() ?? 0;
  }

  static Future<void> updateVariant(int id, {String? label, bool? isActive}) async {
    await ApiService.put('inventory/variants/$id', {
      if (label != null) 'label': label,
      if (isActive != null) 'isActive': isActive,
    });
  }

  static Future<({List<StockRow> rows, int totalQty, double totalValue})> getStock({
    int? branchId, bool includeZero = false,
  }) async {
    final q = <String>[
      if (branchId != null) 'branchId=$branchId',
      if (includeZero) 'includeZero=1',
    ].join('&');
    final res = await ApiService.get('inventory/stock${q.isEmpty ? '' : '?$q'}');
    final m = Map<String, dynamic>.from(res as Map);
    return (
      rows: ((m['rows'] as List?) ?? [])
          .map((e) => StockRow.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
      totalQty: (m['totalQty'] as num?)?.toInt() ?? 0,
      totalValue: (m['totalValue'] as num?)?.toDouble() ?? 0,
    );
  }

  static Future<void> postOpening(int branchId, List<({int variantId, int qty})> lines, String? byName) async {
    await ApiService.post('inventory/opening', {
      'branchId': branchId,
      'byName': byName,
      'lines': lines.map((l) => {'variantId': l.variantId, 'qty': l.qty}).toList(),
    });
  }

  // ── المرحلة 2: بيع وشراء وتحويلات وتسويات وتقارير ──

  static Future<bool> freeFirstCheck(int itemId, int childId) async {
    final res = await ApiService.get('inventory/free-first?itemId=$itemId&childId=$childId');
    return (res as Map)['eligible'] == true;
  }

  static Future<List<Map<String, dynamic>>> getMovements(int variantId, {int? branchId}) async {
    final q = branchId != null ? '?branchId=$branchId' : '';
    final res = await ApiService.get('inventory/movements?variantId=$variantId$q');
    return (res as List)
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
  }

  static Future<List<Map<String, dynamic>>> getRefMovements(String refType, int refId) async {
    final res = await ApiService.get('inventory/ref-movements?refType=$refType&refId=$refId');
    return (res as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }

  static Future<List<TransferRow>> getTransfers({int? branchId, String? status}) async {
    final q = <String>[
      if (branchId != null) 'branchId=$branchId',
      if (status != null) 'status=$status',
    ].join('&');
    final res = await ApiService.get('inventory/transfers${q.isEmpty ? '' : '?$q'}');
    return (res as List)
        .map((e) => TransferRow.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  static Future<void> createTransfer({
    required int variantId, required int fromBranchId, required int toBranchId,
    required int qty, String? byName, String? notes,
  }) async {
    await ApiService.post('inventory/transfers', {
      'variantId': variantId, 'fromBranchId': fromBranchId, 'toBranchId': toBranchId,
      'qty': qty, 'byName': byName, 'notes': notes,
    });
  }

  static Future<String> receiveTransfer(int id, int qtyReceived, String? byName) async {
    final res = await ApiService.post('inventory/transfers/$id/receive', {
      'qtyReceived': qtyReceived, 'byName': byName,
    });
    return (res as Map)['message']?.toString() ?? 'تم الاستلام';
  }

  static Future<int> adjustStock({
    required int branchId, required int variantId, required int countedQty,
    required String reason, String? byName,
  }) async {
    final res = await ApiService.post('inventory/adjust', {
      'branchId': branchId, 'variantId': variantId, 'countedQty': countedQty,
      'reason': reason, 'byName': byName,
    });
    return ((res as Map)['diff'] as num?)?.toInt() ?? 0;
  }

  static Future<List<Map<String, dynamic>>> itemSalesReport({DateTime? from, DateTime? to, int? branchId}) async {
    String fmt(DateTime d) =>
        '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
    final q = <String>[
      if (from != null) 'from=${fmt(from)}',
      if (to != null) 'to=${fmt(to)}',
      if (branchId != null) 'branchId=$branchId',
    ].join('&');
    final res = await ApiService.get('inventory/reports/item-sales${q.isEmpty ? '' : '?$q'}');
    return (res as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }


  // ═══════════════ المرحلة 3: الموردون والمشتريات والمستحقات ═══════════════

  static Future<List<SupplierRow>> getSuppliers() async {
    final res = await ApiService.get('inventory/suppliers');
    return (res as List)
        .map((e) => SupplierRow.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  static Future<int> createSupplier({required String name, String? phone, String? notes}) async {
    final res = await ApiService.post('inventory/suppliers', {
      'name': name,
      'phone': phone,
      'notes': notes,
    });
    return (res as Map)['supplierId'] as int;
  }

  static Future<void> updateSupplier(int id,
      {required String name, String? phone, String? notes, bool? isActive}) async {
    await ApiService.put('inventory/suppliers/$id', {
      'name': name,
      'phone': phone,
      'notes': notes,
      'isActive': isActive,
    });
  }

  static Future<({int purchaseId, double total})> createPurchase({
    required int supplierId,
    required int branchId,
    DateTime? date,
    String? notes,
    required List<({int variantId, int qty, double unitCost})> lines,
    String? byName,
  }) async {
    final res = await ApiService.post('inventory/purchases', {
      'supplierId': supplierId,
      'branchId': branchId,
      'date': date?.toIso8601String(),
      'notes': notes,
      'lines': lines
          .map((l) => {'variantId': l.variantId, 'qty': l.qty, 'unitCost': l.unitCost})
          .toList(),
      'byName': byName,
    });
    final m = res as Map;
    return (purchaseId: m['purchaseId'] as int, total: (m['totalAmount'] as num).toDouble());
  }

  static Future<List<PurchaseRow>> getPurchases({int? supplierId}) async {
    final res = await ApiService.get(
        'inventory/purchases${supplierId != null ? '?supplierId=$supplierId' : ''}');
    return (res as List)
        .map((e) => PurchaseRow.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  static Future<Map<String, dynamic>> supplierStatement(int id) async {
    final res = await ApiService.get('inventory/suppliers/$id/statement');
    return Map<String, dynamic>.from(res as Map);
  }

  static Future<void> paySupplier(int id,
      {required double amount, int? purchaseId, DateTime? date, required int branchId, String? byName}) async {
    await ApiService.post('inventory/suppliers/$id/payments', {
      'amount': amount,
      'purchaseId': purchaseId,
      'date': date?.toIso8601String(),
      'branchId': branchId,
      'byName': byName,
    });
  }

  static Future<List<ItemSaleRow>> getItemSales({int? childId, bool openOnly = false}) async {
    final q = [
      if (childId != null) 'childId=$childId',
      if (openOnly) 'openOnly=1',
    ].join('&');
    final res = await ApiService.get('inventory/item-sales${q.isEmpty ? '' : '?$q'}');
    return (res as List)
        .map((e) => ItemSaleRow.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  /// سداد باقي بيع صنف — يعيد الباقي الجديد بعد السداد
  static Future<double> payItemSale(int saleId,
      {required double amount, String? userAdd, String? receiptNo}) async {
    final res = await ApiService.post('inventory/item-sales/$saleId/payments', {
      'amount': amount,
      'userAdd': userAdd,
      'receiptNo': receiptNo,
    });
    return ((res as Map)['remaining'] as num).toDouble();
  }

  /// أنواع الإيرادات (لربط الصنف بنوع إيراد عند البيع)
  static Future<List<({int id, String name})>> getIncomeKinds() async {
    final res = await ApiService.getFinancialKinds(isIncome: true);
    return res
        .map((e) {
          final m = Map<String, dynamic>.from(e as Map);
          return (id: (m['ID'] as num).toInt(), name: m['incomeKind']?.toString() ?? '');
        })
        .toList();
  }
}

/// 🧾 مورد
class SupplierRow {
  final int id;
  final String name;
  final String? phone;
  final String? notes;
  final bool isActive;
  final double totalPurchases;
  final double totalPaid;
  final double remaining;
  SupplierRow({required this.id, required this.name, this.phone, this.notes,
      required this.isActive, required this.totalPurchases, required this.totalPaid,
      required this.remaining});
  factory SupplierRow.fromJson(Map<String, dynamic> j) => SupplierRow(
        id: j['SupplierID'] as int,
        name: j['SupplierName']?.toString() ?? '',
        phone: j['Phone']?.toString(),
        notes: j['Notes']?.toString(),
        isActive: j['IsActive'] == true || j['IsActive'] == 1,
        totalPurchases: (j['TotalPurchases'] as num?)?.toDouble() ?? 0,
        totalPaid: (j['TotalPaid'] as num?)?.toDouble() ?? 0,
        remaining: (j['Remaining'] as num?)?.toDouble() ?? 0,
      );
}

/// 🧾 فاتورة شراء وأسطرها
class PurchaseRow {
  final int id;
  final int supplierId;
  final String supplierName;
  final int branchId;
  final DateTime? date;
  final double total;
  final double paid;
  final double remaining;
  final String? notes;
  final List<({String itemName, String variantLabel, int qty, double unitCost})> lines;
  PurchaseRow({required this.id, required this.supplierId, required this.supplierName,
      required this.branchId, this.date, required this.total, required this.paid,
      required this.remaining, this.notes, required this.lines});
  factory PurchaseRow.fromJson(Map<String, dynamic> j) => PurchaseRow(
        id: j['PurchaseID'] as int,
        supplierId: j['SupplierID'] as int,
        supplierName: j['SupplierName']?.toString() ?? '',
        branchId: j['BranchID'] as int,
        date: j['PurchaseDate'] != null ? DateTime.tryParse(j['PurchaseDate'].toString()) : null,
        total: (j['TotalAmount'] as num?)?.toDouble() ?? 0,
        paid: (j['PaidAmount'] as num?)?.toDouble() ?? 0,
        remaining: (j['Remaining'] as num?)?.toDouble() ?? 0,
        notes: j['Notes']?.toString(),
        lines: ((j['lines'] as List?) ?? [])
            .map((e) {
              final m = Map<String, dynamic>.from(e as Map);
              return (
                itemName: m['ItemName']?.toString() ?? '',
                variantLabel: m['VariantLabel']?.toString() ?? '',
                qty: (m['Qty'] as num?)?.toInt() ?? 0,
                unitCost: (m['UnitCost'] as num?)?.toDouble() ?? 0,
              );
            })
            .toList(),
      );
}

/// 🧒 بيع صنف لطفل (قد يكون بالأجل)
class ItemSaleRow {
  final int id;
  final int childId;
  final String childName;
  final String itemName;
  final String variantLabel;
  final int branchId;
  final int qty;
  final double unitPrice;
  final double total;
  final double paid;
  final double remaining;
  final bool isFree;
  final DateTime? createdAt;
  ItemSaleRow({required this.id, required this.childId, required this.childName,
      required this.itemName, required this.variantLabel, required this.branchId,
      required this.qty, required this.unitPrice, required this.total,
      required this.paid, required this.remaining, required this.isFree, this.createdAt});
  factory ItemSaleRow.fromJson(Map<String, dynamic> j) => ItemSaleRow(
        id: j['SaleID'] as int,
        childId: j['ChildID'] as int,
        childName: j['ChildName']?.toString() ?? '',
        itemName: j['ItemName']?.toString() ?? '',
        variantLabel: j['VariantLabel']?.toString() ?? '',
        branchId: j['BranchID'] as int,
        qty: (j['Qty'] as num?)?.toInt() ?? 0,
        unitPrice: (j['UnitPrice'] as num?)?.toDouble() ?? 0,
        total: (j['TotalAmount'] as num?)?.toDouble() ?? 0,
        paid: (j['PaidAmount'] as num?)?.toDouble() ?? 0,
        remaining: (j['Remaining'] as num?)?.toDouble() ?? 0,
        isFree: j['IsFree'] == true || j['IsFree'] == 1,
        createdAt: j['CreatedAt'] != null ? DateTime.tryParse(j['CreatedAt'].toString()) : null,
      );
}
