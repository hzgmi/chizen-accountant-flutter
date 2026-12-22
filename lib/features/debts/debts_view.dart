import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../core/format.dart';
import '../../data/accountant_calc.dart';
import '../../data/models.dart';
import '../../state/accountant_controller.dart';
import '../../widgets/accountant_widgets.dart';
import '../../widgets/common.dart';
import '../ledger/transaction_form.dart';

class DebtsView extends StatefulWidget {
  const DebtsView({super.key});

  @override
  State<DebtsView> createState() => _DebtsViewState();
}

class _DebtsViewState extends State<DebtsView> {
  int _segment = 0;

  @override
  Widget build(BuildContext context) {
    final c = AccountantScope.of(context);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
      children: [
        const Text(
          'المديونيات',
          style: TextStyle(
            fontFamily: 'Tajawal',
            fontSize: 20,
            fontWeight: FontWeight.w900,
            color: Colors.white,
          ),
        ),
        const SizedBox(height: 3),
        const Text(
          'ديون الموردين المحسوبة من الطلبات + سلف ومديونيات الموظفين',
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
              child: _SegButton(
                label: '🏢 ديون الموردين (${c.supplierDebts.where((d) => d.remainingTotal > 0).length})',
                active: _segment == 0,
                onTap: () => setState(() => _segment = 0),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _SegButton(
                label: '👤 سلف الموظفين (${c.employees.where((e) => e.outstanding > 0.01).length})',
                active: _segment == 1,
                onTap: () => setState(() => _segment = 1),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (_segment == 0) ..._supplierSection(context, c) else ..._employeeSection(context, c),
      ],
    );
  }

  Future<void> _document(BuildContext context, SupplierDebt debt) async {
    final c = AccountantScope.read(context);
    final ok = await showConfirmDialog(
      context,
      title: 'توثيق دين المورد',
      message: 'توثيق مبلغ ${formatInt(debt.documentableReady)} ر.ي مستحق للمورد "${debt.supplierName}"؟\n\n'
          'سيتم إنشاء حركة "توثيق دين مورد" في السجل المالي، ولن يتكرر توثيق نفس الطلبات.',
      confirmLabel: 'توثيق الدين',
    );
    if (!ok || !context.mounted) return;
    final err = await c.documentSupplierDebt(debt);
    if (!context.mounted) return;
    showChzSnack(context, err ?? '✅ تم توثيق دين المورد', error: err != null);
  }

  Future<void> _pay(BuildContext context, SupplierDebt debt) async {
    final ok = await showChzDialog<bool>(
      context,
      title: '💸 تسجيل دفعة للمورد',
      maxWidth: 440,
      child: _SupplierPaymentForm(debt: debt),
    );
    if (!context.mounted || ok != true) return;
    showChzSnack(context, '✅ تم تسجيل الدفعة للمورد');
  }

  List<Widget> _supplierSection(BuildContext context, AccountantController c) {
    final debts = c.supplierDebts.where((d) => d.total > 0).toList();
    final readyRemaining = c.supplierDueReady;
    final totalRemaining = c.supplierDueTotal;
    final totalPaid = debts.fold(0.0, (a, d) => a + d.paidTotal);
    final waitingRemaining = totalRemaining - readyRemaining < 0
        ? 0.0
        : totalRemaining - readyRemaining;
    return [
      const InfoBanner(
        icon: Icons.info_outline_rounded,
        text: 'ديون الموردين تُحسب تلقائياً من الطلبات المسلّمة/المكتملة على أساس سعر التكلفة. المبلغ المستحق يصبح جاهزاً للتوثيق والسداد بعد 3 أيام من التسليم. لا يوجد إنشاء أو تعديل للموردين هنا — إدارة الموردين من لوحة الإدارة.',
      ),
      const SizedBox(height: 10),
      ResponsiveGrid(
        minItemWidth: 130,
        maxColumns: 4,
        spacing: 8,
        children: [
          _DebtStat(label: 'إجمالي غير المسدد', value: formatInt(totalRemaining), color: ChzColors.violet),
          _DebtStat(label: 'مستحق الآن', value: formatInt(readyRemaining), color: ChzColors.amberLight),
          _DebtStat(label: 'قيد الانتظار', value: formatInt(waitingRemaining), color: ChzColors.blueLight),
          _DebtStat(label: 'إجمالي المسدد', value: formatInt(totalPaid), color: ChzColors.greenLight),
        ],
      ),
      const SizedBox(height: 12),
      if (debts.isEmpty)
        const EmptyState(
          icon: '🏢',
          text: 'لا توجد ديون موردين حالياً — تظهر هنا تلقائياً عند وجود طلبات مسلّمة أو مكتملة.',
        )
      else
        for (final d in debts) _SupplierDebtCard(
          debt: d,
          onDocument: d.documentableReady > 0.5 ? () => _document(context, d) : null,
          onPay: d.remainingTotal > 0.5 ? () => _pay(context, d) : null,
        ),
    ];
  }

  List<Widget> _employeeSection(BuildContext context, AccountantController c) {
    final list = c.employees.where((e) => e.outstanding > 0.01).toList();
    final totalOutstanding = list.fold(0.0, (a, e) => a + e.outstanding);
    return [
      const InfoBanner(
        icon: Icons.info_outline_rounded,
        text: 'سلف الموظفين تُسجَّل من شاشة الموظفين أو الحركات المالية (سلفة/تقدمة)، وتُخفَّض تلقائياً عند تسجيل خصم أو دفعة أو راتب. الرصيد هنا هو صافي ما على الموظف.',
      ),
      const SizedBox(height: 10),
      ChzCard(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            const Icon(Icons.account_balance_wallet_rounded, color: ChzColors.redLight, size: 22),
            const SizedBox(width: 10),
            const Expanded(
              child: Text(
                'إجمالي السلف القائمة على الموظفين',
                style: TextStyle(
                  fontFamily: 'Tajawal',
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: ChzColors.violetSoft,
                ),
              ),
            ),
            Text(
              '${formatInt(totalOutstanding)} ر.ي',
              style: const TextStyle(
                fontFamily: 'Tajawal',
                fontSize: 16,
                fontWeight: FontWeight.w900,
                color: ChzColors.redLight,
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 12),
      if (list.isEmpty)
        const EmptyState(
          icon: '✅',
          text: 'لا توجد سلف أو مديونيات قائمة على الموظفين.',
        )
      else
        for (final e in list)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: ChzCard(
              padding: const EdgeInsets.all(13),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      CircleAvatar(
                        radius: 18,
                        backgroundColor: ChzColors.red.withValues(alpha: 0.18),
                        child: Text(
                          initialOf(e.name),
                          style: const TextStyle(
                            fontFamily: 'Tajawal',
                            fontSize: 13,
                            fontWeight: FontWeight.w900,
                            color: Colors.white,
                          ),
                        ),
                      ),
                      const SizedBox(width: 9),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              e.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontFamily: 'Tajawal',
                                fontSize: 13.5,
                                fontWeight: FontWeight.w900,
                                color: Colors.white,
                              ),
                            ),
                            Text(
                              roleDisplayName(e.user.role),
                              style: const TextStyle(
                                fontFamily: 'Tajawal',
                                fontSize: 10.5,
                                fontWeight: FontWeight.w600,
                                color: ChzColors.violet,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Text(
                        '${formatInt(e.outstanding)} ر.ي',
                        style: const TextStyle(
                          fontFamily: 'Tajawal',
                          fontSize: 14,
                          fontWeight: FontWeight.w900,
                          color: ChzColors.redLight,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'السلف: ${formatInt(e.advances)} ر.ي  •  الخصومات: ${formatInt(e.deductions)} ر.ي  •  المدفوع والرواتب: ${formatInt(e.paid + e.salary)} ر.ي',
                    style: const TextStyle(
                      fontFamily: 'Tajawal',
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: ChzColors.violetSoft,
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: GradientButton(
                          label: 'خصم من السلفة',
                          icon: Icons.remove_circle_outline_rounded,
                          gradient: ChzColors.redGradient,
                          fontSize: 12,
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          onPressed: () => _addEmployeeTx(context, e.uid, 'deduction'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: GradientButton(
                          label: 'تسجيل دفعة سداد',
                          icon: Icons.payments_rounded,
                          gradient: ChzColors.greenGradient,
                          fontSize: 12,
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          onPressed: () => _addEmployeeTx(context, e.uid, 'paid'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
    ];
  }

  Future<void> _addEmployeeTx(BuildContext context, String uid, String type) async {
    final ok = await showTransactionForm(
      context,
      presetType: type,
      presetUserId: uid,
      lockType: true,
      lockUser: true,
    );
    if (!context.mounted || ok != true) return;
    showChzSnack(context, '✅ تم حفظ حركة ${txDisplayLabel(type)}');
  }
}

class _SegButton extends StatelessWidget {
  const _SegButton({required this.label, required this.active, required this.onTap});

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

class _DebtStat extends StatelessWidget {
  const _DebtStat({required this.label, required this.value, required this.color});

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return ChzCard(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 11),
      radius: 13,
      child: Column(
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: TextStyle(
                fontFamily: 'Tajawal',
                fontSize: 15,
                fontWeight: FontWeight.w900,
                color: color,
              ),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontFamily: 'Tajawal',
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: ChzColors.violet,
            ),
          ),
        ],
      ),
    );
  }
}

class _SupplierDebtCard extends StatelessWidget {
  const _SupplierDebtCard({required this.debt, this.onDocument, this.onPay});

  final SupplierDebt debt;
  final VoidCallback? onDocument;
  final VoidCallback? onPay;

  @override
  Widget build(BuildContext context) {
    final readyRemaining = debt.remainingReady;
    final waiting = debt.remainingTotal - readyRemaining < 0
        ? 0.0
        : debt.remainingTotal - readyRemaining;
    final orders = debt.orders.values.toList()
      ..sort((a, b) {
        if (a.dueReady != b.dueReady) return a.dueReady ? -1 : 1;
        return b.daysLeft.compareTo(a.daysLeft);
      });
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: ChzCard(
        padding: const EdgeInsets.all(13),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: ChzColors.amber.withValues(alpha: 0.13),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: const Icon(Icons.storefront_rounded,
                      color: ChzColors.amberLight, size: 19),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        debt.supplierName.isNotEmpty ? debt.supplierName : 'مورد',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontFamily: 'Tajawal',
                          fontSize: 14,
                          fontWeight: FontWeight.w900,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${debt.supplierPhone.isNotEmpty ? '${debt.supplierPhone} • ' : ''}${debt.items} عنصر • ${orders.length} طلب${debt.documented ? ' • موثق جزئياً' : ''}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontFamily: 'Tajawal',
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                          color: ChzColors.violet,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      '${formatInt(debt.remainingTotal)} ر.ي',
                      style: const TextStyle(
                        fontFamily: 'Tajawal',
                        fontSize: 14.5,
                        fontWeight: FontWeight.w900,
                        color: ChzColors.amberLight,
                      ),
                    ),
                    const Text(
                      'المتبقي',
                      style: TextStyle(
                        fontFamily: 'Tajawal',
                        fontSize: 9.5,
                        fontWeight: FontWeight.w700,
                        color: ChzColors.violet,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: _TinyInfo(
                    label: 'مستحق الآن',
                    value: formatInt(readyRemaining),
                    color: ChzColors.greenLight,
                  ),
                ),
                Expanded(
                  child: _TinyInfo(
                    label: 'قيد الانتظار',
                    value: formatInt(waiting),
                    color: ChzColors.blueLight,
                  ),
                ),
                Expanded(
                  child: _TinyInfo(
                    label: 'إجمالي الدين',
                    value: formatInt(debt.total),
                    color: ChzColors.violetSoft,
                  ),
                ),
                Expanded(
                  child: _TinyInfo(
                    label: 'المسدد',
                    value: formatInt(debt.paidTotal),
                    color: ChzColors.greenLight,
                  ),
                ),
              ],
            ),
            if (orders.isNotEmpty) ...[
              const SizedBox(height: 9),
              Wrap(
                spacing: 5,
                runSpacing: 5,
                children: [
                  for (final o in orders.take(8))
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                      decoration: BoxDecoration(
                        color: (o.dueReady ? ChzColors.green : ChzColors.amber)
                            .withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(7),
                        border: Border.all(
                          color: (o.dueReady ? ChzColors.green : ChzColors.amber)
                              .withValues(alpha: 0.3),
                        ),
                      ),
                      child: Text(
                        '#${last6(o.orderId).toUpperCase()} • ${o.dueReady ? 'مستحق' : 'خلال ${o.daysLeft} يوم'}',
                        style: TextStyle(
                          fontFamily: 'Tajawal',
                          fontSize: 9.5,
                          fontWeight: FontWeight.w700,
                          color: o.dueReady ? ChzColors.greenLight : ChzColors.amberLight,
                        ),
                      ),
                    ),
                  if (orders.length > 8)
                    Text(
                      '+${orders.length - 8} طلب آخر',
                      style: const TextStyle(
                        fontFamily: 'Tajawal',
                        fontSize: 9.5,
                        fontWeight: FontWeight.w700,
                        color: ChzColors.violet,
                      ),
                    ),
                ],
              ),
            ],
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: GradientButton(
                    label: debt.documentableReady > 0.5
                        ? 'توثيق المستحق (${formatInt(debt.documentableReady)})'
                        : 'لا يوجد مستحق للتوثيق',
                    icon: Icons.verified_rounded,
                    gradient: ChzColors.goldGradient,
                    fontSize: 11.5,
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    onPressed: onDocument,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: GradientButton(
                    label: 'تسجيل دفعة',
                    icon: Icons.payments_rounded,
                    gradient: ChzColors.greenGradient,
                    fontSize: 12,
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    onPressed: onPay,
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

class _TinyInfo extends StatelessWidget {
  const _TinyInfo({required this.label, required this.value, required this.color});

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            value,
            style: TextStyle(
              fontFamily: 'Tajawal',
              fontSize: 12.5,
              fontWeight: FontWeight.w900,
              color: color,
            ),
          ),
        ),
        const SizedBox(height: 1),
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontFamily: 'Tajawal',
            fontSize: 9.5,
            fontWeight: FontWeight.w700,
            color: ChzColors.violet,
          ),
        ),
      ],
    );
  }
}

class _SupplierPaymentForm extends StatefulWidget {
  const _SupplierPaymentForm({required this.debt});

  final SupplierDebt debt;

  @override
  State<_SupplierPaymentForm> createState() => _SupplierPaymentFormState();
}

class _SupplierPaymentFormState extends State<_SupplierPaymentForm> {
  late final TextEditingController _amount;
  final TextEditingController _note = TextEditingController();
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final suggested = widget.debt.remainingReady > 0.5
        ? widget.debt.remainingReady
        : widget.debt.remainingTotal;
    _amount = TextEditingController(text: suggested.round().toString());
  }

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    final c = AccountantScope.read(context);
    final amount = double.tryParse(_amount.text.trim().replaceAll(',', '')) ?? 0;
    if (amount <= 0) {
      setState(() => _error = 'أدخل مبلغاً صحيحاً أكبر من صفر');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final err = await c.paySupplierDebt(widget.debt, amount, note: _note.text.trim());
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
    final d = widget.debt;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_error != null) InlineError(text: _error!),
        InfoBanner(
          icon: Icons.storefront_rounded,
          text: 'المورد: ${d.supplierName}\nالمتبقي عليه: ${formatInt(d.remainingTotal)} ر.ي • المستحق الآن: ${formatInt(d.remainingReady)} ر.ي',
        ),
        const SizedBox(height: 12),
        const Text('مبلغ الدفعة (ر.ي)', style: chzFieldLabel),
        const SizedBox(height: 6),
        TextField(
          controller: _amount,
          enabled: !_saving,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          textDirection: TextDirection.ltr,
          style: chzInputStyle,
          decoration: chzInput(hint: '0'),
        ),
        const SizedBox(height: 12),
        const Text('ملاحظة (اختياري)', style: chzFieldLabel),
        const SizedBox(height: 6),
        TextField(
          controller: _note,
          enabled: !_saving,
          style: chzInputStyle,
          decoration: chzInput(hint: 'مثال: دفعة نقدية / تحويل بنكي...'),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: TextButton(
                onPressed: _saving ? null : () => Navigator.of(context).pop(false),
                child: const Text(
                  'إلغاء',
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
                label: 'تسجيل الدفعة',
                icon: Icons.payments_rounded,
                gradient: ChzColors.greenGradient,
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
