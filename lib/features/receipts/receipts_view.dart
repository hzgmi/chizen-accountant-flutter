import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../core/format.dart';
import '../../data/accountant_calc.dart';
import '../../data/models.dart';
import '../../state/accountant_controller.dart';
import '../../widgets/accountant_widgets.dart';
import '../../widgets/common.dart';

class ReceiptsView extends StatefulWidget {
  const ReceiptsView({super.key});

  @override
  State<ReceiptsView> createState() => _ReceiptsViewState();
}

class _ReceiptsViewState extends State<ReceiptsView> {
  int _segment = 0;
  String _receiptFilter = 'pending_review';
  String _commissionFilter = 'all';

  Future<void> _confirmReceipt(BuildContext context, ReceiptRecord r) async {
    final c = AccountantScope.read(context);
    final rate = c.commissionRate;
    final catRate = c.catCommissionRate;
    final ok = await showConfirmDialog(
      context,
      title: 'تأكيد السند واستلام المبلغ',
      message: '${r.isCod ? 'تأكيد استلام مبلغ COD' : 'تأكيد سند الدفع'} بقيمة ${formatInt(r.total)} ر.ي'
          '${r.deliveryMgrName.isNotEmpty ? ' من المندوب ${r.deliveryMgrName}' : ''}؟\n\n'
          'سيتم:\n'
          '✅ إكمال الطلب #${r.orderRef}\n'
          '✅ اعتماد السند\n'
          '💰 احتساب النسب تلقائياً وظهورها للمحاسب فوراً:\n'
          '   • نسبة التوصيل ${formatInt(rate)} ر.ي للمندوب\n'
          '   • نسبة مدير القسم ${formatInt(catRate)}% من قيمة عناصر قسمه',
      confirmLabel: 'تأكيد السند',
    );
    if (!ok || !context.mounted) return;
    final err = await c.confirmReceipt(r, rate);
    if (!context.mounted) return;
    showChzSnack(context, err ?? '✅ تم تأكيد السند واحتساب النسب تلقائياً', error: err != null);
  }

  Future<void> _disputeReceipt(BuildContext context, ReceiptRecord r) async {
    final ok = await showChzDialog<bool>(
      context,
      title: '⚠️ الاعتراض على السند',
      maxWidth: 440,
      child: _DisputeForm(receipt: r),
    );
    if (!context.mounted || ok != true) return;
    showChzSnack(context, '✅ تم تسجيل الاعتراض على السند');
  }

  Future<void> _payCommission(BuildContext context, CommissionRecord cm) async {
    final c = AccountantScope.read(context);
    final ok = await showConfirmDialog(
      context,
      title: 'صرف النسبة',
      message: 'صرف ${cm.title} بمبلغ ${formatInt(cm.amount)} ر.ي'
          '${cm.employeeName.isNotEmpty ? ' للموظف ${cm.employeeName}' : ''}'
          '${cm.orderRef.isNotEmpty ? ' عن الطلب #${cm.orderRef}' : ''}؟\n\n'
          'سيتم تسجيلها كمصروف مدفوع في الحركات المالية،\n'
          'وتُحوَّل من «نسب مستحقة» إلى «نسب مصروفة»، فينخفض مركز الموظف (الزيادة له) بمقدار ${formatInt(cm.amount)} ر.ي.',
      confirmLabel: 'صرف النسبة',
    );
    if (!ok || !context.mounted) return;
    final err = await c.payCommission(cm);
    if (!context.mounted) return;
    showChzSnack(context, err ?? '✅ تم صرف النسبة', error: err != null);
  }

  Future<void> _cancelCommission(BuildContext context, CommissionRecord cm) async {
    final c = AccountantScope.read(context);
    final ok = await showConfirmDialog(
      context,
      title: 'إلغاء النسبة',
      message: 'إلغاء ${cm.title} بمبلغ ${formatInt(cm.amount)} ر.ي؟',
      confirmLabel: 'إلغاء النسبة',
      danger: true,
    );
    if (!ok || !context.mounted) return;
    final err = await c.cancelCommission(cm);
    if (!context.mounted) return;
    showChzSnack(context, err ?? '✅ تم إلغاء النسبة', error: err != null);
  }

  @override
  Widget build(BuildContext context) {
    final c = AccountantScope.of(context);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
      children: [
        const Text(
          'السندات والنسب',
          style: TextStyle(
            fontFamily: 'Tajawal',
            fontSize: 20,
            fontWeight: FontWeight.w900,
            color: Colors.white,
          ),
        ),
        const SizedBox(height: 3),
        const Text(
          'مراجعة سندات التحصيل والدفع وتأكيدها، ومتابعة «النسب» المستحقة للموظفين وصرفها',
          style: TextStyle(
            fontFamily: 'Tajawal',
            fontSize: 11.5,
            color: ChzColors.violet,
            height: 1.5,
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _SegTab(
                label: '📄 السندات (${c.pendingReceiptsCount} معلق)',
                active: _segment == 0,
                onTap: () => setState(() => _segment = 0),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _SegTab(
                label: '💰 النسب (${c.commissions.where((x) => x.isUnpaid).length} مستحقة)',
                active: _segment == 1,
                onTap: () => setState(() => _segment = 1),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (_segment == 0) ..._receipts(context, c) else ..._commissions(context, c),
      ],
    );
  }

  List<Widget> _receipts(BuildContext context, AccountantController c) {
    final pending = c.receipts.where((r) => r.status == 'pending_review').toList();
    final confirmed = c.receipts.where((r) => r.status == 'confirmed').toList();
    final disputed = c.receipts.where((r) => r.status == 'disputed').toList();
    final List<ReceiptRecord> list;
    switch (_receiptFilter) {
      case 'pending_review':
        list = pending;
        break;
      case 'confirmed':
        list = confirmed;
        break;
      case 'disputed':
        list = disputed;
        break;
      default:
        list = c.receipts;
    }
    final pendingTotal = pending.fold(0.0, (a, r) => a + r.total);
    return [
      const InfoBanner(
        icon: Icons.info_outline_rounded,
        text: 'تأكيد السند يُكمل الطلب المرتبط به تلقائياً، ثم تُحتسب «النسب» فوراً وتظهر للمحاسب: نسبة توصيل ثابتة للمندوب + نسبة مدير القسم من قيمة عناصر قسمه في الطلب. الاعتراض يُبلغ المندوب ويسجّل السبب على السند.',
      ),
      const SizedBox(height: 10),
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            _FilterChip(
              label: 'بانتظار المراجعة (${pending.length})',
              active: _receiptFilter == 'pending_review',
              onTap: () => setState(() => _receiptFilter = 'pending_review'),
            ),
            _FilterChip(
              label: 'مؤكدة (${confirmed.length})',
              active: _receiptFilter == 'confirmed',
              onTap: () => setState(() => _receiptFilter = 'confirmed'),
            ),
            _FilterChip(
              label: 'معترض عليها (${disputed.length})',
              active: _receiptFilter == 'disputed',
              onTap: () => setState(() => _receiptFilter = 'disputed'),
            ),
            _FilterChip(
              label: 'الكل (${c.receipts.length})',
              active: _receiptFilter == 'all',
              onTap: () => setState(() => _receiptFilter = 'all'),
            ),
          ],
        ),
      ),
      if (pending.isNotEmpty) ...[
        const SizedBox(height: 10),
        ChzCard(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
          child: Row(
            children: [
              const Icon(Icons.pending_actions_rounded, color: ChzColors.amberLight, size: 20),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  '${pending.length} سند بانتظار المراجعة — إجمالي ${formatInt(pendingTotal)} ر.ي',
                  style: const TextStyle(
                    fontFamily: 'Tajawal',
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: ChzColors.amberLight,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
      const SizedBox(height: 12),
      if (list.isEmpty)
        const EmptyState(
          icon: '📄',
          text: 'لا توجد سندات في هذا التصنيف.',
        )
      else
        for (final r in list)
          _ReceiptCard(
            receipt: r,
            onConfirm: r.status == 'pending_review' ? () => _confirmReceipt(context, r) : null,
            onDispute: r.status == 'pending_review' ? () => _disputeReceipt(context, r) : null,
          ),
    ];
  }

  List<Widget> _commissions(BuildContext context, AccountantController c) {
    final unpaid = c.commissions.where((x) => x.isUnpaid).toList();
    final paid = c.commissions.where((x) => x.isPaid).toList();
    final cancelled = c.commissions.where((x) => x.isCancelled).toList();
    final List<CommissionRecord> list;
    switch (_commissionFilter) {
      case 'unpaid':
        list = unpaid;
        break;
      case 'paid':
        list = paid;
        break;
      case 'cancelled':
        list = cancelled;
        break;
      default:
        list = c.commissions;
    }
    final unpaidTotal = unpaid.fold(0.0, (a, x) => a + x.amount);
    final paidTotal = paid.fold(0.0, (a, x) => a + x.amount);
    return [
      const InfoBanner(
        icon: Icons.info_outline_rounded,
        text: '«النسب» تُنشأ تلقائياً بمجرد تسليم/اكتمال الطلب: نسبة توصيل ثابتة للمندوب + نسبة مدير القسم من قيمة عناصر قسمه. تُعتبر مصروفاً على التطبيق عند استحقاقها ولا تُحتسب مرة ثانية عند صرفها؛ عند الصرف تُسجَّل كدفعة للموظف وتُخصم من مركزه تلقائياً.',
      ),
      const SizedBox(height: 10),
      Row(
        children: [
          Expanded(
            child: ChzCard(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
              child: Column(
                children: [
                  Text(
                    '${formatInt(unpaidTotal)} ر.ي',
                    style: const TextStyle(
                      fontFamily: 'Tajawal',
                      fontSize: 15,
                      fontWeight: FontWeight.w900,
                      color: ChzColors.amberLight,
                    ),
                  ),
                  const SizedBox(height: 2),
                  const Text(
                    'نسب مستحقة',
                    style: TextStyle(
                      fontFamily: 'Tajawal',
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: ChzColors.violet,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: ChzCard(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
              child: Column(
                children: [
                  Text(
                    '${formatInt(paidTotal)} ر.ي',
                    style: const TextStyle(
                      fontFamily: 'Tajawal',
                      fontSize: 15,
                      fontWeight: FontWeight.w900,
                      color: ChzColors.greenLight,
                    ),
                  ),
                  const SizedBox(height: 2),
                  const Text(
                    'نسب مصروفة',
                    style: TextStyle(
                      fontFamily: 'Tajawal',
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: ChzColors.violet,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
      const SizedBox(height: 10),
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            _FilterChip(
              label: 'الكل (${c.commissions.length})',
              active: _commissionFilter == 'all',
              onTap: () => setState(() => _commissionFilter = 'all'),
            ),
            _FilterChip(
              label: 'مستحقة (${unpaid.length})',
              active: _commissionFilter == 'unpaid',
              onTap: () => setState(() => _commissionFilter = 'unpaid'),
            ),
            _FilterChip(
              label: 'مصروفة (${paid.length})',
              active: _commissionFilter == 'paid',
              onTap: () => setState(() => _commissionFilter = 'paid'),
            ),
            _FilterChip(
              label: 'ملغاة (${cancelled.length})',
              active: _commissionFilter == 'cancelled',
              onTap: () => setState(() => _commissionFilter = 'cancelled'),
            ),
          ],
        ),
      ),
      const SizedBox(height: 10),
      if (list.isEmpty)
        const EmptyState(
          icon: '💰',
          text: 'لا توجد نسب في هذا التصنيف.',
        )
      else
        for (final cm in list)
          _CommissionCard(
            cm: cm,
            onPay: cm.isUnpaid ? () => _payCommission(context, cm) : null,
            onCancel: cm.isUnpaid ? () => _cancelCommission(context, cm) : null,
          ),
    ];
  }
}

class _SegTab extends StatelessWidget {
  const _SegTab({required this.label, required this.active, required this.onTap});

  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(12);
    return Material(
      color: Colors.transparent,
      borderRadius: radius,
      clipBehavior: Clip.antiAlias,
      child: Ink(
        decoration: BoxDecoration(
          gradient: active ? ChzColors.brandGradient : null,
          color: active ? null : const Color(0x149B4DFF),
          borderRadius: radius,
          border: Border.all(color: active ? Colors.transparent : ChzColors.border),
        ),
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 11),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                style: TextStyle(
                  fontFamily: 'Tajawal',
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                  color: active ? Colors.white : ChzColors.violet,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({required this.label, required this.active, required this.onTap});

  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsetsDirectional.only(end: 6),
      child: ChipPill(label: label, active: active, onTap: onTap),
    );
  }
}

class _ReceiptCard extends StatelessWidget {
  const _ReceiptCard({required this.receipt, this.onConfirm, this.onDispute});

  final ReceiptRecord receipt;
  final VoidCallback? onConfirm;
  final VoidCallback? onDispute;

  @override
  Widget build(BuildContext context) {
    final r = receipt;
    final amountColor = r.isCod ? ChzColors.amberLight : ChzColors.greenLight;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: ChzCard(
        padding: const EdgeInsets.all(13),
        borderColor: r.status == 'pending_review'
            ? const Color(0x66F59E0B)
            : (r.status == 'confirmed' ? const Color(0x5522C55E) : const Color(0x55EF4444)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: amountColor.withValues(alpha: 0.13),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Icon(Icons.receipt_long_rounded, color: amountColor, size: 19),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'طلب #${r.orderRef} — ${r.deliveryMgrName.isNotEmpty ? r.deliveryMgrName : 'مندوب غير محدد'}',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontFamily: 'Tajawal',
                          fontSize: 13,
                          fontWeight: FontWeight.w900,
                          color: Colors.white,
                          height: 1.4,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'العميل: ${r.customerName.isNotEmpty ? r.customerName : 'غير محدد'} • ${formatDateTime(r.sentAt)}',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontFamily: 'Tajawal',
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                          color: ChzColors.violet,
                          height: 1.5,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 5,
                        runSpacing: 5,
                        children: [
                          ToneBadge(
                            label: r.isCod ? 'تحصيل COD' : 'سند دفع',
                            tone: r.isCod ? 'amber' : 'green',
                          ),
                          ToneBadge(label: r.statusLabel, tone: r.statusTone),
                          if (r.status == 'confirmed' && r.commissionAmount > 0)
                            ToneBadge(
                              label: 'نسبة ${formatInt(r.commissionAmount)} ر.ي',
                              tone: 'violet',
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '${formatInt(r.total)} ر.ي',
                  style: TextStyle(
                    fontFamily: 'Tajawal',
                    fontSize: 14.5,
                    fontWeight: FontWeight.w900,
                    color: amountColor,
                  ),
                ),
              ],
            ),
            if (r.status == 'disputed' && r.disputeReason.isNotEmpty) ...[
              const SizedBox(height: 9),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                decoration: BoxDecoration(
                  color: ChzColors.red.withValues(alpha: 0.09),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: ChzColors.red.withValues(alpha: 0.28)),
                ),
                child: Text(
                  'سبب الاعتراض: ${r.disputeReason}',
                  style: const TextStyle(
                    fontFamily: 'Tajawal',
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: ChzColors.redLight,
                    height: 1.5,
                  ),
                ),
              ),
            ],
            if (r.status == 'confirmed' &&
                (r.confirmedByName.isNotEmpty || r.confirmedAt != null)) ...[
              const SizedBox(height: 8),
              Text(
                'أكّده: ${r.confirmedByName.isNotEmpty ? r.confirmedByName : 'المحاسب'} • ${formatDateTime(r.confirmedAt)}',
                style: const TextStyle(
                  fontFamily: 'Tajawal',
                  fontSize: 10.5,
                  fontWeight: FontWeight.w600,
                  color: ChzColors.violet,
                ),
              ),
            ],
            const SizedBox(height: 10),
            Row(
              children: [
                if (r.imageUrl.isNotEmpty) ...[
                  Expanded(
                    child: GradientButton(
                      label: 'عرض صورة السند',
                      icon: Icons.image_rounded,
                      gradient: ChzColors.blueGradient,
                      fontSize: 11.5,
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      onPressed: () => showReceiptViewer(context, r.imageUrl),
                    ),
                  ),
                  if (onConfirm != null || onDispute != null) const SizedBox(width: 8),
                ],
                if (onConfirm != null)
                  Expanded(
                    child: GradientButton(
                      label: 'تأكيد واستلام',
                      icon: Icons.check_circle_rounded,
                      gradient: ChzColors.greenGradient,
                      fontSize: 11.5,
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      onPressed: onConfirm,
                    ),
                  ),
                if (onConfirm != null && onDispute != null) const SizedBox(width: 8),
                if (onDispute != null)
                  Expanded(
                    child: GradientButton(
                      label: 'اعتراض',
                      icon: Icons.report_problem_rounded,
                      gradient: ChzColors.redGradient,
                      fontSize: 11.5,
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      onPressed: onDispute,
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _CommissionCard extends StatelessWidget {
  const _CommissionCard({required this.cm, this.onPay, this.onCancel});

  final CommissionRecord cm;
  final VoidCallback? onPay;
  final VoidCallback? onCancel;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: ChzCard(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: ChzColors.green.withValues(alpha: 0.13),
                borderRadius: BorderRadius.circular(11),
              ),
              child: const Icon(Icons.savings_rounded, color: ChzColors.greenLight, size: 19),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${cm.title} — ${cm.employeeName.isNotEmpty ? cm.employeeName : 'موظف'}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontFamily: 'Tajawal',
                      fontSize: 12.5,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '${cm.orderRef.isNotEmpty ? 'طلب #${cm.orderRef} • ' : ''}${roleDisplayName(cm.employeeRole)} • ${formatDateTime(cm.isPaid ? (cm.paidAt ?? cm.earnedAt) : cm.earnedAt)}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontFamily: 'Tajawal',
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                      color: ChzColors.violet,
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 5,
                    runSpacing: 4,
                    children: [
                      ToneBadge(label: cm.statusLabel, tone: cm.statusTone),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  '${formatInt(cm.amount)} ر.ي',
                  style: TextStyle(
                    fontFamily: 'Tajawal',
                    fontSize: 13.5,
                    fontWeight: FontWeight.w900,
                    color: cm.isCancelled ? ChzColors.violet : ChzColors.greenLight,
                    decoration: cm.isCancelled ? TextDecoration.lineThrough : null,
                  ),
                ),
                if (onPay != null) ...[
                  const SizedBox(height: 6),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ChzIconButton(
                        icon: Icons.payments_rounded,
                        size: 32,
                        iconSize: 16,
                        tooltip: 'صرف النسبة',
                        color: ChzColors.greenLight,
                        background: const Color(0x2622C55E),
                        borderColor: const Color(0x5522C55E),
                        onTap: onPay,
                      ),
                      if (onCancel != null) ...[
                        const SizedBox(width: 5),
                        ChzIconButton(
                          icon: Icons.close_rounded,
                          size: 32,
                          iconSize: 16,
                          tooltip: 'إلغاء النسبة',
                          color: ChzColors.redLight,
                          background: const Color(0x26EF4444),
                          borderColor: const Color(0x55EF4444),
                          onTap: onCancel,
                        ),
                      ],
                    ],
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _DisputeForm extends StatefulWidget {
  const _DisputeForm({required this.receipt});

  final ReceiptRecord receipt;

  @override
  State<_DisputeForm> createState() => _DisputeFormState();
}

class _DisputeFormState extends State<_DisputeForm> {
  final TextEditingController _reason = TextEditingController();
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    final reason = _reason.text.trim();
    if (reason.isEmpty) {
      setState(() => _error = 'اكتب سبب الاعتراض على السند');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final c = AccountantScope.read(context);
    final err = await c.disputeReceipt(widget.receipt, reason);
    if (!mounted) return;
    if (err != null) {
      setState(() {
        _saving = false;
        _error = err;
      });
      return;
    }
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.receipt;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_error != null) InlineError(text: _error!),
        InfoBanner(
          icon: Icons.receipt_long_rounded,
          text: 'طلب #${r.orderRef} — ${r.deliveryMgrName.isNotEmpty ? r.deliveryMgrName : 'مندوب غير محدد'} — ${formatInt(r.total)} ر.ي',
        ),
        const SizedBox(height: 12),
        const Text('سبب الاعتراض', style: chzFieldLabel),
        const SizedBox(height: 6),
        TextField(
          controller: _reason,
          enabled: !_saving,
          maxLines: 3,
          style: chzInputStyle,
          decoration: chzInput(hint: 'مثال: المبلغ المستلم أقل من قيمة السند...'),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: TextButton(
                onPressed: _saving ? null : () => Navigator.of(context).pop(false),
                child: const Text(
                  'رجوع',
                  style: TextStyle(
                    fontFamily: 'Tajawal',
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: ChzColors.violet,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              flex: 2,
              child: GradientButton(
                label: 'تسجيل الاعتراض',
                icon: Icons.report_problem_rounded,
                gradient: ChzColors.redGradient,
                expand: true,
                busy: _saving,
                onPressed: _saving ? null : _save,
              ),
            ),
          ],
        ),
      ],
    );
  }
}
