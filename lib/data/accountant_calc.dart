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
    if (type == 'delivery') return 'نسبة توصيل';
    if (employeeRole == 'cat_manager') {
      return category.isNotEmpty
          ? 'نسبة قسم (${categoryCommissionLabel(category)})'
          : 'نسبة إدارة قسم';
    }
    if (employeeRole == 'bookings_mgr') return 'نسبة حجوزات';
    return 'نسبة';
  }
}

// ───────────────────────── supplier debts ─────────────────────────

class SupplierDebtOrder {
  SupplierDebtOrder({
    required this.orderId,
    required this.dueReady,
    required this.daysLeft,
    required this.time,
    this.costMissing = false,
    this.amount = 0,
  });

  final String orderId;
  final bool dueReady;
  final int daysLeft;
  final DateTime? time;
  bool costMissing;
  double amount;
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

String _supIdOf(Map<String, dynamic> s) =>
    asString(s['id'] ?? s['supplierId'] ?? s['value']).trim();

String _supNameOf(Map<String, dynamic> s) => asString(s['name']).trim();

String _supPhoneOf(Map<String, dynamic> s) => asString(s['phone']).trim();

String _normText(String s) =>
    s.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');

Map<String, dynamic>? _matchSupplierMap(
  String raw,
  Map<String, Map<String, dynamic>> byId,
  Map<String, Map<String, dynamic>> byName,
) {
  final t = raw.trim();
  if (t.isEmpty) return null;
  return byId[t] ?? byName[_normText(t)];
}

String _resolveSupplierKey(
  String raw,
  Map<String, Map<String, dynamic>> byId,
  Map<String, Map<String, dynamic>> byName,
) {
  final hit = _matchSupplierMap(raw, byId, byName);
  if (hit != null) {
    final id = _supIdOf(hit);
    if (id.isNotEmpty) return id;
    final nm = _supNameOf(hit);
    if (nm.isNotEmpty) return nm;
  }
  return raw.trim();
}

bool _isDeliveredOrder(OrderRecord o) {
  const done = {'delivered', 'completed'};
  final st = o.status.trim().toLowerCase();
  final fs = asString(o.data['fulfillmentStage']).trim().toLowerCase();
  final ws = asString(o.data['workflowStatus']).trim().toLowerCase();
  return done.contains(st) || done.contains(fs) || done.contains(ws);
}

/// ديون الموردين المحسوبة تلقائياً من الطلبات المسلّمة/المكتملة على أساس سعر
/// التكلفة. يُحتسب الدين فوراً عند تأكيد التسليم (fulfillmentStage/workflowStatus
/// = delivered/completed) دون انتظار 3 أيام، وتُدرج جميع الموردين من
/// config/suppliers حتى لو لم تكن لهم طلبات بعد.
List<SupplierDebt> computeSupplierDebts({
  required List<OrderRecord> orders,
  required List<ProductRecord> products,
  required List<TransactionRecord> transactions,
  List<Map<String, dynamic>> suppliers = const [],
  DateTime? now,
}) {
  final productById = <String, ProductRecord>{};
  final productsByName = <String, List<ProductRecord>>{};
  for (final p in products) {
    productById[p.id] = p;
    final nm = _normText(p.name);
    if (nm.isNotEmpty) (productsByName[nm] ??= []).add(p);
  }

  final cfgById = <String, Map<String, dynamic>>{};
  final cfgByName = <String, Map<String, dynamic>>{};
  for (final s in suppliers) {
    final id = _supIdOf(s);
    final name = _supNameOf(s);
    if (id.isNotEmpty) cfgById[id] = s;
    if (name.isNotEmpty) cfgByName[_normText(name)] = s;
  }

  final documented = <String>{};
  final paidBySupplier = <String, double>{};
  for (final t in transactions) {
    if (t.status == 'rejected') continue;
    if (t.type == 'supplier_due' || t.type == 'supplier_debt') {
      final keys = <String>{};
      for (final raw in [t.supplierId, t.userId, t.supplierName, t.userName]) {
        final r = raw.trim();
        if (r.isEmpty) continue;
        keys.add(r);
        keys.add(_resolveSupplierKey(r, cfgById, cfgByName));
      }
      keys.removeWhere((k) => k.isEmpty);
      if (t.orderRef.trim().isNotEmpty) {
        for (final k in keys) {
          documented.add('$k|${t.orderRef.trim()}');
        }
      }
      if (t.orderId.trim().isNotEmpty) {
        for (final k in keys) {
          documented.add('$k|${t.orderId.trim()}');
        }
      }
      for (final oid in t.orderIds) {
        if (oid.trim().isEmpty) continue;
        for (final k in keys) {
          documented.add('$k|${oid.trim()}');
        }
      }
    } else if (t.type == 'paid' &&
        (t.userRole == 'supplier' || t.supplierId.isNotEmpty)) {
      final keys = <String>{};
      for (final raw in [t.supplierId, t.userId, t.supplierName, t.userName]) {
        final r = raw.trim();
        if (r.isEmpty) continue;
        keys.add(_resolveSupplierKey(r, cfgById, cfgByName));
      }
      keys.removeWhere((k) => k.isEmpty);
      for (final k in keys) {
        paidBySupplier[k] = (paidBySupplier[k] ?? 0) + t.amount;
      }
    }
  }

  final map = <String, SupplierDebt>{};
  for (final s in suppliers) {
    final id = _supIdOf(s);
    final name = _supNameOf(s);
    final phone = _supPhoneOf(s);
    if (id.isEmpty && name.isEmpty) continue;
    final key = id.isNotEmpty ? id : name;
    map.putIfAbsent(
      key,
      () => SupplierDebt(
        supplierId: id,
        supplierName: name.isNotEmpty ? name : id,
        supplierPhone: phone,
      ),
    );
  }

  for (final o in orders) {
    if (!_isDeliveredOrder(o)) continue;
    final dAt = firstDate([
      o.data['deliveredAt'],
      o.data['fulfilledAt'],
      o.data['completedAt'],
      o.data['updatedAt'],
      o.data['createdAt'],
    ]);

    for (final it in o.allItems) {
      final rawItemSup = it.supplierId.trim();
      final rawItemSupName = it.supplierName.trim();
      final id = it.productId.trim();
      ProductRecord? prod = id.isNotEmpty ? productById[id] : null;
      if (prod == null) {
        final nm = _normText(it.name);
        final cands = nm.isEmpty ? null : productsByName[nm];
        if (cands != null && cands.isNotEmpty) {
          if (cands.length == 1) {
            prod = cands.first;
          } else if (rawItemSup.isNotEmpty || rawItemSupName.isNotEmpty) {
            final rawWant = rawItemSup.isNotEmpty ? rawItemSup : rawItemSupName;
            final want = _matchSupplierMap(rawItemSup, cfgById, cfgByName) ??
                _matchSupplierMap(rawItemSupName, cfgById, cfgByName);
            final wantKey = _resolveSupplierKey(rawWant, cfgById, cfgByName);
            final hits = cands.where((p) {
              final pRaw = p.supplierId.trim().isNotEmpty
                  ? p.supplierId.trim()
                  : p.supplierName.trim();
              if (pRaw.isEmpty) return false;
              if (want != null) {
                final pHit = _matchSupplierMap(pRaw, cfgById, cfgByName);
                if (pHit != null) return identical(pHit, want);
              }
              return _resolveSupplierKey(pRaw, cfgById, cfgByName) == wantKey;
            }).toList();
            if (hits.length == 1) prod = hits.first;
          }
        }
      }

      Map<String, dynamic>? sup =
          _matchSupplierMap(rawItemSup, cfgById, cfgByName) ??
              _matchSupplierMap(rawItemSupName, cfgById, cfgByName);
      if (sup == null && prod != null) {
        final pRaw = prod.supplierId.trim().isNotEmpty
            ? prod.supplierId.trim()
            : prod.supplierName.trim();
        sup = _matchSupplierMap(pRaw, cfgById, cfgByName);
      }
      var sid = sup != null ? _supIdOf(sup) : '';
      var sname = sup != null ? _supNameOf(sup) : '';
      var sphone = sup != null ? _supPhoneOf(sup) : '';

      if (sup == null) {
        var rawSup = rawItemSup.isNotEmpty ? rawItemSup : rawItemSupName;
        var rawSupName = rawItemSupName;
        var rawPhone = it.supplierPhone.trim();
        if (rawSup.isEmpty && prod != null) {
          rawSup = prod.supplierId.trim().isNotEmpty
              ? prod.supplierId.trim()
              : prod.supplierName.trim();
          if (rawSupName.isEmpty) rawSupName = prod.supplierName.trim();
          if (rawPhone.isEmpty) rawPhone = prod.supplierPhone.trim();
        }
        if (rawSup.isEmpty) rawSup = rawSupName;
        // عنصر بلا مورد معروف لا يمكن أن يُنسب لأي مورد — يُتجاهل.
        if (rawSup.isEmpty) continue;
        final hit = _matchSupplierMap(rawSup, cfgById, cfgByName) ??
            _matchSupplierMap(rawSupName, cfgById, cfgByName);
        if (hit != null) {
          sid = _supIdOf(hit);
          sname = _supNameOf(hit);
          sphone = _supPhoneOf(hit);
        } else {
          sid = rawSup;
          sname = rawSupName.isNotEmpty ? rawSupName : rawSup;
          sphone = rawPhone;
        }
      }
      if (sid.isEmpty && sname.isEmpty) continue;
      final key = sid.isNotEmpty ? sid : sname;

      final qty = it.qty;
      var cost = it.costPrice;
      if (cost <= 0 && prod != null) {
        cost = firstNonZero([
          prod.data['costPrice'],
          prod.data['cost'],
          prod.data['purchasePrice'],
        ]);
      }
      final costMissing = cost <= 0;
      final lineTotal = cost * qty;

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
          dueReady: true,
          daysLeft: 0,
          time: dAt,
          costMissing: costMissing,
        );
      } else if (costMissing) {
        existingOrder.costMissing = true;
      }
      debt.orders[o.id]!.amount += lineTotal;

      final isDoc = documented.contains('$key|${o.id}') ||
          (sid.isNotEmpty && documented.contains('$sid|${o.id}')) ||
          (sname.isNotEmpty && documented.contains('$sname|${o.id}'));
      debt.readyTotal += lineTotal;
      debt.readyItems += 1;
      if (isDoc) {
        debt.documented = true;
        debt.documentedOrderIds.add(o.id);
        debt.documentedTotal += lineTotal;
      } else {
        debt.undocumentedReadyTotal += lineTotal;
      }
    }
  }

  for (final d in map.values) {
    final keys = <String>{
      if (d.supplierId.isNotEmpty) d.supplierId,
      if (d.supplierName.isNotEmpty)
        _resolveSupplierKey(d.supplierName, cfgById, cfgByName),
      if (d.key.isNotEmpty) d.key,
    };
    for (final k in keys) {
      final paid = paidBySupplier[k];
      if (paid != null) {
        d.paidTotal = paid;
        break;
      }
    }
  }

  final list = map.values.toList();
  list.sort((a, b) {
    final c = b.remainingReady.compareTo(a.remainingReady);
    if (c != 0) return c;
    final p = b.total.compareTo(a.total);
    if (p != 0) return p;
    final paid = b.paidTotal.compareTo(a.paidTotal);
    if (paid != 0) return paid;
    return a.supplierName.compareTo(b.supplierName);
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

  /// صافي مركز الموظف بعد مقابلة النسب المستحقة غير المصروفة مع السلف/المستحق
  /// عليه: موجب = زيادة مستحقة للموظف (له)، سالب = مستحق على الموظف (عليه).
  double get netPosition => commissionsPending - outstanding;

  /// زيادة لصالح الموظف (التطبيق مدين له).
  bool get hasNetCredit => netPosition > 0.5;

  /// نقص/مستحق على الموظف (هو المدين).
  bool get hasNetDebt => netPosition < -0.5;

  bool get hasActivity =>
      txCount > 0 ||
      commissionsCount > 0 ||
      advances != 0 ||
      deductions != 0 ||
      paid != 0 ||
      salary != 0;
}

/// وصف واضح لمركز الموظف: زيادة له / نقص عليه / متوازن.
String employeeNetLabel(double netPosition) {
  if (netPosition > 0.5) {
    return 'زيادة له ${formatInt(netPosition)} ر.ي';
  }
  if (netPosition < -0.5) {
    return 'نقص عليه ${formatInt(netPosition.abs())} ر.ي';
  }
  return 'الحساب متوازن';
}

class EmployeeBalanceProjection {
  const EmployeeBalanceProjection({
    required this.beforeNet,
    required this.afterNet,
    required this.afterOutstanding,
  });

  final double beforeNet;
  final double afterNet;
  final double afterOutstanding;

  /// التغيّر في مركز الموظف: موجب = يزيد لصالح الموظف، سالب = يزيد ما عليه.
  double get delta => afterNet - beforeNet;
}

/// معاينة أثر حركة مالية (سلفة/خصم/راتب/دفعة) على مركز الموظف قبل حفظها.
/// [removeType]/[removeAmount] لتعديل حركة قائمة (إزالة أثرها القديم)،
/// و[addType]/[addAmount] لإضافة أثر الحركة الجديدة أو المعدّلة.
EmployeeBalanceProjection projectEmployeeBalance(
  EmployeeAccount emp, {
  String? addType,
  double addAmount = 0,
  String? removeType,
  double removeAmount = 0,
}) {
  var advances = emp.advances;
  var deductions = emp.deductions;
  var paid = emp.paid;
  var salary = emp.salary;
  void apply(String type, double amount) {
    if (amount == 0 || type.trim().isEmpty) return;
    switch (type) {
      case 'advance':
        advances += amount;
        break;
      case 'deduction':
        deductions += amount;
        break;
      case 'paid':
        paid += amount;
        break;
      case 'salary':
        salary += amount;
        break;
      default:
        break;
    }
  }

  if (removeType != null && removeAmount != 0) {
    apply(removeType, -removeAmount);
  }
  if (addType != null && addAmount != 0) {
    apply(addType, addAmount);
  }
  final outstanding = advances - (deductions + paid + salary);
  final net = emp.commissionsPending - outstanding;
  return EmployeeBalanceProjection(
    beforeNet: emp.netPosition,
    afterNet: net,
    afterOutstanding: outstanding,
  );
}

// ───────────────────────── auto order commissions (النسب) ─────────────────────────

const double kDefaultCatManagerRate = 5;
const double kDefaultDeliveryManagerRate = 10;

/// قراءة نسبة/مبلغ العمولة من إعدادات التطبيق مع القيمة الاحتياطية.
double resolveCommissionRate({
  required Map<String, dynamic> settings,
  required Map<String, dynamic> legacyRates,
  required String key,
  required double fallback,
}) {
  final cr = asMap(settings['commission_rates']);
  final fromSettings = asDouble(cr[key]);
  if (fromSettings > 0) return fromSettings;
  final legacy = asDouble(legacyRates[key]);
  if (legacy > 0) return legacy;
  return fallback;
}

/// عائلة مفتاح القسم — نفس منطق catAliases في قواعد Firestore والويب.
String categoryFamily(String raw) {
  final c = raw.trim().toLowerCase();
  switch (c) {
    case 'kids_sports':
    case 'kids':
    case 'sports':
    case 'games':
    case 'toys':
    case 'kids_toys':
      return 'kids_sports';
    case 'home':
    case 'tools':
    case 'furniture':
      return 'home';
    case 'clothing':
    case 'clothes':
      return 'clothing';
    case 'shoes_bags':
    case 'shoes':
      return 'shoes_bags';
    case 'beauty':
    case 'perfume':
    case 'perfumes':
    case 'cosmetics':
    case 'makeup':
      return 'beauty';
    case 'supermarket':
    case 'food':
    case 'groceries':
    case 'school':
      return 'supermarket';
    case 'home_projects':
    case 'home_project':
    case 'home_business':
    case 'homemade':
      return 'home_projects';
    case 'jewelry_accessories':
    case 'jewelry':
    case 'jewellery':
      return 'jewelry_accessories';
    default:
      return c.isEmpty ? 'other' : c;
  }
}

String categoryCommissionLabel(String raw) {
  final key = raw.trim();
  if (key.isEmpty) return '';
  if (kCatNames.containsKey(key)) return kCatNames[key]!;
  final fam = categoryFamily(key);
  if (kCatNames.containsKey(fam)) return kCatNames[fam]!;
  return key == 'other' ? 'أخرى' : key;
}

/// مسودة عمولة متوقعة لطلب مؤهل (تُنشأ بمستند حتمي المعرّف لمنع التكرار).
class CommissionDraft {
  const CommissionDraft({
    required this.docId,
    required this.orderId,
    required this.orderNumber,
    required this.orderTotal,
    required this.employeeId,
    required this.employeeName,
    required this.employeeRole,
    required this.type,
    required this.amount,
    required this.baseAmount,
    required this.rate,
    this.category = '',
    this.receiptId = '',
    this.deliveredAt,
  });

  final String docId;
  final String orderId;
  final String orderNumber;
  final double orderTotal;
  final String employeeId;
  final String employeeName;
  final String employeeRole;
  final String type; // category | delivery
  final double amount;
  final double baseAmount;
  final double rate;
  final String category;
  final String receiptId;
  final DateTime? deliveredAt;

  String get orderRef =>
      orderNumber.isNotEmpty ? orderNumber : last6(orderId).toUpperCase();

  String get title {
    if (type == 'delivery' || employeeRole == 'delivery_mgr') {
      return 'نسبة توصيل';
    }
    if (employeeRole == 'cat_manager') {
      final lbl = categoryCommissionLabel(category);
      return lbl.isNotEmpty ? 'نسبة قسم ($lbl)' : 'نسبة إدارة قسم';
    }
    return 'نسبة';
  }
}

/// الطلب مؤهل للنسب فور التسليم/الاكتمال (بدون انتظار 3 أيام)، ما لم يكن
/// ملغى/مسترداً/مرتجعاً أو عليه استرداد.
bool isCommissionEligibleOrder(OrderRecord o) {
  const done = {'delivered', 'completed'};
  const excluded = {
    'cancelled',
    'canceled',
    'refunded',
    'returned',
    'returned_to_merchant',
    'refund_pending',
    'return_pending',
    'payment_rejected',
    'problem',
  };
  final st = o.status.trim().toLowerCase();
  final fs = asString(o.data['fulfillmentStage']).trim().toLowerCase();
  final ws = asString(o.data['workflowStatus']).trim().toLowerCase();
  if (excluded.contains(st) ||
      excluded.contains(fs) ||
      excluded.contains(ws)) {
    return false;
  }
  if (o.data['refunded'] == true) return false;
  final rs = asString(o.data['refundStatus']).trim().toLowerCase();
  if (rs == 'refunded' || rs == 'completed') return false;
  return done.contains(st) || done.contains(fs) || done.contains(ws);
}

/// قيمة عناصر الطلب لكل قسم: من categories[cat].items ثم total/amount،
/// وإلا تجميع items الخام حسب raw['category'].
Map<String, double> orderCategoryAmounts(OrderRecord o) {
  final out = <String, double>{};
  final cats = o.categories;
  for (final e in cats.entries) {
    final key = e.key.toString().trim();
    if (key.isEmpty) continue;
    final data = asMap(e.value);
    var sum = 0.0;
    for (final raw in asList(data['items'])) {
      if (raw is Map) {
        final it = OrderItem(asMap(raw));
        sum += it.price * it.qty;
      }
    }
    if (sum <= 0) {
      sum = firstNonZero([data['total'], data['amount'], data['subtotal']]);
    }
    if (sum > 0) out[key] = (out[key] ?? 0) + sum;
  }
  if (out.isEmpty) {
    final orderCat = asString(
      o.data['category'] ?? o.data['cat'] ?? o.data['categoryKey'],
    ).trim();
    for (final it in o.rawItems) {
      final rawCatVal = it.raw['category'] ?? it.raw['cat'];
      var rawCat = rawCatVal is Map
          ? asString(asMap(rawCatVal)['key'] ?? asMap(rawCatVal)['name']).trim()
          : asString(rawCatVal).trim();
      if (rawCat.isEmpty) rawCat = orderCat;
      final amt = it.price * it.qty;
      if (rawCat.isEmpty || amt <= 0) continue;
      out[rawCat] = (out[rawCat] ?? 0) + amt;
    }
  }
  return out;
}

class _CatAccum {
  _CatAccum(this.employeeId, this.employeeName);

  final String employeeId;
  final String employeeName;
  double base = 0;
  final List<String> categories = [];
}

/// النسب المتوقعة لكل الطلبات المؤهلة:
/// - مدير كل قسم (cat_manager): نسبة [catManagerRate]% من قيمة عناصر قسمه.
/// - مندوب التوصيل (delivery_mgr): مبلغ ثابت [deliveryManagerRate] لكل طلب.
List<CommissionDraft> expectedOrderCommissions({
  required List<OrderRecord> orders,
  required List<UserRecord> users,
  List<ReceiptRecord> receipts = const [],
  double catManagerRate = kDefaultCatManagerRate,
  double deliveryManagerRate = kDefaultDeliveryManagerRate,
}) {
  final out = <CommissionDraft>[];
  final catManagers = users
      .where((u) =>
          u.role.trim() == 'cat_manager' &&
          u.assignedCategory.trim().isNotEmpty &&
          u.data['active'] != false)
      .toList()
    ..sort((a, b) => a.id.compareTo(b.id));
  final deliveryManagers = users
      .where(
          (u) => u.role.trim() == 'delivery_mgr' && u.data['active'] != false)
      .toList()
    ..sort((a, b) => a.id.compareTo(b.id));

  final receiptsByOrder = <String, List<ReceiptRecord>>{};
  for (final r in receipts) {
    final oid = r.orderId.trim();
    if (oid.isEmpty) continue;
    (receiptsByOrder[oid] ??= []).add(r);
  }
  for (final list in receiptsByOrder.values) {
    list.sort((a, b) => (b.sentAt?.millisecondsSinceEpoch ?? 0)
        .compareTo(a.sentAt?.millisecondsSinceEpoch ?? 0));
  }

  String nameOf(UserRecord? u, String fallback) {
    if (u == null) return fallback;
    final n = u.name.trim();
    if (n.isNotEmpty) return n;
    if (u.email.isNotEmpty) return u.email;
    if (u.phone.isNotEmpty) return u.phone;
    return fallback;
  }

  for (final o in orders) {
    if (!isCommissionEligibleOrder(o)) continue;
    final orderNumber =
        asString(o.data['orderNumber'] ?? o.data['shortId']).trim();
    final deliveredAt = firstDate([
      o.data['deliveredAt'],
      o.data['completedAt'],
      o.data['fulfilledAt'],
      o.data['updatedAt'],
      o.data['createdAt'],
    ]);
    final orderReceipts = receiptsByOrder[o.id] ?? const <ReceiptRecord>[];

    // ── مدراء الأقسام (نسبة من قيمة عناصر القسم) ──
    if (catManagerRate > 0) {
      final catAmounts = orderCategoryAmounts(o);
      final perManager = <String, _CatAccum>{};
      for (final entry in catAmounts.entries) {
        final cat = entry.key;
        final amt = entry.value;
        if (amt < 1) continue;
        final fam = categoryFamily(cat);
        UserRecord? mgr;
        for (final u in catManagers) {
          if (u.assignedCategory.trim().toLowerCase() ==
              cat.trim().toLowerCase()) {
            mgr = u;
            break;
          }
        }
        if (mgr == null) {
          for (final u in catManagers) {
            if (categoryFamily(u.assignedCategory) == fam) {
              mgr = u;
              break;
            }
          }
        }
        if (mgr == null) continue;
        final manager = mgr;
        final acc = perManager.putIfAbsent(
          manager.id,
          () => _CatAccum(manager.id, nameOf(manager, 'مدير قسم')),
        );
        acc.base += amt;
        if (!acc.categories.contains(cat)) acc.categories.add(cat);
      }
      for (final acc in perManager.values) {
        final amount = (acc.base * catManagerRate / 100).roundToDouble();
        if (amount < 1) continue;
        out.add(CommissionDraft(
          docId: '${o.id}_cat_${acc.employeeId}',
          orderId: o.id,
          orderNumber: orderNumber,
          orderTotal: o.total,
          employeeId: acc.employeeId,
          employeeName: acc.employeeName,
          employeeRole: 'cat_manager',
          type: 'category',
          amount: amount,
          baseAmount: acc.base,
          rate: catManagerRate,
          category: acc.categories.join(' + '),
          deliveredAt: deliveredAt,
        ));
      }
    }

    // ── مندوب التوصيل (مبلغ ثابت لكل طلب) ──
    if (deliveryManagerRate > 0) {
      var mgrId = asString(o.data['deliveryMgrId']).trim();
      var mgrName = asString(o.data['deliveryMgrName']).trim();
      if (mgrId.isEmpty) {
        final info = asMap(o.data['deliveryInfo']);
        mgrId = asString(info['assignedBy'] ?? info['deliveryMgrId']).trim();
        if (mgrName.isEmpty) {
          mgrName = asString(
            info['assignedByName'] ??
                info['deliveryMgrName'] ??
                info['driverName'] ??
                info['courierName'],
          ).trim();
        }
      }
      if (mgrId.isEmpty) {
        for (final r in orderReceipts) {
          final rid = r.deliveryMgrId.trim();
          if (rid.isEmpty) continue;
          mgrId = rid;
          if (mgrName.isEmpty) mgrName = r.deliveryMgrName.trim();
          break;
        }
      }
      if (mgrId.isEmpty && deliveryManagers.length == 1) {
        mgrId = deliveryManagers.first.id;
        mgrName = nameOf(deliveryManagers.first, 'مندوب');
      }
      if (mgrId.isNotEmpty) {
        UserRecord? mgr;
        for (final u in users) {
          if (u.id == mgrId) {
            mgr = u;
            break;
          }
        }
        if (mgr != null) {
          mgrName = nameOf(mgr, mgrName);
        }
        if (mgrName.isEmpty) {
          for (final r in orderReceipts) {
            if (r.deliveryMgrId.trim() == mgrId &&
                r.deliveryMgrName.trim().isNotEmpty) {
              mgrName = r.deliveryMgrName.trim();
              break;
            }
          }
        }
        if (mgrName.isEmpty) mgrName = 'مندوب';
        var receiptId = asString(o.data['receiptId']).trim();
        if (receiptId.isEmpty) {
          for (final r in orderReceipts) {
            if (r.deliveryMgrId.trim() == mgrId) {
              receiptId = r.id;
              break;
            }
          }
        }
        final info = asMap(o.data['deliveryInfo']);
        final baseAmount = firstNonZero([
          info['deliveryFee'],
          o.data['deliveryFee'],
          o.data['shipping'],
        ]);
        out.add(CommissionDraft(
          docId: '${o.id}_del_$mgrId',
          orderId: o.id,
          orderNumber: orderNumber,
          orderTotal: o.total,
          employeeId: mgrId,
          employeeName: mgrName,
          employeeRole: 'delivery_mgr',
          type: 'delivery',
          amount: deliveryManagerRate,
          baseAmount: baseAmount,
          rate: 0,
          receiptId: receiptId,
          deliveredAt: deliveredAt,
        ));
      }
    }
  }
  return out;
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
    final n = b.netPosition.abs().compareTo(a.netPosition.abs());
    if (n != 0) return n;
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
