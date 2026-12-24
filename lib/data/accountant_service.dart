import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../core/format.dart';
import 'accountant_calc.dart';
import 'models.dart';

String friendlyError(Object e) {
  var s = e.toString();
  if (s.contains('permission-denied') || s.contains('PERMISSION_DENIED')) {
    return 'ليس لديك صلاحية لتنفيذ هذه العملية (صلاحيات المحاسب).';
  }
  if (s.contains('unavailable') ||
      s.contains('network') ||
      s.contains('SocketException') ||
      s.contains('TimeoutException') ||
      s.contains('ClientException')) {
    return 'تعذر الاتصال — تحقق من الإنترنت وحاول مجدداً.';
  }
  const prefixes = [
    'Exception: ',
    'StateError: ',
    'FirebaseException: ',
    'FirebaseAuthException: ',
    'FirebaseError: ',
  ];
  for (final p in prefixes) {
    if (s.startsWith(p)) {
      s = s.substring(p.length);
      break;
    }
  }
  if (s.contains('] ')) {
    final idx = s.indexOf('] ');
    final tail = s.substring(idx + 2).trim();
    if (tail.isNotEmpty) return tail;
  }
  return s;
}

String mapAuthError(FirebaseAuthException e) {
  switch (e.code) {
    case 'invalid-email':
      return 'البريد الإلكتروني غير صحيح';
    case 'user-not-found':
    case 'wrong-password':
    case 'invalid-credential':
    case 'INVALID_LOGIN_CREDENTIALS':
      return 'البريد الإلكتروني أو كلمة السر غير صحيحة';
    case 'user-disabled':
      return 'تم تعطيل هذا الحساب';
    case 'too-many-requests':
      return 'محاولات كثيرة — حاول بعد قليل';
    case 'network-request-failed':
      return 'تعذر الاتصال بالإنترنت';
    case 'missing-password':
      return 'كلمة السر مطلوبة';
    default:
      return 'تعذر تسجيل الدخول — تحقق من البيانات';
  }
}

class AccountantProfile {
  const AccountantProfile({
    required this.uid,
    required this.email,
    required this.name,
    required this.role,
  });

  final String uid;
  final String email;
  final String name;
  final String role;

  bool get isSuper =>
      role == 'super_admin' || role == 'superadmin';
}

class AccountantResolution {
  const AccountantResolution({this.profile, this.role = ''});

  final AccountantProfile? profile;
  final String role;
}

class AccountantDataBundle {
  const AccountantDataBundle({
    required this.orders,
    required this.products,
    required this.users,
    required this.transactions,
    required this.receipts,
    required this.commissions,
    required this.suppliers,
    required this.settings,
    required this.commissionRates,
    required this.failedQueries,
  });

  final List<OrderRecord> orders;
  final List<ProductRecord> products;
  final List<UserRecord> users;
  final List<TransactionRecord> transactions;
  final List<ReceiptRecord> receipts;
  final List<CommissionRecord> commissions;
  final List<Map<String, dynamic>> suppliers;
  final Map<String, dynamic> settings;
  final Map<String, dynamic> commissionRates;
  final int failedQueries;
}

class AccountantService {
  AccountantService(this.db, this.auth);

  final FirebaseFirestore db;
  final FirebaseAuth auth;

  String get currentUid => auth.currentUser?.uid ?? '';

  // ───────────────────────── auth ─────────────────────────

  Future<void> signIn(String email, String password) async {
    await auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
  }

  Future<void> signOut() async {
    await auth.signOut();
  }

  Future<void> sendPasswordReset(String email) async {
    await auth.sendPasswordResetEmail(email: email.trim());
  }

  Future<T?> _safe<T>(Future<T> Function() fn) async {
    try {
      return await fn();
    } catch (_) {
      return null;
    }
  }

  Future<void> _ignore(Future<void> Function() fn) async {
    try {
      await fn();
    } catch (_) {}
  }

  /// يسمح للمحاسب (users.role == accountant أو admins.role == accountant)
  /// وللمدير العام (super_admin) — نفس صلاحيات صفحة accountant.html.
  Future<AccountantResolution> resolveAccountant(User user) async {
    final adminSnap = await _safe(() => db.collection('admins').doc(user.uid).get());
    final userSnap = await _safe(() => db.collection('users').doc(user.uid).get());
    final adminData = adminSnap != null && adminSnap.exists
        ? (adminSnap.data() ?? const <String, dynamic>{})
        : const <String, dynamic>{};
    final userData = userSnap != null && userSnap.exists
        ? (userSnap.data() ?? const <String, dynamic>{})
        : const <String, dynamic>{};
    final adminRole = asString(adminData['role']).trim();
    final userRole = asString(userData['role']).trim();
    final effectiveRole = adminRole.isNotEmpty ? adminRole : userRole;
    final isAccountant = effectiveRole == 'accountant' ||
        adminRole == 'accountant' ||
        userRole == 'accountant';
    final isSuper = adminRole == 'super_admin' ||
        adminRole == 'superadmin' ||
        userRole == 'super_admin' ||
        userRole == 'superadmin';
    if (!isAccountant && !isSuper) {
      return AccountantResolution(role: effectiveRole);
    }
    var name = asString(userData['name']).trim();
    if (name.isEmpty) name = asString(userData['displayName']).trim();
    if (name.isEmpty) name = asString(adminData['name']).trim();
    if (name.isEmpty) name = (user.displayName ?? '').trim();
    final email = (user.email ?? asString(userData['email'])).trim();
    return AccountantResolution(
      role: effectiveRole,
      profile: AccountantProfile(
        uid: user.uid,
        email: email,
        name: name.isNotEmpty ? name : (email.isNotEmpty ? email : 'المحاسب'),
        role: effectiveRole,
      ),
    );
  }

  // ───────────────────────── loading ─────────────────────────

  Future<AccountantDataBundle> loadAll() async {
    final ordersF = _safe(
      () => db
          .collection('orders')
          .orderBy('createdAt', descending: true)
          .limit(300)
          .get(),
    );
    final productsF = _safe(() => db.collection('products').get());
    final usersF = _safe(() => db.collection('users').get());
    final txF = _safe(
      () => db
          .collection('transactions')
          .orderBy('createdAt', descending: true)
          .limit(500)
          .get(),
    );
    final receiptsF = _safe(
      () => db
          .collection('receipts')
          .orderBy('sentAt', descending: true)
          .limit(200)
          .get(),
    );
    final commissionsF = _safe(
      () => db
          .collection('commissions')
          .orderBy('earnedAt', descending: true)
          .limit(500)
          .get(),
    );
    final suppliersF = _safe(() => db.collection('config').doc('suppliers').get());
    final settingsF = _safe(() => db.collection('config').doc('settings').get());
    final ratesF = _safe(() => db.collection('config').doc('commission_rates').get());
    final directoryF = _safe(() => db.collection('config').doc('staff_directory').get());
    final adminsF = _safe(() => db.collection('admins').get());

    final ordersSnap = await ordersF;
    final productsSnap = await productsF;
    final usersSnap = await usersF;
    final txSnap = await txF;
    var receiptsSnap = await receiptsF;
    if (receiptsSnap == null) {
      receiptsSnap = await _safe(() => db.collection('receipts').limit(200).get());
    }
    var commissionsSnap = await commissionsF;
    if (commissionsSnap == null) {
      commissionsSnap = await _safe(() => db.collection('commissions').limit(500).get());
    }
    final suppliersSnap = await suppliersF;
    final settingsSnap = await settingsF;
    final ratesSnap = await ratesF;
    final directorySnap = await directoryF;
    final adminsSnap = await adminsF;

    var failed = 0;
    if (ordersSnap == null) failed++;
    if (productsSnap == null) failed++;
    if (usersSnap == null) failed++;
    if (txSnap == null) failed++;
    if (failed >= 4) {
      throw Exception('فشلت جميع الاستعلامات — تحقق من الاتصال وصلاحيات الحساب');
    }

    final orders = ordersSnap == null
        ? <OrderRecord>[]
        : ordersSnap.docs.map((d) => OrderRecord(id: d.id, data: d.data())).toList();
    final products = productsSnap == null
        ? <ProductRecord>[]
        : productsSnap.docs.map((d) => ProductRecord(id: d.id, data: d.data())).toList();
    final usersMap = <String, UserRecord>{};
    if (usersSnap != null) {
      for (final d in usersSnap.docs) {
        if (isGuestUserDoc(d.data())) continue;
        usersMap[d.id] = UserRecord(id: d.id, data: d.data());
      }
    }
    // دمج حسابات الموظفين الموجودة في admins فقط (متاح للمدير العام؛ يُتخطى
    // بصمت للمحاسب لأن قواعد Firestore لا تسمح له بقراءة بقية وثائق admins).
    if (adminsSnap != null) {
      for (final d in adminsSnap.docs) {
        if (usersMap.containsKey(d.id)) continue;
        final a = asMap(d.data());
        final role = asString(a['role']).trim();
        if (!isStaffRole(role)) continue;
        final nm = asString(a['name']).trim();
        usersMap[d.id] = UserRecord(
          id: d.id,
          data: <String, dynamic>{
            if (nm.isNotEmpty) 'name': nm,
            'role': role,
            if (a['assignedCategory'] != null)
              'assignedCategory': a['assignedCategory'],
            if (a['active'] != null) 'active': a['active'],
          },
        );
      }
    }
    // قائمة الموظفين العامة (إن وُجدت في config/staff_directory) لتغطية
    // الموظفين الموجودين في admins فقط عند الدخول بحساب المحاسب.
    if (directorySnap != null && directorySnap.exists) {
      final rawDir = directorySnap.data() ?? const <String, dynamic>{};
      for (final item in asList(rawDir['list'])) {
        if (item is! Map) continue;
        final m = asMap(item);
        final uid = asString(m['uid'] ?? m['id']).trim();
        if (uid.isEmpty || usersMap.containsKey(uid)) continue;
        final role = asString(m['role']).trim();
        if (!isStaffRole(role)) continue;
        final nm = asString(m['name']).trim();
        usersMap[uid] = UserRecord(
          id: uid,
          data: <String, dynamic>{
            if (nm.isNotEmpty) 'name': nm,
            'role': role,
            if (m['assignedCategory'] != null)
              'assignedCategory': m['assignedCategory'],
            if (m['active'] != null) 'active': m['active'],
          },
        );
      }
    }
    final users = usersMap.values.toList();
    final transactions = txSnap == null
        ? <TransactionRecord>[]
        : txSnap.docs.map((d) => TransactionRecord(id: d.id, data: d.data())).toList();
    final receipts = receiptsSnap == null
        ? <ReceiptRecord>[]
        : receiptsSnap.docs.map((d) => ReceiptRecord(id: d.id, data: d.data())).toList();
    final commissions = commissionsSnap == null
        ? <CommissionRecord>[]
        : commissionsSnap.docs
            .map((d) => CommissionRecord(id: d.id, data: d.data()))
            .toList();
    receipts.sort((a, b) {
      final da = a.sentAt?.millisecondsSinceEpoch ?? 0;
      final db2 = b.sentAt?.millisecondsSinceEpoch ?? 0;
      return db2.compareTo(da);
    });
    commissions.sort((a, b) {
      final da = a.earnedAt?.millisecondsSinceEpoch ?? 0;
      final db2 = b.earnedAt?.millisecondsSinceEpoch ?? 0;
      return db2.compareTo(da);
    });

    final suppliers = <Map<String, dynamic>>[];
    if (suppliersSnap != null && suppliersSnap.exists) {
      final raw = suppliersSnap.data() ?? const <String, dynamic>{};
      for (final item in asList(raw['list'])) {
        if (item is Map) suppliers.add(asMap(item));
      }
    }
    final settings = settingsSnap != null && settingsSnap.exists
        ? (settingsSnap.data() ?? const <String, dynamic>{})
        : const <String, dynamic>{};
    final rates = ratesSnap != null && ratesSnap.exists
        ? (ratesSnap.data() ?? const <String, dynamic>{})
        : const <String, dynamic>{};

    return AccountantDataBundle(
      orders: orders,
      products: products,
      users: users,
      transactions: transactions,
      receipts: receipts,
      commissions: commissions,
      suppliers: suppliers,
      settings: settings,
      commissionRates: rates,
      failedQueries: failed,
    );
  }

  // ───────────────────────── transactions CRUD ─────────────────────────

  Future<String?> addTransaction({
    required String type,
    required String userId,
    required String userName,
    required String userRole,
    required double amount,
    required String reason,
    required AccountantProfile actor,
    String supplierId = '',
    String supplierName = '',
  }) async {
    if (amount <= 0) return 'المبلغ يجب أن يكون أكبر من صفر';
    if (type.trim().isEmpty) return 'نوع الحركة مطلوب';
    try {
      final ref = await db.collection('transactions').add(<String, dynamic>{
        'type': type.trim(),
        'userId': userId.trim(),
        'userName': userName.trim().isEmpty ? 'عام' : userName.trim(),
        'userRole': userRole.trim(),
        if (supplierId.trim().isNotEmpty) 'supplierId': supplierId.trim(),
        if (supplierName.trim().isNotEmpty) 'supplierName': supplierName.trim(),
        'amount': amount,
        'reason': reason.trim(),
        'status': 'approved',
        'approvedBy': actor.uid,
        'approvedAt': FieldValue.serverTimestamp(),
        'createdAt': FieldValue.serverTimestamp(),
        'source': 'accountant_app',
      });
      if (userId.trim().isNotEmpty) {
        final body = '${txTypeLabel(type)}: ${formatPlain(amount)} ر.ي'
            '${reason.trim().isNotEmpty ? ' — ${reason.trim()}' : ''}';
        await _ignore(() => db.collection('notifications').add(<String, dynamic>{
              'userId': userId.trim(),
              'title': '💼 معاملة جديدة',
              'body': body,
              'type': 'info',
              'icon': '💼',
              'read': false,
              'createdAt': FieldValue.serverTimestamp(),
            }));
      }
      if (ref.id.isEmpty) return 'تعذر حفظ المعاملة';
      return null;
    } catch (e) {
      return 'فشل حفظ المعاملة: ${friendlyError(e)}';
    }
  }

  Future<String?> updateTransaction({
    required String id,
    required String type,
    required String userId,
    required String userName,
    required String userRole,
    required double amount,
    required String reason,
    required AccountantProfile actor,
  }) async {
    if (id.trim().isEmpty) return 'المعاملة غير موجودة';
    if (amount <= 0) return 'المبلغ يجب أن يكون أكبر من صفر';
    try {
      final snap = await db.collection('transactions').doc(id).get();
      if (snap.exists &&
          asString((snap.data() ?? const <String, dynamic>{})['commissionId'])
              .trim()
              .isNotEmpty) {
        return 'هذه الحركة ناتجة عن صرف نسبة — تُدار من سجل النسب ولا يمكن تعديلها من هنا';
      }
      await db.collection('transactions').doc(id).update(<String, dynamic>{
        'type': type.trim(),
        'userId': userId.trim(),
        'userName': userName.trim().isEmpty ? 'عام' : userName.trim(),
        'userRole': userRole.trim(),
        'amount': amount,
        'reason': reason.trim(),
        'updatedBy': actor.uid,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      return null;
    } catch (e) {
      return 'فشل تعديل المعاملة: ${friendlyError(e)}';
    }
  }

  Future<String?> deleteTransaction(String id) async {
    if (id.trim().isEmpty) return 'المعاملة غير موجودة';
    try {
      final snap = await db.collection('transactions').doc(id).get();
      if (snap.exists &&
          asString((snap.data() ?? const <String, dynamic>{})['commissionId'])
              .trim()
              .isNotEmpty) {
        return 'هذه الحركة ناتجة عن صرف نسبة — لا يمكن حذفها من هنا (سجل النسب يحتفظ بها)';
      }
      await db.collection('transactions').doc(id).delete();
      return null;
    } catch (e) {
      return 'فشل حذف المعاملة: ${friendlyError(e)}';
    }
  }

  // ───────────────────────── supplier debts ─────────────────────────

  Future<String?> documentSupplierDebt(SupplierDebt debt, AccountantProfile actor) async {
    if (debt.documentableReady <= 0.5) {
      return 'لا يوجد مبلغ مستحق غير موثق للتوثيق حالياً';
    }
    final orderIds = debt.orders.entries
        .where((e) =>
            e.value.dueReady &&
            e.value.amount > 0.5 &&
            !debt.documentedOrderIds.contains(e.key))
        .map((e) => e.key)
        .toList();
    final shown = orderIds.take(10).join(', ');
    try {
      await db.collection('transactions').add(<String, dynamic>{
        'type': 'supplier_due',
        'userId': debt.supplierId,
        'userName': debt.supplierName.isNotEmpty ? debt.supplierName : 'مورد',
        'userRole': 'supplier',
        'supplierId': debt.supplierId,
        'supplierName': debt.supplierName,
        'amount': debt.documentableReady.round(),
        'reason': 'دين مورد مستحق عند تأكيد التسليم - طلبات: $shown',
        'orderIds': orderIds,
        'status': 'approved',
        'approvedBy': actor.uid,
        'approvedAt': FieldValue.serverTimestamp(),
        'createdAt': FieldValue.serverTimestamp(),
        'source': 'accountant_app',
      });
      return null;
    } catch (e) {
      return 'فشل توثيق الدين: ${friendlyError(e)}';
    }
  }

  Future<String?> paySupplierDebt(
    SupplierDebt debt,
    double amount,
    AccountantProfile actor, {
    String note = '',
  }) async {
    if (amount <= 0) return 'أدخل مبلغاً صحيحاً';
    try {
      await db.collection('transactions').add(<String, dynamic>{
        'type': 'paid',
        'userId': debt.supplierId,
        'userName': debt.supplierName.isNotEmpty ? debt.supplierName : 'مورد',
        'userRole': 'supplier',
        'supplierId': debt.supplierId,
        'supplierName': debt.supplierName,
        'amount': amount,
        'reason': note.trim().isNotEmpty
            ? 'دفعة لمورد: ${note.trim()}'
            : 'دفعة لمورد عن طلبات مسلّمة',
        'status': 'approved',
        'approvedBy': actor.uid,
        'approvedAt': FieldValue.serverTimestamp(),
        'createdAt': FieldValue.serverTimestamp(),
        'source': 'accountant_app',
      });
      return null;
    } catch (e) {
      return 'فشل تسجيل الدفعة: ${friendlyError(e)}';
    }
  }

  // ───────────────────────── receipts ─────────────────────────

  Future<String?> confirmReceipt(
    ReceiptRecord receipt,
    AccountantProfile actor,
    double commissionAmount,
  ) async {
    if (receipt.id.isEmpty) return 'السند غير موجود';
    if (receipt.status == 'confirmed') return 'هذا السند مؤكد مسبقاً';
    final amount = commissionAmount < 0 ? 0.0 : commissionAmount;
    try {
      final batch = db.batch();
      batch.update(db.collection('receipts').doc(receipt.id), <String, dynamic>{
        'status': 'confirmed',
        'confirmedAt': FieldValue.serverTimestamp(),
        'confirmedBy': actor.uid,
        'confirmedByName': actor.name,
        'commissionAmount': amount,
      });
      if (receipt.orderId.trim().isNotEmpty) {
        batch.update(db.collection('orders').doc(receipt.orderId.trim()), <String, dynamic>{
          'fulfillmentStage': 'completed',
          'workflowStatus': 'completed',
          'completedAt': FieldValue.serverTimestamp(),
          'completedBy': actor.uid,
          'accountantReviewStatus': 'confirmed',
        });
      }
      // لا تُنشأ أي عمولة عشوائية هنا؛ مزامنة النسب الموحّدة
      // (syncOrderCommissions) تتولى إنشاء نسبة المندوب ونسب مدراء الأقسام
      // بمعرّفات حتمية بعد إكمال الطلب، مع منع التكرار والإشعارات.
      await batch.commit();

      await _ignore(() => db.collection('audit_log').add(<String, dynamic>{
            'action': 'receipt_confirmed',
            'target': receipt.id,
            'details': 'طلب #${receipt.orderRef} — تأكيد واستلام ${formatPlain(receipt.total)} ر.ي (النسب تُحتسب آلياً)',
            'userId': actor.uid,
            'userName': actor.name,
            'createdAt': FieldValue.serverTimestamp(),
          }));
      if (receipt.customerId.trim().isNotEmpty) {
        await _ignore(() => db.collection('notifications').add(<String, dynamic>{
              'userId': receipt.customerId.trim(),
              'title': '✅ تم إكمال طلبك',
              'body': 'طلبك #${receipt.orderRef} مكتمل — شكراً لك!',
              'type': 'order',
              'event': 'order_completed',
              'icon': '✅',
              'read': false,
              'createdAt': FieldValue.serverTimestamp(),
            }));
      }
      return null;
    } catch (e) {
      return 'فشل تأكيد السند: ${friendlyError(e)}';
    }
  }

  Future<String?> disputeReceipt(
    ReceiptRecord receipt,
    String reason,
    AccountantProfile actor,
  ) async {
    if (receipt.id.isEmpty) return 'السند غير موجود';
    if (reason.trim().isEmpty) return 'اذكر سبب الاعتراض';
    try {
      await db.collection('receipts').doc(receipt.id).update(<String, dynamic>{
        'status': 'disputed',
        'disputeReason': reason.trim(),
        'disputedAt': FieldValue.serverTimestamp(),
        'disputedBy': actor.uid,
      });
      if (receipt.orderId.trim().isNotEmpty) {
        await _ignore(() => db
            .collection('orders')
            .doc(receipt.orderId.trim())
            .update(<String, dynamic>{
              'accountantReviewStatus': 'disputed',
              'updatedAt': FieldValue.serverTimestamp(),
            }));
      }
      if (receipt.deliveryMgrId.trim().isNotEmpty) {
        await _ignore(() => db.collection('notifications').add(<String, dynamic>{
              'userId': receipt.deliveryMgrId.trim(),
              'title': '⚠️ اعتراض على سند',
              'body': 'طلب #${receipt.orderRef}: ${reason.trim()}',
              'type': 'warning',
              'event': 'receipt_disputed',
              'icon': '⚠️',
              'read': false,
              'createdAt': FieldValue.serverTimestamp(),
            }));
      }
      await _ignore(() => db.collection('audit_log').add(<String, dynamic>{
            'action': 'receipt_disputed',
            'target': receipt.id,
            'details': reason.trim(),
            'userId': actor.uid,
            'userName': actor.name,
            'createdAt': FieldValue.serverTimestamp(),
          }));
      return null;
    } catch (e) {
      return 'فشل تسجيل الاعتراض: ${friendlyError(e)}';
    }
  }

  // ───────────────────────── commissions ─────────────────────────

  /// مزامنة «النسب» تلقائياً للطلبات المسلّمة/المكتملة (بدون انتظار):
  /// - نسبة مدير القسم = [catManagerRate]% من قيمة عناصر قسمه في الطلب.
  /// - نسبة المندوب = [deliveryManagerRate] ر.ي ثابتة لكل طلب.
  ///
  /// تُستخدم معرّفات مستندات حتمية (نفس commission-engine.js):
  /// `${orderId}_cat_${managerId}` و`${orderId}_del_${deliveryMgrId}`،
  /// وتُفحص العمولات الموجودة لنفس الطلب (حتى ذات المعرّفات العشوائية القديمة)
  /// لمنع التكرار وعدم إحياء أي عمولة ملغاة. تُرجع عدد ما أُنشئ فعلياً.
  Future<int> syncOrderCommissions({
    required List<OrderRecord> orders,
    required List<UserRecord> users,
    required List<ReceiptRecord> receipts,
    required List<CommissionRecord> commissions,
    required AccountantProfile actor,
    double catManagerRate = kDefaultCatManagerRate,
    double deliveryManagerRate = kDefaultDeliveryManagerRate,
  }) async {
    final drafts = expectedOrderCommissions(
      orders: orders,
      users: users,
      receipts: receipts,
      catManagerRate: catManagerRate,
      deliveryManagerRate: deliveryManagerRate,
    );
    if (drafts.isEmpty) return 0;

    final existingIds = <String>{};
    final existingKeys = <String>{};
    void absorb(String id, Map<String, dynamic> data) {
      final c = CommissionRecord(id: id, data: data);
      final cid = c.id.trim();
      if (cid.isNotEmpty) existingIds.add(cid);
      final oid = c.orderId.trim();
      final eid = c.employeeId.trim();
      if (oid.isEmpty || eid.isEmpty) return;
      final role = c.employeeRole.trim();
      if (role.isNotEmpty) existingKeys.add('$oid|$eid|$role');
      if (role.isEmpty) existingKeys.add('$oid|$eid|delivery_mgr');
      if (c.type == 'delivery') existingKeys.add('$oid|$eid|delivery_mgr');
      if (c.type == 'category') existingKeys.add('$oid|$eid|cat_manager');
    }

    for (final c in commissions) {
      absorb(c.id, c.data);
    }

    // قراءة كل العمولات المرتبطة بطلباتنا مهما كان عمرها (لتغطية أكثر من 500
    // عمولة أو عمولات قديمة بمعرّفات عشوائية).
    final orderIds = drafts
        .map((d) => d.orderId)
        .where((s) => s.trim().isNotEmpty)
        .toSet()
        .toList();
    for (var i = 0; i < orderIds.length; i += 10) {
      final end = i + 10 > orderIds.length ? orderIds.length : i + 10;
      final chunk = orderIds.sublist(i, end);
      try {
        final snap = await db
            .collection('commissions')
            .where('orderId', whereIn: chunk)
            .get();
        for (final doc in snap.docs) {
          absorb(doc.id, doc.data());
        }
      } catch (_) {
        // نتجاهل فشل الاستعلام ونعتمد على القائمة المحمّلة.
      }
    }

    final pending = <CommissionDraft>[];
    final seenKeys = <String>{};
    for (final d in drafts) {
      if (existingIds.contains(d.docId)) continue;
      final key = '${d.orderId}|${d.employeeId}|${d.employeeRole}';
      if (existingKeys.contains(key)) continue;
      if (!seenKeys.add(key)) continue;
      pending.add(d);
    }
    if (pending.isEmpty) return 0;

    var created = 0;
    for (final d in pending) {
      try {
        await db.collection('commissions').doc(d.docId).set(<String, dynamic>{
          'orderId': d.orderId,
          'orderNumber': d.orderNumber,
          'employeeId': d.employeeId,
          'employeeName': d.employeeName,
          'employeeRole': d.employeeRole,
          'category': d.category.isEmpty ? null : d.category,
          'type': d.type,
          'orderTotal': d.orderTotal,
          'baseAmount': d.baseAmount,
          'commissionRate': d.rate,
          'commissionAmount': d.amount,
          'amount': d.amount,
          'currency': 'YER',
          if (d.receiptId.isNotEmpty) 'receiptId': d.receiptId,
          'status': 'earned',
          if (d.deliveredAt != null)
            'deliveredAt': Timestamp.fromDate(d.deliveredAt!),
          'earnedAt': FieldValue.serverTimestamp(),
          'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
          'createdBy': actor.uid,
          'source': 'accountant_app_auto',
        });
        created++;
        await _ignore(() => db.collection('notifications').add(<String, dynamic>{
              'userId': d.employeeId,
              'title': '💰 نسبة جديدة مستحقة لك',
              'body': '${d.title} — ${formatPlain(d.amount)} ر.ي'
                  '${d.orderRef.isNotEmpty ? ' — طلب #${d.orderRef}' : ''}',
              'type': 'commission',
              'event': 'commission_earned',
              'icon': '💰',
              'read': false,
              'createdAt': FieldValue.serverTimestamp(),
            }));
      } catch (_) {
        // أخطاء الصلاحيات/الكتابة الفردية تُتجاهل بصمت وتُعاد في المزامنة التالية.
      }
    }
    if (created > 0) {
      await _ignore(() => db.collection('audit_log').add(<String, dynamic>{
            'action': 'commissions_auto_synced',
            'target': 'commissions',
            'details': 'إنشاء $created نسبة تلقائياً من الطلبات المسلّمة/المكتملة',
            'userId': actor.uid,
            'userName': actor.name,
            'createdAt': FieldValue.serverTimestamp(),
          }));
    }
    return created;
  }

  Future<String?> payCommission(CommissionRecord commission, AccountantProfile actor) async {
    if (commission.id.isEmpty) return 'النسبة غير موجودة';
    if (commission.isPaid) return 'هذه النسبة مصروفة مسبقاً';
    if (commission.isCancelled) return 'هذه النسبة ملغاة';
    final amount = commission.amount;
    if (amount <= 0) return 'مبلغ النسبة غير صحيح';
    try {
      final batch = db.batch();
      final txRef = db.collection('transactions').doc();
      batch.set(txRef, <String, dynamic>{
        'type': 'paid',
        'userId': commission.employeeId,
        'userName': commission.employeeName.isNotEmpty ? commission.employeeName : 'موظف',
        'userRole': commission.employeeRole.isNotEmpty ? commission.employeeRole : 'employee',
        'amount': amount,
        'reason': 'صرف نسبة — ${commission.title}${commission.orderRef.isNotEmpty ? ' — طلب #${commission.orderRef}' : ''}',
        'commissionId': commission.id,
        'status': 'approved',
        'approvedBy': actor.uid,
        'approvedAt': FieldValue.serverTimestamp(),
        'createdAt': FieldValue.serverTimestamp(),
        'source': 'accountant_app',
      });
      batch.update(db.collection('commissions').doc(commission.id), <String, dynamic>{
        'status': 'paid',
        'paidAt': FieldValue.serverTimestamp(),
        'paidBy': actor.uid,
        'paymentId': txRef.id,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      await batch.commit();
      if (commission.employeeId.trim().isNotEmpty) {
        await _ignore(() => db.collection('notifications').add(<String, dynamic>{
              'userId': commission.employeeId.trim(),
              'title': '💵 تم صرف نسبتك',
              'body': '${commission.title} — ${formatPlain(amount)} ر.ي'
                  '${commission.orderRef.isNotEmpty ? ' — طلب #${commission.orderRef}' : ''}',
              'type': 'commission',
              'event': 'commission_paid',
              'icon': '💵',
              'read': false,
              'createdAt': FieldValue.serverTimestamp(),
            }));
      }
      return null;
    } catch (e) {
      return 'فشل صرف النسبة: ${friendlyError(e)}';
    }
  }

  Future<String?> cancelCommission(CommissionRecord commission, AccountantProfile actor) async {
    if (commission.id.isEmpty) return 'النسبة غير موجودة';
    if (commission.isPaid) return 'لا يمكن إلغاء نسبة مصروفة';
    if (commission.isCancelled) return 'النسبة ملغاة مسبقاً';
    try {
      await db.collection('commissions').doc(commission.id).update(<String, dynamic>{
        'status': 'cancelled',
        'cancelledAt': FieldValue.serverTimestamp(),
        'cancelledBy': actor.uid,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      return null;
    } catch (e) {
      return 'فشل إلغاء النسبة: ${friendlyError(e)}';
    }
  }
}
