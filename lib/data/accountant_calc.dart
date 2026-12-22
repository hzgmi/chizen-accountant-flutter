import '../core/format.dart';
import 'models.dart';

// ───────────────────────── receipts & commissions ─────────────────────────

class ReceiptRecord {
  ReceiptRecord({required this.id, required this.data});

  final String id;
  final Map<String, dynamic> data;

  String get status => asString(data['status']).trim().toLowerCase();

  String get orderId => asString(data['orderId']);

  String get orderNumber => asString(data['orderNumber']);

  String get orderRef =>
      orderNumber.isNotEmpty ? orderNumber : last6(orderId).toUpperCase();

  String get deliveryMgrId => asString(data['deliveryMgrId']);

  String get deliveryMgrName => asString(data['deliveryMgrName']);

  String get customerId => asString(data['customerId']);

  String get customerName => asString(data['customerName']);

  double get total => asDouble(data['total']);

  String get paymentMethod => asString(data['paymentMethod']).trim().toLowerCase();

  bool get isCod => paymentMethod == 'cod';

  double get commissionAmount => asDouble(data['commissionAmount']);

  String get disputeReason => asString(data['disputeReason']);

  String get confirmedByName => asString(data['confirmedByName']);

  String get imageUrl {
    for (final k in const [
      'receiptUrl',
      'imageUrl',
      'image',
      'url',
      'photoUrl',
      'sanadUrl',
      'attachmentUrl',
    ]) {
      final v = asString(data[k]).trim();
      if (v.isNotEmpty) return v;
    }
    return '';
  }

  DateTime? get sentAt => firstDate([
        data['sentAt'],
        data['createdAt'],
        data['deliveredAt'],
        data['updatedAt'],
      ]);

  DateTime? get confirmedAt => asDate(data['confirmedAt']);

  DateTime? get disputedAt => asDate(data['disputedAt']);

  String get statusLabel {
    switch (status) {
      case 'pending_review':
        return 'بانتظار المراجعة';
      case 'confirmed':
        return 'مؤكد';
      case 'disputed':
        return 'معترض عليه';
      default:
        return status.isEmpty ? 'غير محدد' : status;
    }
  }

  String get statusTone {
    switch (status) {
      case 'confirmed':
        return 'green';
      case 'disputed':
        return 'red';
      case 'pending_review':
        return 'amber';
      default:
        return 'violet';
    }
  }
}

class CommissionRecord {
  CommissionRecord({required this.id, required this.data});

  final String id;
  final Map<String, dynamic> data;

  String get employeeId {
    final a = asString(data['employeeId']).trim();
    if (a.isNotEmpty) return a;
    return asString(data['userId']).trim();
  }

  String get employeeName {
    final a = asString(data['employeeName']).trim();
    if (a.isNotEmpty) return a;
    return asString(data['userName']).trim();
  }

  String get employeeRole => asString(data['employeeRole']).trim();

  double get amount => firstNonZero([
        data['commissionAmount'],
        data['amount'],
      ]);

  String get status => asString(data['status']).trim().toLowerCase();

  String get orderId => asString(data['orderId']);

  String get orderNumber => asString(data['orderNumber']);

  String get orderRef =>
      orderNumber.isNotEmpty ? orderNumber : last6(orderId).toUpperCase();

  String get type => asString(data['type']).trim();

  String get category => asString(data['category']).trim();

  String get receiptId => asString(data['receiptId']);

  DateTime? get earnedAt => firstDate([
        data['earnedAt'],
        data['createdAt'],
        data['deliveredAt'],
        data['paidAt'],
      ]);

  DateTime? get paidAt => asDate(data['paidAt']);

  bool get isPaid => status == 'paid';

  bool get isCancelled => status == 'cancelled' || status == 'canceled';

  bool get isUnpaid =>
      !isPaid && !isCancelled && (status == 'earned' || status == 'pending' || status.isEmpty);

  String get statusLabel {
    if (isPaid) return 'مصروفة';
    if (isCancelled) return 'ملغاة';
    if (isUnpaid) return 'مستحقة';
    return status;
  }

  String get statusTone {
    if (isPaid) return 'green';
    if (isCancelled) return 'red';
    return 'amber';
  }

  String get title {
    if (type == 'delivery') return 'عمولة توصيل';
    if (employeeRole == 'cat_manager') {
      return category.isNotEmpty ? 'عمولة فئة ($category)' : 'عمولة إدارة قسم';
    }
    if (employeeRole == 'bookings_mgr') return 'عمولة حجوزات';
    return 'عمولة';
  }
}

// ───────────────────────── supplier debts ─────────────────────────

class SupplierDebtOrder {
  SupplierDebtOrder({
    required this.orderId,
    required this.dueReady,
    required this.daysLeft,
    required this.time,
  });

  final String orderId;
  final bool dueReady;
  final int daysLeft;
  final DateTime? time;
}

class SupplierDebt {
  SupplierDebt({
    required this.supplierId,
    required this.supplierName,
    required this.supplierPhone,
  });

  final String supplierId;
  final String supplierName;
  final String supplierPhone;

  double total = 0;
  double readyTotal = 0;
  double waitingTotal = 0;
  int items = 0;
  int readyItems = 0;
  int waitingItems = 0;
  bool documented = false;
  final Map<String, SupplierDebtOrder> orders = {};
  final Set<String> documentedOrderIds = {};
  double paidTotal = 0;
  double documentedTotal = 0;
  double undocumentedReadyTotal = 0;

  String get key => supplierId.isNotEmpty ? supplierId : supplierName;

  /// المتبقي بعد سداد الدفعات الموثقة للمورد (لا يقل عن صفر).
  double get remainingTotal {
    final r = total - paidTotal;
    return r < 0 ? 0 : r;
  }

  double get remainingReady {
    final r = readyTotal - paidTotal;
    return r < 0 ? 0 : r;
  }

  /// المبلغ المستحق الجاهز للتوثيق (طلبات مستحقة لم تُوثَّق بعد، بعد خصم الدفعات).
  double get documentableReady {
    final r = undocumentedReadyTotal - paidTotal;
    return r < 0 ? 0 : r;
  }

  int get minWaitingDays {
    var m = 0;
    for (final o in orders.values) {
      if (!o.dueReady && o.daysLeft > m) m = o.daysLeft;
    }
    return m;
  }
}

/// ديون الموردين المحسوبة من الطلبات المسلّمة/المكتملة على أساس سعر التكلفة،
/// مع نافذة 3 أيام بعد التسليم قبل استحقاق التوثيق (نفس منطق لوحة المحاسب).
List<SupplierDebt> computeSupplierDebts({
  required List<OrderRecord> orders,
  required List<ProductRecord> products,
  required List<TransactionRecord> transactions,
  DateTime? now,
}) {
  final nowMs = (now ?? DateTime.now()).millisecondsSinceEpoch;
  const threeDays = 3 * 24 * 60 * 60 * 1000;

  final productById = <String, ProductRecord>{};
  for (final p in products) {
    productById[p.id] = p;
  }

  final documented = <String>{};
  final paidBySupplier = <String, double>{};
  for (final t in transactions) {
    if (t.status == 'rejected') continue;
    final sid = t.supplierId.trim().isNotEmpty
        ? t.supplierId.trim()
        : (t.userId.trim().isNotEmpty
            ? t.userId.trim()
            : (t.supplierName.trim().isNotEmpty
                ? t.supplierName.trim()
                : t.userName.trim()));
    if ((t.type == 'supplier_due' || t.type == 'supplier_debt')) {
      final ref = t.orderRef.isNotEmpty ? t.orderRef : t.orderId;
      documented.add('$sid|$ref');
      for (final oid in t.orderIds) {
        documented.add('$sid|$oid');
      }
    } else if (t.type == 'paid' &&
        (t.userRole == 'supplier' || t.supplierId.isNotEmpty) &&
        sid.isNotEmpty) {
      paidBySupplier[sid] = (paidBySupplier[sid] ?? 0) + t.amount;
    }
  }

  final map = <String, SupplierDebt>{};

  for (final o in orders) {
    final st = o.status.toLowerCase();
    if (st != 'delivered' && st != 'completed') continue;
    final dAt = firstDate([
      o.data['deliveredAt'],
      o.data['fulfilledAt'],
      o.data['completedAt'],
      o.data['updatedAt'],
      o.data['createdAt'],
    ]);
    final dMs = dAt?.millisecondsSinceEpoch ?? 0;
    final ageMs = dMs != 0 ? (nowMs - dMs) : threeDays;
    final dueReady = ageMs >= threeDays;
    final daysLeft = dueReady ? 0 : ((threeDays - ageMs) / 86400000).ceil();

    for (final it in o.rawItems) {
      final prod = productById[it.productId.isNotEmpty
          ? it.productId
          : asString(it.raw['id'])];
      var sid = it.supplierId;
      if (sid.isEmpty && prod != null) sid = prod.supplierId;
      var sname = it.supplierName;
      if (sname.isEmpty && prod != null && prod.supplierName.isNotEmpty) {
        sname = prod.supplierName;
      }
      if (sname.isEmpty) sname = sid.isNotEmpty ? sid : 'مورد غير معروف';
      var sphone = it.supplierPhone;
      if (sphone.isEmpty && prod != null) sphone = prod.supplierPhone;
      final qty = it.qty;
      var cost = it.costPrice;
      if (cost == 0 && prod != null) {
        cost = firstNonZero([prod.data['costPrice'], prod.data['cost']]);
      }
      final lineTotal = cost * qty;
      final key = sid.isNotEmpty ? sid : sname;
      final debt = map.putIfAbsent(
        key,
        () => SupplierDebt(
          supplierId: sid,
          supplierName: sname,
          supplierPhone: sphone,
        ),
      );
      debt.total += lineTotal;
      debt.items += 1;
      final existingOrder = debt.orders[o.id];
      if (existingOrder == null) {
        debt.orders[o.id] = SupplierDebtOrder(
          orderId: o.id,
          dueReady: dueReady,
          daysLeft: daysLeft,
          time: dAt,
        );
      }
      final dk = '$key|${o.id}';
      final isDoc = documented.contains(dk);
      if (dueReady) {
        debt.readyTotal += lineTotal;
        debt.readyItems += 1;
        if (isDoc) {
          debt.documentedOrderIds.add(o.id);
          debt.documentedTotal += lineTotal;
        } else {
          debt.undocumentedReadyTotal += lineTotal;
        }
      } else {
        debt.waitingTotal += lineTotal;
        debt.waitingItems += 1;
      }
      if (isDoc) {
        debt.documented = true;
      }
    }
  }

  for (final d in map.values) {
    final sid = d.supplierId.isNotEmpty ? d.supplierId : d.supplierName;
    d.paidTotal = paidBySupplier[sid] ?? 0;
  }

  final list = map.values.toList();
  list.sort((a, b) {
    final c = b.remainingReady.compareTo(a.remainingReady);
    if (c != 0) return c;
    return b.remainingTotal.compareTo(a.remainingTotal);
  });
  return list;
}

// ───────────────────────── employees ─────────────────────────

const Set<String> kStaffRoles = {
  'super_admin',
  'superadmin',
  'cat_manager',
  'delivery_mgr',
  'accountant',
  'bookings_mgr',
};

bool isStaffRole(String role) => kStaffRoles.contains(role.trim());

class EmployeeAccount {
  EmployeeAccount({required this.user});

  final UserRecord user;

  double advances = 0;
  double deductions = 0;
  double paid = 0;
  double salary = 0;
  double expenses = 0;
  double income = 0;
  double commissionsPending = 0;
  double commissionsPaid = 0;
  int txCount = 0;
  int commissionsCount = 0;

  String get uid => user.id;

  String get name => user.name.isNotEmpty
      ? user.name
      : (user.email.isNotEmpty ? user.email : (user.phone.isNotEmpty ? user.phone : 'موظف'));

  double get staffExpense => paid + salary;

  /// السلف القائمة على الموظف: التقدمات ناقص (الخصومات + المدفوعات + الرواتب).
  double get outstanding => advances - (deductions + paid + salary);

  double get totalCommissions => commissionsPending + commissionsPaid;

  bool get hasActivity =>
      txCount > 0 ||
      commissionsCount > 0 ||
      advances != 0 ||
      deductions != 0 ||
      paid != 0 ||
      salary != 0;
}

List<EmployeeAccount> computeEmployeeAccounts({
  required List<UserRecord> users,
  required List<TransactionRecord> transactions,
  required List<CommissionRecord> commissions,
}) {
  final map = <String, EmployeeAccount>{};

  for (final u in users) {
    if (!isStaffRole(u.role)) continue;
    map[u.id] = EmployeeAccount(user: u);
  }

  for (final t in transactions) {
    if (t.status == 'rejected') continue;
    final isSupplier = t.userRole == 'supplier' ||
        (t.supplierId.isNotEmpty && t.type != 'income' && t.type != 'expense');
    if (isSupplier) continue;
    final uid = t.userId;
    if (uid.isEmpty) continue;
    var acc = map[uid];
    if (acc == null) {
      if (!isStaffRole(t.userRole) &&
          (t.type == 'expense' || t.type == 'income')) {
        continue;
      }
      acc = EmployeeAccount(
        user: UserRecord(
          id: uid,
          data: <String, dynamic>{
            'name': t.userName.isNotEmpty ? t.userName : 'موظف',
            'role': t.userRole.isNotEmpty ? t.userRole : 'employee',
          },
        ),
      );
      map[uid] = acc;
    }
    final isCommissionPayout = t.data['commissionId'] != null &&
        asString(t.data['commissionId']).trim().isNotEmpty;
    switch (t.type) {
      case 'advance':
        acc.advances += t.amount;
        break;
      case 'deduction':
        acc.deductions += t.amount;
        break;
      case 'paid':
        if (isCommissionPayout) {
          acc.txCount += 1;
          continue;
        }
        acc.paid += t.amount;
        break;
      case 'salary':
        acc.salary += t.amount;
        break;
      case 'expense':
        acc.expenses += t.amount;
        break;
      case 'income':
        acc.income += t.amount;
        break;
      default:
        break;
    }
    acc.txCount += 1;
  }

  for (final c in commissions) {
    if (c.isCancelled) continue;
    final uid = c.employeeId;
    if (uid.isEmpty) continue;
    var acc = map[uid];
    if (acc == null) {
      if (!isStaffRole(c.employeeRole)) continue;
      acc = EmployeeAccount(
        user: UserRecord(
          id: uid,
          data: <String, dynamic>{
            'name': c.employeeName.isNotEmpty ? c.employeeName : 'موظف',
            'role': c.employeeRole,
          },
        ),
      );
      map[uid] = acc;
    }
    acc.commissionsCount += 1;
    if (c.isPaid) {
      acc.commissionsPaid += c.amount;
    } else if (c.isUnpaid) {
      acc.commissionsPending += c.amount;
    }
  }

  final list = map.values.toList();
  list.sort((a, b) {
    final d = b.outstanding.compareTo(a.outstanding);
    if (d != 0) return d;
    final p = b.commissionsPending.compareTo(a.commissionsPending);
    if (p != 0) return p;
    return a.name.compareTo(b.name);
  });
  return list;
}

// ───────────────────────── period summary ─────────────────────────

class PeriodRange {
  const PeriodRange({this.start, this.end});

  final DateTime? start;
  final DateTime? end;

  bool contains(DateTime? d) {
    if (d == null) return start == null && end == null;
    final local = d.toLocal();
    if (start != null && local.isBefore(start!)) return false;
    if (end != null && local.isAfter(end!)) return false;
    return true;
  }
}

PeriodRange rangeForPeriod(String period, {DateTime? now, DateTime? customStart, DateTime? customEnd}) {
  final n = now ?? DateTime.now();
  final today = DateTime(n.year, n.month, n.day);
  switch (period) {
    case 'today':
      return PeriodRange(start: today);
    case 'week':
      return PeriodRange(start: today.subtract(const Duration(days: 7)));
    case 'month':
      return PeriodRange(start: today.subtract(const Duration(days: 30)));
    case 'custom':
      if (customStart == null && customEnd == null) return const PeriodRange();
      final s = customStart == null
          ? null
          : DateTime(customStart.year, customStart.month, customStart.day);
      final e = customEnd == null
          ? null
          : DateTime(customEnd.year, customEnd.month, customEnd.day, 23, 59, 59, 999);
      return PeriodRange(start: s, end: e);
    default:
      return const PeriodRange();
  }
}

class AccountantSummary {
  AccountantSummary({
    required this.completedOrders,
    required this.pendingOrdersCount,
    required this.refundedCount,
    required this.orderRevenue,
    required this.txIncome,
    required this.txExpense,
    required this.txAdvance,
    required this.txDeduction,
    required this.txPaid,
    required this.txSalary,
    required this.staffExpense,
    required this.supplierPaid,
    required this.commissionsExpense,
    required this.commissionDue,
    required this.cogs,
    required this.refundedValue,
    required this.pendingValue,
    required this.grossProfit,
    required this.totalIncome,
    required this.totalExpense,
    required this.net,
    required this.payMap,
    required this.periodTransactions,
    required this.ordersWithMissingCost,
  });

  final List<OrderRecord> completedOrders;
  final int pendingOrdersCount;
  final int refundedCount;
  final double orderRevenue;
  final double txIncome;
  final double txExpense;
  final double txAdvance;
  final double txDeduction;
  final double txPaid;
  final double txSalary;
  final double staffExpense;
  final double supplierPaid;
  final double commissionsExpense;
  final double commissionDue;
  final double cogs;
  final double refundedValue;
  final double pendingValue;
  final double grossProfit;
  final double totalIncome;
  final double totalExpense;
  final double net;
  final Map<String, double> payMap;
  final List<TransactionRecord> periodTransactions;
  final int ordersWithMissingCost;

  int get completedCount => completedOrders.length;

  double get profitMargin => totalIncome > 0 ? (net / totalIncome) * 100 : 0;

  double get averageOrderValue =>
      completedOrders.isEmpty ? 0 : orderRevenue / completedOrders.length;
}

AccountantSummary computeAccountant({
  required List<OrderRecord> orders,
  required List<ProductRecord> products,
  required List<TransactionRecord> transactions,
  required List<CommissionRecord> commissions,
  required String period,
  DateTime? nowParam,
  DateTime? customStart,
  DateTime? customEnd,
  PeriodRange? range,
}) {
  final now = nowParam ?? DateTime.now();
  final r = range ??
      rangeForPeriod(period, now: now, customStart: customStart, customEnd: customEnd);

  final productById = <String, ProductRecord>{};
  final productByName = <String, ProductRecord>{};
  for (final p in products) {
    productById[p.id] = p;
    if (p.name.trim().isNotEmpty) productByName[p.name.trim()] = p;
  }

  final completed = <OrderRecord>[];
  var pendingOrdersCount = 0;
  var refundedCount = 0;
  var orderRevenue = 0.0;
  var pendingValue = 0.0;
  var refundedValue = 0.0;
  var cogs = 0.0;
  var ordersWithMissingCost = 0;
  final payMap = <String, double>{};

  for (final o in orders) {
    if (!r.contains(o.createdAt)) continue;
    final st = o.status;
    if (st == 'completed') {
      completed.add(o);
      orderRevenue += o.total;
      final pm = orderPaymentLabel(o);
      payMap[pm] = (payMap[pm] ?? 0) + o.total;
      final items = o.allItems;
      var missing = false;
      for (final it in items) {
        final prod = productById[it.productId] ??
            productByName[it.name.trim()] ??
            (it.raw['id'] != null ? productById[asString(it.raw['id'])] : null);
        var cost = it.costPrice;
        if (cost == 0 && prod != null) cost = prod.costPrice;
        if (cost == 0 && it.price > 0) missing = true;
        cogs += cost * it.qty;
      }
      if (missing) ordersWithMissingCost += 1;
    } else if (st == 'pending') {
      pendingOrdersCount += 1;
      pendingValue += o.total;
    }
    if (st == 'refunded' || o.data['refunded'] == true) {
      refundedCount += 1;
      refundedValue += o.total;
    }
  }

  var txIncome = 0.0;
  var txExpense = 0.0;
  var txAdvance = 0.0;
  var txDeduction = 0.0;
  var txPaid = 0.0;
  var txSalary = 0.0;
  var staffExpense = 0.0;
  var supplierPaid = 0.0;
  final periodTx = <TransactionRecord>[];

  for (final t in transactions) {
    if (!r.contains(t.createdAt)) continue;
    periodTx.add(t);
    if (t.status == 'rejected') continue;
    final a = t.amount;
    final isSupplier = t.userRole == 'supplier' ||
        (t.supplierId.isNotEmpty && t.type != 'income' && t.type != 'expense');
    switch (t.type) {
      case 'income':
        txIncome += a;
        break;
      case 'expense':
        txExpense += a;
        break;
      case 'advance':
        txAdvance += a;
        break;
      case 'deduction':
        txDeduction += a;
        break;
      case 'paid':
        txPaid += a;
        if (isSupplier) {
          supplierPaid += a;
        } else {
          final isCommissionPayout = t.data['commissionId'] != null &&
              asString(t.data['commissionId']).trim().isNotEmpty;
          if (!isCommissionPayout) staffExpense += a;
        }
        break;
      case 'salary':
        txSalary += a;
        if (!isSupplier) staffExpense += a;
        break;
      default:
        break;
    }
  }

  var commissionsExpense = 0.0;
  for (final c in commissions) {
    if (c.isCancelled) continue;
    if (!r.contains(c.earnedAt)) continue;
    commissionsExpense += c.amount;
  }

  // عمولات مستحقة غير مصروفة (كل الفترات) — التزامات حالية.
  var commissionDue = 0.0;
  for (final c in commissions) {
    if (c.isCancelled) continue;
    if (c.isUnpaid) commissionDue += c.amount;
  }

  final totalIncome = orderRevenue + txIncome;
  final totalExpense = txExpense + refundedValue + staffExpense + commissionsExpense;
  final grossProfit = totalIncome - cogs;
  final net = grossProfit - (txExpense + refundedValue + staffExpense + commissionsExpense);

  return AccountantSummary(
    completedOrders: completed,
    pendingOrdersCount: pendingOrdersCount,
    refundedCount: refundedCount,
    orderRevenue: orderRevenue,
    txIncome: txIncome,
    txExpense: txExpense,
    txAdvance: txAdvance,
    txDeduction: txDeduction,
    txPaid: txPaid,
    txSalary: txSalary,
    staffExpense: staffExpense,
    supplierPaid: supplierPaid,
    commissionsExpense: commissionsExpense,
    commissionDue: commissionDue,
    cogs: cogs,
    refundedValue: refundedValue,
    pendingValue: pendingValue,
    grossProfit: grossProfit,
    totalIncome: totalIncome,
    totalExpense: totalExpense,
    net: net,
    payMap: payMap,
    periodTransactions: periodTx,
    ordersWithMissingCost: ordersWithMissingCost,
  );
}

String orderPaymentLabel(OrderRecord o) {
  final pm = o.data['paymentMethod'];
  if (pm != null && pm.toString().trim().isNotEmpty) return pm.toString();
  final p = o.data['payment'];
  if (p is Map) {
    final m = asMap(p);
    final name = asString(m['bankName']).trim().isNotEmpty
        ? asString(m['bankName'])
        : asString(m['method']);
    if (name.trim().isNotEmpty) return name;
  } else if (p != null && p.toString().trim().isNotEmpty) {
    return p.toString();
  }
  final pm2 = o.data['payMethod'];
  if (pm2 != null && pm2.toString().trim().isNotEmpty) return pm2.toString();
  return 'غير محدد';
}

/// ملخص الإيراد حسب القسم من الطلبات المكتملة (للتقارير).
Map<String, double> revenueByCategory(List<OrderRecord> completedOrders) {
  final map = <String, double>{};
  for (final o in completedOrders) {
    final cats = o.categories;
    if (cats.isNotEmpty) {
      var any = false;
      for (final key in cats.keys) {
        final data = asMap(cats[key]);
        var sum = 0.0;
        for (final raw in asList(data['items'])) {
          if (raw is Map) {
            final it = OrderItem(asMap(raw));
            sum += it.price * it.qty;
          }
        }
        if (sum <= 0) sum = asDouble(data['total'] ?? data['amount']);
        if (sum > 0) {
          any = true;
          map[key] = (map[key] ?? 0) + sum;
        }
      }
      if (any) continue;
    }
    for (final it in o.rawItems) {
      final rawCat = asString(it.raw['category']).trim();
      final cat = rawCat.isNotEmpty ? rawCat : 'other';
      map[cat] = (map[cat] ?? 0) + it.subtotal;
    }
  }
  return map;
}

/// توزيع الإيراد على آخر [months] شهراً (للرسم البياني البسيط في التقارير).
class MonthPoint {
  const MonthPoint({
    required this.label,
    required this.revenue,
    required this.expenses,
    required this.profit,
  });

  final String label;
  final double revenue;
  final double expenses;
  final double profit;
}

const List<String> _arShortMonths = [
  'ينا',
  'فبر',
  'مار',
  'أبر',
  'ماي',
  'يون',
  'يول',
  'أغس',
  'سبت',
  'أكت',
  'نوف',
  'ديس',
];

List<MonthPoint> monthlyTrend({
  required List<OrderRecord> orders,
  required List<TransactionRecord> transactions,
  required List<CommissionRecord> commissions,
  DateTime? now,
  int months = 6,
}) {
  final n = now ?? DateTime.now();
  final points = <MonthPoint>[];
  for (var i = months - 1; i >= 0; i--) {
    final start = DateTime(n.year, n.month - i, 1);
    final end = DateTime(start.year, start.month + 1, 1);
    bool inMonth(DateTime? d) {
      if (d == null) return false;
      final l = d.toLocal();
      return !l.isBefore(start) && l.isBefore(end);
    }

    var revenue = 0.0;
    for (final o in orders) {
      if (o.status == 'completed' && inMonth(o.createdAt)) revenue += o.total;
    }
    for (final t in transactions) {
      if (t.status == 'rejected' || !inMonth(t.createdAt)) continue;
      if (t.type == 'income') revenue += t.amount;
    }
    var expenses = 0.0;
    for (final t in transactions) {
      if (t.status == 'rejected' || !inMonth(t.createdAt)) continue;
      if (t.type == 'expense') {
        expenses += t.amount;
      } else if (t.type == 'paid' || t.type == 'salary') {
        final isSupplier = t.userRole == 'supplier' || t.supplierId.isNotEmpty;
        final isCommissionPayout = t.data['commissionId'] != null &&
            asString(t.data['commissionId']).trim().isNotEmpty;
        if (!isSupplier && !isCommissionPayout) expenses += t.amount;
      }
    }
    for (final c in commissions) {
      if (c.isCancelled || !inMonth(c.earnedAt)) continue;
      expenses += c.amount;
    }
    points.add(MonthPoint(
      label: _arShortMonths[start.month - 1],
      revenue: revenue,
      expenses: expenses,
      profit: revenue - expenses,
    ));
  }
  return points;
}
