import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/widgets.dart';

import '../data/accountant_calc.dart';
import '../data/accountant_service.dart';
import '../data/firebase_bootstrap.dart';
import '../data/models.dart';

enum AccountantStatus { booting, signedOut, loading, ready, failure }

class AccountantController extends ChangeNotifier with WidgetsBindingObserver {
  AccountantController() {
    WidgetsBinding.instance.addObserver(this);
  }

  AccountantService? _service;
  StreamSubscription<User?>? _authSub;
  bool _disposed = false;
  int _authSeq = 0;
  Timer? _autoTimer;
  bool _autoRefreshing = false;

  AccountantStatus status = AccountantStatus.booting;
  String? bootstrapError;
  String? authError;
  String? dataError;
  AccountantProfile? me;
  bool signingIn = false;
  bool refreshing = false;
  bool actionBusy = false;
  DateTime? lastLoadedAt;

  String period = 'month';
  DateTime? customStart;
  DateTime? customEnd;

  List<OrderRecord> orders = [];
  List<ProductRecord> products = [];
  List<UserRecord> users = [];
  List<TransactionRecord> transactions = [];
  List<ReceiptRecord> receipts = [];
  List<CommissionRecord> commissions = [];
  List<Map<String, dynamic>> suppliers = [];
  Map<String, dynamic> settings = const <String, dynamic>{};
  Map<String, dynamic> commissionRates = const <String, dynamic>{};

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  // ───────────────────────── derived data ─────────────────────────

  PeriodRange get range => rangeForPeriod(
        period,
        customStart: customStart,
        customEnd: customEnd,
      );

  AccountantSummary get summary => computeAccountant(
        orders: orders,
        products: products,
        transactions: transactions,
        commissions: commissions,
        period: period,
        range: range,
      );

  List<EmployeeAccount> get employees => computeEmployeeAccounts(
        users: users,
        transactions: transactions,
        commissions: commissions,
      );

  List<SupplierDebt> get supplierDebts => computeSupplierDebts(
        orders: orders,
        products: products,
        transactions: transactions,
        suppliers: suppliers,
      );

  Map<String, UserRecord> get userById => {for (final u in users) u.id: u};

  Map<String, EmployeeAccount> get employeeByUid =>
      {for (final e in employees) e.uid: e};

  /// نسبة مدير القسم (%) من قيمة عناصر قسمه — الافتراضي 5%.
  double get catCommissionRate => resolveCommissionRate(
        settings: settings,
        legacyRates: commissionRates,
        key: 'cat_manager',
        fallback: kDefaultCatManagerRate,
      );

  /// مبلغ نسبة مندوب التوصيل الثابت لكل طلب — الافتراضي 10 ر.ي.
  double get commissionRate => resolveCommissionRate(
        settings: settings,
        legacyRates: commissionRates,
        key: 'delivery_mgr',
        fallback: kDefaultDeliveryManagerRate,
      );

  /// إجمالي الزيادات المستحقة للموظفين (له).
  double get employeeCreditTotal => employees
      .where((e) => e.netPosition > 0.5)
      .fold(0.0, (a, e) => a + e.netPosition);

  /// إجمالي النقص/المستحق على الموظفين (عليه).
  double get employeeDebtTotal => employees
      .where((e) => e.netPosition < -0.5)
      .fold(0.0, (a, e) => a - e.netPosition);

  int get pendingReceiptsCount =>
      receipts.where((r) => r.status == 'pending_review').length;

  double get pendingReceiptsTotal => receipts
      .where((r) => r.status == 'pending_review')
      .fold(0.0, (a, r) => a + r.total);

  double get unpaidCommissionsTotal => commissions
      .where((c) => c.isUnpaid)
      .fold(0.0, (a, c) => a + c.amount);

  double get employeeAdvancesOutstanding => employees
      .where((e) => e.outstanding > 0)
      .fold(0.0, (a, e) => a + e.outstanding);

  double get supplierDueReady => supplierDebts.fold(
        0.0,
        (a, d) => a + (d.readyTotal - d.paidTotal > 0 ? d.readyTotal - d.paidTotal : 0),
      );

  double get supplierDueTotal => supplierDebts.fold(
        0.0,
        (a, d) => a + (d.total - d.paidTotal > 0 ? d.total - d.paidTotal : 0),
      );

  int get staffCount => employees.length;

  // ───────────────────────── lifecycle ─────────────────────────

  Future<void> start() async {
    status = AccountantStatus.booting;
    bootstrapError = null;
    _notify();
    var ok = FirebaseBootstrap.ready;
    if (!ok) ok = await FirebaseBootstrap.init();
    if (_disposed) return;
    if (!ok) {
      status = AccountantStatus.failure;
      dataError = FirebaseBootstrap.error ?? 'تعذر تهيئة Firebase';
      bootstrapError = dataError;
      _notify();
      return;
    }
    _service ??= AccountantService(FirebaseFirestore.instance, FirebaseAuth.instance);
    _authSub ??= FirebaseAuth.instance.authStateChanges().listen(
          _onAuthChanged,
          onError: (Object _) {},
        );
  }

  Future<void> _onAuthChanged(User? user) async {
    final seq = ++_authSeq;
    signingIn = false;
    final service = _service;
    if (service == null) return;

    if (user == null) {
      _stopAutoSync();
      _clearData();
      me = null;
      status = AccountantStatus.signedOut;
      _notify();
      return;
    }

    me = null;
    status = AccountantStatus.loading;
    dataError = null;
    _notify();

    AccountantResolution resolution;
    try {
      resolution = await service.resolveAccountant(user);
    } catch (e) {
      if (seq != _authSeq || _disposed) return;
      dataError = friendlyError(e);
      status = AccountantStatus.failure;
      _notify();
      return;
    }
    if (seq != _authSeq || _disposed) return;

    if (resolution.profile == null) {
      final role = resolution.role.isEmpty ? 'مستخدم' : resolution.role;
      authError = 'هذا الحساب ($role) ليس حساب محاسب. تطبيق المحاسب مخصص لحساب المحاسب أو المدير العام فقط.';
      status = AccountantStatus.signedOut;
      _notify();
      try {
        await service.signOut();
      } catch (_) {}
      return;
    }

    me = resolution.profile;
    try {
      await _loadData(seq);
    } catch (e) {
      if (seq != _authSeq || _disposed) return;
      dataError = friendlyError(e);
      status = AccountantStatus.failure;
      _notify();
      return;
    }
    if (seq != _authSeq || _disposed) return;

    status = AccountantStatus.ready;
    dataError = null;
    _startAutoSync();
    _notify();
  }

  void _applyBundle(AccountantDataBundle bundle) {
    orders = bundle.orders;
    products = bundle.products;
    users = bundle.users;
    transactions = bundle.transactions;
    receipts = bundle.receipts;
    commissions = bundle.commissions;
    suppliers = bundle.suppliers;
    settings = bundle.settings;
    commissionRates = bundle.commissionRates;
    lastLoadedAt = DateTime.now();
  }

  void _clearData() {
    orders = [];
    products = [];
    users = [];
    transactions = [];
    receipts = [];
    commissions = [];
    suppliers = [];
    settings = const <String, dynamic>{};
    commissionRates = const <String, dynamic>{};
    refreshing = false;
    actionBusy = false;
  }

  Future<void> _loadData(int seq) async {
    final service = _service;
    if (service == null) return;
    var bundle = await service.loadAll();
    if (seq != _authSeq || _disposed) return;
    _applyBundle(bundle);

    // مزامنة النسب تلقائياً: كل طلب مسلّم/مكتمل يحصل صاحبه (المندوب ومدير
    // القسم) على نسبته فوراً دون تدخل المحاسب. تُتجاهل الأخطاء بصمت.
    final actor = me;
    if (actor == null) return;
    var created = 0;
    try {
      created = await service.syncOrderCommissions(
        orders: bundle.orders,
        users: bundle.users,
        receipts: bundle.receipts,
        commissions: bundle.commissions,
        actor: actor,
        catManagerRate: catCommissionRate,
        deliveryManagerRate: commissionRate,
      );
    } catch (_) {
      created = 0;
    }
    if (created > 0 && seq == _authSeq && !_disposed) {
      try {
        final fresh = await service.loadAll();
        if (seq != _authSeq || _disposed) return;
        _applyBundle(fresh);
      } catch (_) {}
    }
  }

  Future<void> _reloadQuietly() async {
    final service = _service;
    if (service == null || me == null) return;
    final seq = _authSeq;
    try {
      await _loadData(seq);
    } catch (_) {}
    if (seq == _authSeq) _notify();
  }

  void _startAutoSync() {
    _autoTimer?.cancel();
    _autoTimer = Timer.periodic(const Duration(seconds: 60), (_) {
      _autoRefresh();
    });
  }

  void _stopAutoSync() {
    _autoTimer?.cancel();
    _autoTimer = null;
  }

  Future<void> _autoRefresh() async {
    if (_disposed || _autoRefreshing || refreshing) return;
    if (me == null || status != AccountantStatus.ready) return;
    _autoRefreshing = true;
    try {
      await _reloadQuietly();
    } finally {
      _autoRefreshing = false;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _autoRefresh();
    }
  }

  Future<String?> refresh() async {
    final service = _service;
    if (service == null || me == null) return 'غير مصرح';
    if (refreshing) return null;
    refreshing = true;
    _notify();
    final seq = _authSeq;
    String? err;
    try {
      await _loadData(seq);
    } catch (e) {
      err = friendlyError(e);
    }
    if (seq != _authSeq) {
      refreshing = false;
      return err;
    }
    if (err == null) dataError = null;
    refreshing = false;
    _notify();
    return err;
  }

  Future<void> retry() async {
    if (_service == null) {
      await start();
      return;
    }
    if (me == null) {
      status = AccountantStatus.signedOut;
      _notify();
      return;
    }
    status = AccountantStatus.loading;
    dataError = null;
    _notify();
    final seq = _authSeq;
    try {
      await _loadData(seq);
      if (seq != _authSeq) return;
      status = AccountantStatus.ready;
      _startAutoSync();
    } catch (e) {
      if (seq != _authSeq) return;
      dataError = friendlyError(e);
      status = AccountantStatus.failure;
    }
    _notify();
  }

  // ───────────────────────── auth actions ─────────────────────────

  Future<void> signIn(String email, String password) async {
    final service = _service;
    if (service == null) {
      authError = 'الخدمة غير جاهزة بعد — أعد تشغيل التطبيق';
      _notify();
      return;
    }
    if (signingIn) return;
    signingIn = true;
    authError = null;
    _notify();
    try {
      await service.signIn(email, password);
    } on FirebaseAuthException catch (e) {
      signingIn = false;
      authError = mapAuthError(e);
      _notify();
    } catch (e) {
      signingIn = false;
      authError = friendlyError(e);
      _notify();
    }
  }

  Future<void> signOut() async {
    final service = _service;
    if (service == null) return;
    try {
      await service.signOut();
    } catch (e) {
      authError = friendlyError(e);
      _notify();
    }
  }

  Future<String?> sendPasswordReset(String email) async {
    final em = email.trim();
    if (em.isEmpty || !em.contains('@')) return 'أدخل بريداً إلكترونياً صحيحاً';
    try {
      await FirebaseAuth.instance.sendPasswordResetEmail(email: em);
      return null;
    } on FirebaseAuthException catch (e) {
      switch (e.code) {
        case 'user-not-found':
          return 'لا يوجد حساب بهذا البريد الإلكتروني';
        case 'invalid-email':
          return 'البريد الإلكتروني غير صحيح';
        case 'too-many-requests':
          return 'محاولات كثيرة — حاول بعد قليل';
        case 'network-request-failed':
          return 'تعذر الاتصال بالإنترنت';
        default:
          return mapAuthError(e);
      }
    } catch (e) {
      return friendlyError(e);
    }
  }

  // ───────────────────────── period ─────────────────────────

  void setPeriod(String p, {DateTime? start, DateTime? end}) {
    period = p;
    if (p == 'custom') {
      customStart = start ?? customStart;
      customEnd = end ?? customEnd;
    }
    _notify();
  }

  // ───────────────────────── actions ─────────────────────────

  Future<String?> addTransaction({
    required String type,
    required String userId,
    required String userName,
    required String userRole,
    required double amount,
    required String reason,
  }) async {
    final service = _service;
    final actor = me;
    if (service == null || actor == null) return 'غير مصرح';
    final err = await service.addTransaction(
      type: type,
      userId: userId,
      userName: userName,
      userRole: userRole,
      amount: amount,
      reason: reason,
      actor: actor,
    );
    if (err != null) return err;
    await _reloadQuietly();
    return null;
  }

  Future<String?> updateTransaction({
    required String id,
    required String type,
    required String userId,
    required String userName,
    required String userRole,
    required double amount,
    required String reason,
  }) async {
    final service = _service;
    final actor = me;
    if (service == null || actor == null) return 'غير مصرح';
    final err = await service.updateTransaction(
      id: id,
      type: type,
      userId: userId,
      userName: userName,
      userRole: userRole,
      amount: amount,
      reason: reason,
      actor: actor,
    );
    if (err != null) return err;
    await _reloadQuietly();
    return null;
  }

  Future<String?> deleteTransaction(String id) async {
    final service = _service;
    if (service == null || me == null) return 'غير مصرح';
    final err = await service.deleteTransaction(id);
    if (err != null) return err;
    await _reloadQuietly();
    return null;
  }

  Future<String?> documentSupplierDebt(SupplierDebt debt) async {
    final service = _service;
    final actor = me;
    if (service == null || actor == null) return 'غير مصرح';
    final err = await service.documentSupplierDebt(debt, actor);
    if (err != null) return err;
    await _reloadQuietly();
    return null;
  }

  Future<String?> paySupplierDebt(SupplierDebt debt, double amount, {String note = ''}) async {
    final service = _service;
    final actor = me;
    if (service == null || actor == null) return 'غير مصرح';
    final err = await service.paySupplierDebt(debt, amount, actor, note: note);
    if (err != null) return err;
    await _reloadQuietly();
    return null;
  }

  Future<String?> confirmReceipt(ReceiptRecord receipt, double commissionAmount) async {
    final service = _service;
    final actor = me;
    if (service == null || actor == null) return 'غير مصرح';
    final err = await service.confirmReceipt(receipt, actor, commissionAmount);
    if (err != null) return err;
    await _reloadQuietly();
    return null;
  }

  Future<String?> disputeReceipt(ReceiptRecord receipt, String reason) async {
    final service = _service;
    final actor = me;
    if (service == null || actor == null) return 'غير مصرح';
    final err = await service.disputeReceipt(receipt, reason, actor);
    if (err != null) return err;
    await _reloadQuietly();
    return null;
  }

  Future<String?> payCommission(CommissionRecord commission) async {
    final service = _service;
    final actor = me;
    if (service == null || actor == null) return 'غير مصرح';
    final err = await service.payCommission(commission, actor);
    if (err != null) return err;
    await _reloadQuietly();
    return null;
  }

  Future<String?> cancelCommission(CommissionRecord commission) async {
    final service = _service;
    final actor = me;
    if (service == null || actor == null) return 'غير مصرح';
    final err = await service.cancelCommission(commission, actor);
    if (err != null) return err;
    await _reloadQuietly();
    return null;
  }

  @override
  void dispose() {
    _disposed = true;
    _stopAutoSync();
    WidgetsBinding.instance.removeObserver(this);
    _authSub?.cancel();
    super.dispose();
  }
}

class AccountantScope extends InheritedNotifier<AccountantController> {
  const AccountantScope({
    super.key,
    required AccountantController controller,
    required super.child,
  }) : super(notifier: controller);

  static AccountantController of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AccountantScope>();
    assert(scope != null, 'AccountantScope not found in context');
    return scope!.notifier!;
  }

  static AccountantController read(BuildContext context) {
    final scope = context.getInheritedWidgetOfExactType<AccountantScope>();
    assert(scope != null, 'AccountantScope not found in context');
    return scope!.notifier!;
  }
}
