import 'package:cloud_firestore/cloud_firestore.dart';

// ───────────────────────── helpers ─────────────────────────

String asString(dynamic v) {
  if (v == null) return '';
  if (v is String) return v;
  return v.toString();
}

double asDouble(dynamic v) {
  if (v is num) return v.toDouble();
  if (v is String) return double.tryParse(v.trim()) ?? 0;
  return 0;
}

int asInt(dynamic v) => asDouble(v).round();

double firstNonZero(List<dynamic> values) {
  for (final v in values) {
    final d = asDouble(v);
    if (d != 0) return d;
  }
  return 0;
}

Map<String, dynamic> asMap(dynamic v) {
  if (v is Map) {
    return v.map((k, val) => MapEntry(k.toString(), val));
  }
  return const <String, dynamic>{};
}

List<dynamic> asList(dynamic v) => v is List ? v : const <dynamic>[];

DateTime? asDate(dynamic v) {
  if (v == null) return null;
  if (v is Timestamp) return v.toDate();
  if (v is DateTime) return v;
  if (v is int) return DateTime.fromMillisecondsSinceEpoch(v);
  if (v is String) return DateTime.tryParse(v);
  if (v is Map) {
    final sec = v['seconds'];
    if (sec is num) {
      final nanos = v['nanoseconds'];
      final extraMs = nanos is num ? (nanos / 1000000).round() : 0;
      return DateTime.fromMillisecondsSinceEpoch(sec.toInt() * 1000 + extraMs);
    }
  }
  return null;
}

DateTime? firstDate(List<dynamic> values) {
  for (final v in values) {
    final d = asDate(v);
    if (d != null) return d;
  }
  return null;
}

String normName(dynamic v) {
  if (v == null) return '';
  if (v is String) return v;
  if (v is Map) {
    for (final key in const ['name', 'ar', 'title']) {
      final x = v[key];
      if (x != null && x.toString().trim().isNotEmpty) return x.toString();
    }
    return '';
  }
  return v.toString();
}

/// مستند الزائر المجهول (بدون بريد أو جوال ودوره عميل) لا يُحتسب ضمن العملاء.
bool isGuestUserDoc(Map<String, dynamic> data) {
  final hasContact = asString(data['email']).trim().isNotEmpty ||
      asString(data['phone']).trim().isNotEmpty;
  if (hasContact) return false;
  final role = asString(data['role']).trim().isEmpty
      ? 'customer'
      : asString(data['role']).trim();
  if (role != 'customer') return false;
  return true;
}

// ───────────────────────── catalog ─────────────────────────

/// أسماء الأقسام كما في dashboard.html.
const Map<String, String> kCatNames = {
  'electronics': 'إلكترونيات والهواتف',
  'fashion': 'الأزياء والموضة',
  'clothing': 'الملابس والإكسسوارات',
  'shoes_bags': 'أحذية والشنط',
  'beauty': 'جمال وعطور',
  'kids_sports': 'أطفال ورياضية',
  'home': 'منزل وأثاث',
  'jewelry_accessories': 'مجوهرات وإكسسوارات',
  'supermarket': 'السوبر ماركت',
  'home_projects': 'المشاريع المنزلية',
  'restaurants': 'المطاعم',
  'fast_food': 'الوجبات السريعة',
  'cafes': 'المقاهي',
  'supermarkets': 'السوبر ماركت (شيزن فود)',
  'pharmacies': 'الصيدليات',
  'bakeries': 'المخابز',
  'kids': 'أطفال',
  'sports': 'رياضية',
  'tools': 'أدوات',
  'other': 'أخرى',
};

/// خيارات نموذج الموظف (نفس خيارات dashboard.html).
const List<String> kCatFormOptions = [
  'electronics',
  'fashion',
  'clothing',
  'shoes_bags',
  'beauty',
  'kids_sports',
  'home',
  'jewelry_accessories',
  'supermarket',
  'home_projects',
];

const Map<String, String> kEmployeeRoleLabels = {
  'super_admin': '👑 سوبر أدمن',
  'cat_manager': '🏷️ مدير قسم',
  'delivery_mgr': '🚚 مندوب توصيل',
  'accountant': '💼 محاسب',
  'bookings_mgr': '📅 مدير حجوزات',
};

const Map<String, String> kTeamRoleLabels = {
  'super_admin': '👑 الإدارة العامة',
  'cat_manager': '🏷️ مدراء الأقسام',
  'delivery_mgr': '🚚 مندوب التوصيل',
  'accountant': '💼 المحاسب',
  'bookings_mgr': '📅 مدير الحجوزات',
  'customer': '👥 العملاء',
};

const List<String> kTeamRoleOrder = [
  'super_admin',
  'cat_manager',
  'delivery_mgr',
  'accountant',
  'bookings_mgr',
  'customer',
];

String roleDisplayName(String role) {
  switch (role) {
    case 'super_admin':
    case 'superadmin':
      return 'المدير العام';
    case 'cat_manager':
      return 'مدير قسم';
    case 'delivery_mgr':
      return 'مندوب توصيل';
    case 'accountant':
      return 'محاسب';
    case 'bookings_mgr':
      return 'مدير حجوزات';
    case 'customer':
      return 'عميل';
    default:
      return role.isEmpty ? 'مستخدم' : role;
  }
}

// ───────────────────────── order ─────────────────────────

class OrderItem {
  OrderItem(this.raw);

  final Map<String, dynamic> raw;

  String get name => asString(raw['name']);

  int get qty {
    final q = raw['qty'] ?? raw['quantity'];
    final n = asInt(q);
    return n <= 0 ? 1 : n;
  }

  double get price => asDouble(raw['price']);

  String get img => asString(raw['img'] ?? raw['image'] ?? '');

  String get productId => asString(raw['productId'] ?? raw['id'] ?? '');

  String get supplierId => asString(raw['supplierId'] ?? raw['supplier'] ?? '');

  String get supplierName => asString(raw['supplierName'] ?? '');

  String get supplierPhone => asString(raw['supplierPhone'] ?? '');

  double get costPrice =>
      firstNonZero([raw['costPrice'], raw['cost'], raw['purchasePrice']]);

  double get subtotal => price * qty;
}

class OrderRecord {
  OrderRecord({required this.id, required this.data});

  final String id;
  final Map<String, dynamic> data;

  String get customerName {
    final a = asString(data['customerName']).trim();
    if (a.isNotEmpty) return a;
    final b = asString(data['name']).trim();
    if (b.isNotEmpty) return b;
    final c = asString(data['customer']).trim();
    return c;
  }

  String get customerTitle => customerName.isEmpty ? 'عميل' : customerName;

  String get phone {
    final a = asString(data['phone']).trim();
    if (a.isNotEmpty) return a;
    return asString(data['customerPhone']).trim();
  }

  String get address {
    final a = asString(data['address']).trim();
    if (a.isNotEmpty) return a;
    return asString(data['pickup']).trim();
  }

  String get status => asString(data['status']).trim().toLowerCase();

  double get total => asDouble(data['total']);

  DateTime? get createdAt => asDate(data['createdAt']);

  Map<String, dynamic> get payment => asMap(data['payment']);

  String get paymentStatus => asString(payment['status']);

  String get workflowStatus => asString(data['workflowStatus']);

  String get fulfillmentStage => asString(data['fulfillmentStage']);

  String get customerId {
    final a = asString(data['customerId']).trim();
    if (a.isNotEmpty) return a;
    return asString(data['userId']).trim();
  }

  Map<String, dynamic> get categories => asMap(data['categories']);

  bool get hasCategoriesMap => data['categories'] is Map;

  String get receiptUrl {
    final fromPayment = asString(payment['receiptUrl']).trim();
    if (fromPayment.isNotEmpty) return fromPayment;
    final a = asString(data['receiptUrl']).trim();
    if (a.isNotEmpty) return a;
    return asString(data['sanadUrl']).trim();
  }

  bool get isCod {
    final pm = payment['method'];
    final ps = payment['status'];
    return asString(pm).toLowerCase() == 'cod' ||
        asString(ps).toLowerCase() == 'cod' ||
        asString(data['paymentMethod']).toLowerCase() == 'cod';
  }

  bool get paymentPending =>
      paymentStatus == 'pending' || workflowStatus == 'awaiting_verification';

  bool get isVerifiedPayment =>
      workflowStatus == 'awaiting_categories' ||
      workflowStatus == 'payment_confirmed' ||
      paymentStatus == 'verified';

  String get paymentLabel {
    final a = asString(payment['bankName']).trim();
    if (a.isNotEmpty) return a;
    final b = asString(payment['method']).trim();
    if (b.isNotEmpty) return b;
    final c = asString(data['paymentMethod']).trim();
    if (c.isNotEmpty) return c;
    final p = data['payment'];
    if (p is String && p.trim().isNotEmpty) return p.trim();
    final d = asString(data['payMethod']).trim();
    if (d.isNotEmpty) return d;
    return '';
  }

  List<OrderItem> get rawItems => asList(data['items'])
      .whereType<Map>()
      .map((e) => OrderItem(asMap(e)))
      .toList();

  /// عناصر الأقسام أولاً ثم items (نفس منطق صفحة تأكيد الدفع).
  List<OrderItem> get allItems {
    final out = <OrderItem>[];
    final cats = categories;
    for (final cat in cats.keys) {
      final catData = asMap(cats[cat]);
      for (final it in asList(catData['items'])) {
        if (it is Map) out.add(OrderItem(asMap(it)));
      }
    }
    if (out.isEmpty) {
      for (final it in asList(data['items'])) {
        if (it is Map) out.add(OrderItem(asMap(it)));
      }
    }
    return out;
  }

  List<OrderItem> get detailItems {
    final raw = rawItems;
    return raw.isNotEmpty ? raw : allItems;
  }

  String get stageKey {
    if (kStageInfo.containsKey(fulfillmentStage)) return fulfillmentStage;
    final ws = workflowStatus;
    const wsMap = {
      'awaiting_verification': 'pending_payment',
      'awaiting_categories': 'checking_availability',
      'ready_to_send': 'ready_for_pickup',
      'sent_to_customer': 'on_the_way',
      'delivered': 'delivered',
      'completed': 'completed',
      'payment_rejected': 'payment_rejected',
    };
    if (wsMap.containsKey(ws)) return wsMap[ws]!;
    const sMap = {
      'pending': 'pending_payment',
      'shipped': 'on_the_way',
      'completed': 'completed',
      'cancelled': 'cancelled',
    };
    return sMap[status] ?? 'pending_payment';
  }

  StageInfo get stageInfo =>
      kStageInfo[stageKey] ?? kStageInfo['pending_payment']!;
}

class StageInfo {
  const StageInfo({required this.label, required this.tone});
  final String label;
  final String tone;
}

/// نفس STAGE_INFO في dashboard.html (+ مراحل محرك التنفيذ الكاملة).
const Map<String, StageInfo> kStageInfo = {
  'pending_payment': StageInfo(label: '⏳ دفع معلق', tone: 'amber'),
  'payment_confirmed': StageInfo(label: '✅ دفع مؤكد', tone: 'blue'),
  'checking_availability': StageInfo(label: '🔍 قيد التوفر', tone: 'blue'),
  'awaiting_customer_decision':
      StageInfo(label: '⏳ بانتظار قرار العميل', tone: 'amber'),
  'confirmed': StageInfo(label: '🏷️ مؤكد', tone: 'blue'),
  'preparing': StageInfo(label: '📦 قيد التجهيز', tone: 'blue'),
  'ready_for_pickup': StageInfo(label: '🚚 جاهز للاستلام', tone: 'blue'),
  'assigned_to_courier': StageInfo(label: '🛵 مُسند للمندوب', tone: 'blue'),
  'partially_picked_up': StageInfo(label: '📦 استلام جزئي', tone: 'amber'),
  'picked_up': StageInfo(label: '📥 مستلم', tone: 'blue'),
  'on_the_way': StageInfo(label: '🛣️ في الطريق', tone: 'blue'),
  'delivered': StageInfo(label: '✅ مسلّم', tone: 'green'),
  'completed': StageInfo(label: '🏁 مكتمل', tone: 'green'),
  'cancelled': StageInfo(label: '❌ ملغى', tone: 'red'),
  'payment_rejected': StageInfo(label: '❌ دفع مرفوض', tone: 'red'),
  'problem': StageInfo(label: '⚠️ مشكلة', tone: 'red'),
  'refund_pending': StageInfo(label: '💸 استرداد', tone: 'red'),
  'refunded': StageInfo(label: '💸 مسترد', tone: 'red'),
  'return_pending': StageInfo(label: '↩️ إرجاع', tone: 'red'),
};

/// شريحة/شارة حالة الطلب في القوائم.
String orderStatusLabel(String status) {
  switch (status) {
    case 'completed':
      return 'مكتمل';
    case 'cancelled':
      return 'ملغى';
    case 'shipped':
      return 'مشحون';
    case 'delivered':
      return 'مسلّم';
    case 'payment_verified':
      return 'دفع مؤكد';
    case 'approved':
      return 'مقبول';
    case 'refunded':
      return 'مسترد';
    default:
      return 'معلق';
  }
}

String orderStatusTone(String status) {
  switch (status) {
    case 'completed':
    case 'delivered':
    case 'approved':
      return 'green';
    case 'cancelled':
    case 'refunded':
      return 'red';
    case 'shipped':
    case 'payment_verified':
      return 'blue';
    default:
      return 'amber';
  }
}

// ───────────────────────── product ─────────────────────────

class ProductRecord {
  ProductRecord({required this.id, required this.data});

  final String id;
  final Map<String, dynamic> data;

  String get name => asString(data['name']);

  String get status => asString(data['status']).trim();

  double get price => firstNonZero([data['price'], data['basePrice']]);

  double get costPrice => firstNonZero([data['costPrice'], data['cost']]);

  String get category => asString(data['category']);

  String get brand => normName(data['brand']);

  String get supplierId => asString(data['supplierId'] ?? data['supplier']);

  String get supplierName {
    final a = asString(data['supplierName']).trim();
    if (a.isNotEmpty) return a;
    return normName(data['supplier']);
  }

  String get supplierPhone => asString(data['supplierPhone']);

  String get managerName {
    final sb = data['submittedBy'];
    if (sb is Map) {
      final n = asString(sb['name']).trim();
      if (n.isNotEmpty) return n;
    } else if (sb is String && sb.trim().isNotEmpty) {
      return sb.trim();
    }
    final cn = asString(data['createdByName']).trim();
    return cn.isNotEmpty ? cn : '—';
  }

  List<String> get images {
    final out = <String>[];
    final imgs = asList(data['imgs']);
    for (final x in imgs) {
      final s = asString(x).trim();
      if (s.isNotEmpty) out.add(s);
    }
    if (out.isEmpty) {
      final img = asString(data['img']).trim();
      if (img.isNotEmpty) out.add(img);
    }
    if (out.isEmpty) {
      final main = asString(data['image']).trim();
      if (main.isNotEmpty) out.add(main);
    }
    return out;
  }

  String get mainImage => images.isEmpty ? '' : images.first;

  DateTime? get createdAt => asDate(data['createdAt']);

  double get profit => price - costPrice;

  int get marginPercent => price > 0 ? ((profit / price) * 100).round() : 0;
}

// ───────────────────────── user ─────────────────────────

class UserRecord {
  UserRecord({required this.id, required this.data});

  final String id;
  final Map<String, dynamic> data;

  String get name => asString(data['name'] ?? data['displayName']).trim();

  String get email => asString(data['email']).trim();

  String get phone => asString(data['phone']).trim();

  String get role {
    final r = asString(data['role']).trim();
    return r.isEmpty ? 'customer' : r;
  }

  String get assignedCategory => asString(data['assignedCategory']).trim();

  DateTime? get createdAt => asDate(data['createdAt']);

  String get displayName {
    if (name.isNotEmpty) return name;
    if (email.isNotEmpty) return email;
    return '—';
  }

  bool get isSuper =>
      role == 'super_admin' || role == 'superadmin';
}

// ───────────────────────── booking / transaction / payment ─────────────────────────

class BookingRecord {
  BookingRecord({required this.id, required this.data});

  final String id;
  final Map<String, dynamic> data;

  String get status => asString(data['status']).trim().toLowerCase();

  double get total => firstNonZero([
        data['total'],
        data['amount'],
        data['price'],
        data['paidAmount'],
      ]);

  DateTime? get createdAt => firstDate([data['createdAt'], data['bookedAt']]);

  String get type => asString(data['type']).trim().isEmpty ? 'booking' : asString(data['type']).trim();

  String get typeName => switch (type) {
        'flight' => 'طيران',
        'bus' => 'باص',
        'hotel' => 'فندق',
        'hajj' => 'حج وعمرة',
        _ => 'حجز',
      };

  String get typeIcon => switch (type) {
        'flight' => '✈️',
        'bus' => '🚌',
        'hotel' => '🏨',
        'hajj' => '🕋',
        _ => '📋',
      };

  String get userId => asString(data['userId'] ?? data['customerId']).trim();

  String get userName {
    final a = asString(data['userName']).trim();
    if (a.isNotEmpty) return a;
    final d = asMap(data['data']);
    final n = asString(d['name']).trim();
    return n.isNotEmpty ? n : 'عميل';
  }

  String get userPhone {
    final a = asString(data['userPhone'] ?? data['phone']).trim();
    if (a.isNotEmpty) return a;
    return asString(asMap(data['data'])['phone']).trim();
  }

  String get userEmail => asString(data['userEmail']).trim();

  Map<String, dynamic> get tripData => asMap(data['data']);

  double get estimatedPrice => asDouble(data['estimatedPrice'] ?? data['finalPrice']);

  String get currency {
    final c = asString(data['currency']).trim().toUpperCase();
    return c.isEmpty ? 'YER' : c;
  }

  Map<String, dynamic> get quote => asMap(data['priceQuote']);

  String get quoteStatus => asString(quote['status']).trim();

  double get quoteAmount => asDouble(quote['amount']);

  String get quoteNote => asString(quote['note']).trim();

  String get paymentProof {
    final p = data['paymentProof'];
    if (p is String) return p.trim();
    return '';
  }

  String get ticketUrl => asString(data['ticketUrl']).trim();

  bool get paymentVerified => data['paymentVerified'] == true;

  String get cancelReason => asString(data['cancelReason'] ?? quote['rejectReason']).trim();

  int get stage {
    if (status == 'completed') return 7;
    if (ticketUrl.isNotEmpty) return 6;
    if (paymentVerified || status == 'confirmed') return 5;
    if (paymentProof.isNotEmpty) return 4;
    if (quoteStatus == 'accepted' || status == 'price_approved') return 3;
    if (quoteStatus == 'quoted' || status == 'price_quoted') return 2;
    return 1;
  }

  String get statusLabel {
    if (status == 'cancelled') return '❌ ملغى';
    switch (stage) {
      case 1:
        return '🆕 طلب جديد';
      case 2:
        return '💰 بانتظار موافقة العميل';
      case 3:
        return '✅ وافق على السعر';
      case 4:
        return '📎 سند بانتظار المراجعة';
      case 5:
        return '✅ دفع مؤكد';
      case 6:
        return '🎫 تذكرة جاهزة';
      case 7:
        return '🏁 مكتمل';
      default:
        return '—';
    }
  }

  String get statusTone {
    if (status == 'cancelled') return 'red';
    if (stage >= 5) return 'green';
    if (stage == 4) return 'amber';
    if (stage >= 2) return 'blue';
    return 'amber';
  }

  List<MapEntry<String, String>> get detailRows {
    final out = <MapEntry<String, String>>[];
    const keys = <String, String>{
      'from': 'من',
      'to': 'إلى',
      'date': 'التاريخ',
      'checkin': 'تاريخ الوصول',
      'checkout': 'تاريخ المغادرة',
      'passengers': 'المسافرون',
      'pax': 'المسافرون',
      'class': 'الدرجة',
      'airline': 'الخطوط',
      'hotel': 'الفندق / الباقة',
      'package': 'الباقة',
      'rooms': 'الغرف',
      'type': 'النوع',
      'hajjType': 'نوع النسك',
      'name': 'الاسم',
      'passport': 'رقم الجواز',
      'notes': 'ملاحظات',
    };
    final d = tripData;
    for (final e in keys.entries) {
      final v = d[e.key];
      final s = asString(v).trim();
      if (s.isNotEmpty) out.add(MapEntry(e.value, s));
    }
    for (final e in d.entries) {
      if (keys.containsKey(e.key)) continue;
      final s = asString(e.value).trim();
      if (s.isEmpty || s == '[object Object]') continue;
      out.add(MapEntry(e.key, s));
    }
    return out;
  }

  List<Map<String, dynamic>> get chat {
    final raw = data['chat'];
    if (raw is! List) return const [];
    final out = <Map<String, dynamic>>[];
    for (final x in raw) {
      if (x is Map) out.add(Map<String, dynamic>.from(x));
    }
    return out;
  }
}

class PointsRequestRecord {
  PointsRequestRecord({required this.id, required this.data});

  final String id;
  final Map<String, dynamic> data;

  String get userId => asString(data['userId']).trim();
  String get userName {
    final n = asString(data['userName']).trim();
    if (n.isNotEmpty) return n;
    final e = asString(data['userEmail']).trim();
    return e.isNotEmpty ? e : 'عميل';
  }
  String get userEmail => asString(data['userEmail']).trim();
  int get points => asDouble(data['points']).round();
  double get price => asDouble(data['price']);
  double get priceSar => asDouble(data['priceSAR']);
  String get receiptUrl => asString(data['receiptUrl']).trim();
  String get notes => asString(data['notes']).trim();
  String get status => asString(data['status']).trim().isEmpty ? 'pending' : asString(data['status']).trim();
  String get rejectReason => asString(data['rejectionReason'] ?? data['rejectReason']).trim();
  DateTime? get createdAt => asDate(data['createdAt']);

  bool get isPending => status.toLowerCase() == 'pending';
  bool get isRejected {
    final s = status.toLowerCase();
    return s.contains('reject') || s.contains('رفض') || s.contains('ملغ');
  }
  bool get isApproved => !isPending && !isRejected;

  String get statusLabel {
    if (isPending) return '⏳ قيد المراجعة';
    if (isRejected) return '❌ مرفوض';
    return '✅ معتمد';
  }

  String get statusTone {
    if (isPending) return 'amber';
    if (isRejected) return 'red';
    return 'green';
  }
}

class CouponRecord {
  CouponRecord({required this.id, required this.data});

  final String id;
  final Map<String, dynamic> data;

  String get code => asString(data['code']).trim().isEmpty ? id : asString(data['code']).trim();
  String get type {
    final t = asString(data['type']).trim().toLowerCase();
    return t.isEmpty ? 'fixed' : t;
  }
  double get value => firstNonZero([data['value'], data['discount'], data['amount']]);
  String get ownerUid => asString(data['ownerUid']).trim();
  String get source => asString(data['source']).trim();
  bool get used => data['used'] == true;
  bool get active => data['active'] != false;
  DateTime? get createdAt => asDate(data['createdAt']);

  String get valueLabel {
    if (type == 'percent' || type == 'percentage') {
      return '${value.round()}%';
    }
    return '${value.round()} ر.ي';
  }
}

class TransactionRecord {
  TransactionRecord({required this.id, required this.data});

  final String id;
  final Map<String, dynamic> data;

  String get type => asString(data['type']).trim();

  String get status => asString(data['status']).trim();

  double get amount => asDouble(data['amount']);

  String get userId => asString(data['userId']);

  String get userName => asString(data['userName']);

  String get userRole => asString(data['userRole']);

  String get supplierId => asString(data['supplierId']);

  String get supplierName => asString(data['supplierName']);

  String get reason => asString(data['reason']);

  String get orderRef => asString(data['orderRef']);

  String get orderId => asString(data['orderId']);

  List<String> get orderIds =>
      asList(data['orderIds']).map(asString).where((s) => s.isNotEmpty).toList();

  DateTime? get createdAt => asDate(data['createdAt']);
}

class PaymentRecord {
  PaymentRecord({required this.id, required this.data});

  final String id;
  final Map<String, dynamic> data;

  String get status => asString(data['status']).trim();

  String get orderId => asString(data['orderId']);

  double get amount => asDouble(data['amount']);

  DateTime? get createdAt => asDate(data['createdAt']);
}

const Map<String, String> kTxTypeLabels = {
  'advance': 'تقدمة',
  'deduction': 'خصم',
  'paid': 'دفعة',
  'salary': 'راتب',
  'expense': 'مصروف',
  'income': 'إيراد',
  'supplier_due': 'دين مورد',
  'supplier_debt': 'دين مورد',
};

String txTypeLabel(String type) => kTxTypeLabels[type] ?? (type.isEmpty ? '—' : type);

String txTypeColorHex(String type) {
  switch (type) {
    case 'advance':
      return '#F59E0B';
    case 'deduction':
      return '#EF4444';
    case 'paid':
      return '#22C55E';
    case 'salary':
      return '#06B6D4';
    case 'expense':
      return '#EC4899';
    case 'income':
      return '#3B82F6';
    case 'supplier_due':
    case 'supplier_debt':
      return '#A78BFA';
    default:
      return '#FFFFFF';
  }
}

const Map<String, String> kTxStatusLabels = {
  'pending': 'معلق',
  'approved': 'معتمد',
  'rejected': 'مرفوض',
};

const Map<String, String> kBookingStatusLabels = {};

// ───────────────────────── Phase 2 helpers ─────────────────────────

/// نوع نشاط التاجر — نفس مفاتيح تطبيق العميل (merchant_models.dart).
class MerchantActivityOption {
  const MerchantActivityOption({
    required this.key,
    required this.label,
    required this.emoji,
    required this.category,
    required this.defaultSubcat,
  });

  final String key;
  final String label;
  final String emoji;
  final String category;
  final String defaultSubcat;
}

const List<MerchantActivityOption> kMerchantActivities = [
  MerchantActivityOption(key: 'perfume', label: 'العطور', emoji: '🌸', category: 'beauty', defaultSubcat: 'perfumes'),
  MerchantActivityOption(key: 'beauty', label: 'التجميل والعناية', emoji: '💄', category: 'beauty', defaultSubcat: 'makeup'),
  MerchantActivityOption(key: 'electronics', label: 'الإلكترونيات والهواتف', emoji: '📱', category: 'electronics', defaultSubcat: 'phones'),
  MerchantActivityOption(key: 'fashion', label: 'الأزياء والموضة', emoji: '👜', category: 'fashion', defaultSubcat: 'men_fashion'),
  MerchantActivityOption(key: 'clothing', label: 'الملابس والإكسسوارات', emoji: '👕', category: 'clothing', defaultSubcat: 'men_clothing'),
  MerchantActivityOption(key: 'shoes_bags', label: 'الأحذية والحقائب', emoji: '👟', category: 'shoes_bags', defaultSubcat: 'men_shoes'),
  MerchantActivityOption(key: 'kids_sports', label: 'الأطفال والرياضة', emoji: '🧸', category: 'kids_sports', defaultSubcat: 'kids_toys'),
  MerchantActivityOption(key: 'home', label: 'المنزل والأثاث', emoji: '🏠', category: 'home', defaultSubcat: 'home_tools'),
  MerchantActivityOption(key: 'jewelry_accessories', label: 'المجوهرات والإكسسوارات', emoji: '💍', category: 'jewelry_accessories', defaultSubcat: 'rings'),
  MerchantActivityOption(key: 'supermarket', label: 'السوبر ماركت', emoji: '🛒', category: 'supermarket', defaultSubcat: 'food'),
  MerchantActivityOption(key: 'home_projects', label: 'المشاريع المنزلية', emoji: '🏠', category: 'home_projects', defaultSubcat: 'homemade_food'),
];

MerchantActivityOption? merchantActivityByKey(String key) {
  final k = key.trim().toLowerCase();
  if (k.isEmpty) return null;
  for (final o in kMerchantActivities) {
    if (o.key == k) return o;
  }
  switch (k) {
    case 'beauty_cosmetics':
    case 'cosmetics':
      return merchantActivityByKey('beauty');
    case 'mobile':
    case 'phones':
      return merchantActivityByKey('electronics');
    case 'clothes':
      return merchantActivityByKey('clothing');
    case 'shoes':
      return merchantActivityByKey('shoes_bags');
    case 'kids':
    case 'sports':
      return merchantActivityByKey('kids_sports');
    case 'tools':
    case 'furniture':
      return merchantActivityByKey('home');
    case 'food':
    case 'groceries':
      return merchantActivityByKey('supermarket');
    case 'jewelry':
    case 'jewelry_accessories':
      return merchantActivityByKey('jewelry_accessories');
    case 'home_projects':
    case 'home_project':
    case 'home_business':
    case 'homemade':
      return merchantActivityByKey('home_projects');
    default:
      return null;
  }
}

class ExchangeRates {
  const ExchangeRates({this.sar = 135, this.usd = 505});
  final double sar;
  final double usd;
}

/// سعر المنتج بالريال اليمني كما يحسبه dashboard.html (__adminProductYER).
double adminProductYer(Map<String, dynamic> p, ExchangeRates rates) {
  final c = asString(p['currency'] ?? p['baseCurrency']).toUpperCase();
  String cur;
  if (c.contains('USD')) {
    cur = 'USD';
  } else if (c.contains('SAR')) {
    cur = 'SAR';
  } else if (c.contains('YER')) {
    cur = 'YER';
  } else {
    cur = p['priceYER'] != null ? 'YER' : 'SAR';
  }
  final raw = asDouble(p['basePrice'] != null ? p['basePrice'] : p['price']);
  if (cur == 'SAR') return raw * rates.sar;
  if (cur == 'USD') return raw * rates.usd;
  return asDouble(p['priceYER'] != null ? p['priceYER'] : raw);
}

String adminProductImg(Map<String, dynamic> p) {
  if (p['img'] is Map) {
    final u = asString(asMap(p['img'])['url']).trim();
    if (u.isNotEmpty) return u;
  }
  final img = asString(p['img']).trim();
  if (img.isNotEmpty) return img;
  final imgs = asList(p['images']);
  for (final x in imgs) {
    if (x is Map) {
      final u = asString(x['url'] ?? x['src'] ?? x['image']).trim();
      if (u.isNotEmpty) return u;
    } else {
      final u = asString(x).trim();
      if (u.isNotEmpty) return u;
    }
  }
  return asString(p['image']).trim();
}

class MerchantApplicationRecord {
  const MerchantApplicationRecord({
    required this.uid,
    this.storeName = '',
    this.ownerName = '',
    this.phone = '',
    this.email = '',
    this.city = '',
    this.address = '',
    this.activity = '',
    this.description = '',
    this.revision = 1,
    this.submittedAt,
    this.submittedAtMs = 0,
  });

  final String uid;
  final String storeName;
  final String ownerName;
  final String phone;
  final String email;
  final String city;
  final String address;
  final String activity;
  final String description;
  final int revision;
  final DateTime? submittedAt;
  final int submittedAtMs;

  bool get isNotEmpty => storeName.trim().isNotEmpty;

  MerchantActivityOption? get activityOption => merchantActivityByKey(activity);

  factory MerchantApplicationRecord.fromMap(String uid, Map<String, dynamic> map) {
    final submitted = asDate(map['submittedAt']);
    return MerchantApplicationRecord(
      uid: uid,
      storeName: asString(map['storeName'] ?? map['name']).trim(),
      ownerName: asString(map['ownerName'] ?? map['owner']).trim(),
      phone: asString(map['phone']).trim(),
      email: asString(map['email']).trim(),
      city: asString(map['city']).trim(),
      address: asString(map['address']).trim(),
      activity: asString(map['activity']).trim(),
      description: asString(map['description'] ?? map['desc']).trim(),
      revision: asInt(map['revision']) > 0 ? asInt(map['revision']) : 1,
      submittedAt: submitted,
      submittedAtMs: asInt(map['submittedAtMs']) > 0
          ? asInt(map['submittedAtMs'])
          : (submitted?.millisecondsSinceEpoch ?? 0),
    );
  }
}

/// حالة طلب التاجر كما تحسبها الإدارة (نفس resolveMerchantStatus).
String resolveAdminMerchantStatus(Map<String, dynamic> userData, MerchantApplicationRecord? app) {
  final parent = asString(userData['merchantStatus']).trim().toLowerCase();
  final reviewedRevision = asInt(userData['merchantReviewedRevision']);
  final appRevision = app?.revision ?? 0;
  if (parent == 'approved') {
    if (app == null || reviewedRevision <= 0 || reviewedRevision >= appRevision) {
      return 'approved';
    }
  }
  if (app != null) {
    if (parent == 'rejected') {
      final reviewed = reviewedRevision <= 0 ? 1 : reviewedRevision;
      if (appRevision <= reviewed) return 'rejected';
    }
    return 'pending';
  }
  if (parent == 'approved') return 'approved';
  if (parent == 'rejected') return 'rejected';
  return 'none';
}

class MerchantApplicant {
  const MerchantApplicant({
    required this.user,
    required this.application,
    required this.status,
  });

  final UserRecord user;
  final MerchantApplicationRecord? application;
  final String status; // pending / approved / rejected / none

  String get storeName {
    final fromApp = application?.storeName.trim() ?? '';
    if (fromApp.isNotEmpty) return fromApp;
    final d = user.data;
    final top = asString(d['merchantStoreName']).trim();
    if (top.isNotEmpty) return top;
    final prefs = asMap(d['preferences']);
    final ps = asMap(prefs['merchantStore']);
    final fromPrefs = asString(ps['storeName']).trim();
    if (fromPrefs.isNotEmpty) return fromPrefs;
    return user.displayName;
  }
}

class MerchantDraft {
  const MerchantDraft({
    required this.uid,
    required this.id,
    required this.data,
    this.storeName = '',
  });

  final String uid;
  final String id;
  final Map<String, dynamic> data;
  final String storeName;

  String get name => asString(data['name']).trim();
  String get brand => asString(data['brand']).trim();
  String get category => asString(data['category']).trim();
  String get status => asString(data['status']).trim().isEmpty ? 'pending_review' : asString(data['status']).trim();
  String get currency => (asString(data['currency']).trim().isEmpty ? 'YER' : asString(data['currency']).trim()).toUpperCase();
  double get price => asDouble(data['price']);
  double get stock => asDouble(data['stock']);
  String get rejectionReason => asString(data['rejectionReason']).trim();
  DateTime? get createdAt => asDate(data['createdAt']);
  String get image {
    if (data['img'] is String && asString(data['img']).trim().isNotEmpty) return asString(data['img']).trim();
    if (data['image'] is String && asString(data['image']).trim().isNotEmpty) return asString(data['image']).trim();
    for (final x in asList(data['images'])) {
      if (x is Map) {
        final u = asString(x['url'] ?? x['src'] ?? x['image']).trim();
        if (u.isNotEmpty) return u;
      } else {
        final u = asString(x).trim();
        if (u.isNotEmpty) return u;
      }
    }
    return '';
  }
}

class SupplierCat {
  const SupplierCat(this.key, this.name, this.icon);
  final String key;
  final String name;
  final String icon;
}

const List<SupplierCat> kSupplierCats = [
  SupplierCat('electronics', 'إلكترونيات والهواتف', '📱'),
  SupplierCat('fashion', 'الأزياء والموضة', '👗'),
  SupplierCat('clothing', 'الملابس والإكسسوارات', '👕'),
  SupplierCat('shoes_bags', 'أحذية والشنط', '👟'),
  SupplierCat('beauty', 'جمال وعطور', '💄'),
  SupplierCat('kids_sports', 'أطفال ورياضية', '⚽'),
  SupplierCat('home', 'منزل وأثاث', '🛋️'),
  SupplierCat('jewelry_accessories', 'مجوهرات وإكسسوارات', '💍'),
  SupplierCat('supermarket', 'السوبر ماركت', '🛒'),
];

const Map<String, String> kPaymentMethodTypeLabels = {
  'bank': '🏦 بنك',
  'wallet': '📱 محفظة',
  'cash': '💰 كاش',
  'other': '📦 أخرى',
};

const List<String> kPmIcons = ['🏦', '💳', '🏛️', '💰', '💵', '🏪', '📱', '🔵', '🟢', '🟡', '🟣', '⚫', '💎', '🏧'];
const List<String> kPmColors = ['#0d47a1', '#10b981', '#a855f7', '#f59e0b', '#ec4899', '#ef4444', '#0ea5e9', '#84cc16', '#f43f5e', '#14b8a6'];

const List<String> kPickupCountries = ['السعودية', 'الإمارات', 'الكويت', 'قطر', 'البحرين', 'عمان', 'الأردن', 'مصر'];
