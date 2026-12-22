import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../core/format.dart';
import '../../data/accountant_calc.dart';
import '../../data/models.dart';
import '../../state/accountant_controller.dart';
import '../../widgets/accountant_widgets.dart';
import '../../widgets/common.dart';
import '../ledger/transaction_form.dart';

Future<void> _addForEmployee(BuildContext context, String uid, String type) async {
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

class EmployeesView extends StatefulWidget {
  const EmployeesView({super.key});

  @override
  State<EmployeesView> createState() => _EmployeesViewState();
}

class _EmployeesViewState extends State<EmployeesView> {
  final TextEditingController _search = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = AccountantScope.of(context);
    final all = c.employees;
    final q = _query.trim().toLowerCase();
    final list = q.isEmpty
        ? all
        : all.where((e) {
            return e.name.toLowerCase().contains(q) ||
                e.user.phone.toLowerCase().contains(q) ||
                roleDisplayName(e.user.role).toLowerCase().contains(q) ||
                e.user.role.toLowerCase().contains(q);
          }).toList();
    final totalAdvances = all
        .where((e) => e.outstanding > 0)
        .fold(0.0, (a, e) => a + e.outstanding);
    final totalPendingCommissions =
        all.fold(0.0, (a, e) => a + e.commissionsPending);
    final totalPayroll = all.fold(0.0, (a, e) => a + e.staffExpense);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
      children: [
        const Text(
          'الموظفون والعمال',
          style: TextStyle(
            fontFamily: 'Tajawal',
            fontSize: 20,
            fontWeight: FontWeight.w900,
            color: Colors.white,
          ),
        ),
        const SizedBox(height: 3),
        const Text(
          'السلف والخصومات والرواتب والعمولات لكل موظف — اضغط على الموظف لعرض كشف حسابه الكامل',
          style: TextStyle(
            fontFamily: 'Tajawal',
            fontSize: 11.5,
            color: ChzColors.violet,
            height: 1.5,
          ),
        ),
        const SizedBox(height: 12),
        const InfoBanner(
          icon: Icons.info_outline_rounded,
          text: 'حسابات الدخول للموظفين (إنشاء/تعديل/حذف) تُدار من لوحة الإدارة العامة بواسطة المدير العام. هنا يُسجَّل الجانب المالي فقط: السلف، الخصومات، الرواتب، الدفعات، والعمولات.',
        ),
        const SizedBox(height: 12),
        ResponsiveGrid(
          minItemWidth: 120,
          maxColumns: 4,
          spacing: 8,
          children: [
            _StatBox(label: 'الموظفون', value: '${all.length}', color: ChzColors.violet),
            _StatBox(
              label: 'سلف قائمة',
              value: formatInt(totalAdvances),
              color: ChzColors.redLight,
            ),
            _StatBox(
              label: 'رواتب ومدفوعات',
              value: formatInt(totalPayroll),
              color: ChzColors.blueLight,
            ),
            _StatBox(
              label: 'عمولات مستحقة',
              value: formatInt(totalPendingCommissions),
              color: ChzColors.greenLight,
            ),
          ],
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _search,
          style: chzInputStyle,
          decoration: chzInput(
            hint: '🔍 ابحث باسم الموظف أو الدور أو الهاتف...',
            prefixIcon: const Padding(
              padding: EdgeInsetsDirectional.only(start: 12, end: 6),
              child: Icon(Icons.search_rounded, size: 18, color: ChzColors.violet),
            ),
            suffixIcon: _query.isEmpty
                ? null
                : IconButton(
                    onPressed: () {
                      _search.clear();
                      setState(() => _query = '');
                    },
                    icon: const Icon(Icons.close_rounded, size: 17, color: ChzColors.violet),
                  ),
          ),
          onChanged: (v) => setState(() => _query = v),
        ),
        const SizedBox(height: 12),
        if (list.isEmpty)
          const EmptyState(
            icon: '👥',
            text: 'لا يوجد موظفون مطابقون للبحث.',
          )
        else
          for (final e in list) _EmployeeCard(emp: e),
      ],
    );
  }
}

class _StatBox extends StatelessWidget {
  const _StatBox({required this.label, required this.value, required this.color});

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return ChzCard(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
      radius: 14,
      child: Column(
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: TextStyle(
                fontFamily: 'Tajawal',
                fontSize: 17,
                fontWeight: FontWeight.w900,
                color: color,
              ),
            ),
          ),
          const SizedBox(height: 3),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontFamily: 'Tajawal',
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              color: ChzColors.violet,
            ),
          ),
        ],
      ),
    );
  }
}

class _EmployeeCard extends StatelessWidget {
  const _EmployeeCard({required this.emp});

  final EmployeeAccount emp;

  @override
  Widget build(BuildContext context) {
    final owes = emp.outstanding > 0.01;
    final overpaid = emp.outstanding < -0.01;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => showModalBottomSheet<void>(
            context: context,
            isScrollControlled: true,
            backgroundColor: Colors.transparent,
            builder: (_) => _EmployeeSheet(uid: emp.uid, fallback: emp),
          ),
          child: ChzCard(
            padding: const EdgeInsets.all(13),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      radius: 20,
                      backgroundColor: ChzColors.purple.withValues(alpha: 0.28),
                      child: Text(
                        initialOf(emp.name),
                        style: const TextStyle(
                          fontFamily: 'Tajawal',
                          fontSize: 15,
                          fontWeight: FontWeight.w900,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            emp.name,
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
                            '${roleDisplayName(emp.user.role)}${emp.user.phone.isNotEmpty ? ' • ${emp.user.phone}' : ''}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontFamily: 'Tajawal',
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: ChzColors.violet,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (owes)
                      ToneBadge(
                        label: 'عليه ${formatInt(emp.outstanding)} ر.ي',
                        tone: 'red',
                      )
                    else if (overpaid)
                      ToneBadge(
                        label: 'مدفوع زيادة ${formatInt(emp.outstanding.abs())}',
                        tone: 'blue',
                      )
                    else
                      const ToneBadge(label: 'لا سلف قائمة', tone: 'green'),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: _MiniCol(
                        label: 'سلف',
                        value: formatInt(emp.advances),
                        color: ChzColors.amberLight,
                      ),
                    ),
                    Expanded(
                      child: _MiniCol(
                        label: 'خصومات',
                        value: formatInt(emp.deductions),
                        color: ChzColors.redLight,
                      ),
                    ),
                    Expanded(
                      child: _MiniCol(
                        label: 'رواتب ومدفوعات',
                        value: formatInt(emp.staffExpense),
                        color: ChzColors.greenLight,
                      ),
                    ),
                    Expanded(
                      child: _MiniCol(
                        label: 'عمولات مستحقة',
                        value: formatInt(emp.commissionsPending),
                        color: ChzColors.blueLight,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    _QuickChip(
                      label: 'سلفة',
                      icon: Icons.handshake_rounded,
                      color: ChzColors.amberLight,
                      onTap: () => _addForEmployee(context, emp.uid, 'advance'),
                    ),
                    _QuickChip(
                      label: 'راتب',
                      icon: Icons.badge_rounded,
                      color: ChzColors.cyan,
                      onTap: () => _addForEmployee(context, emp.uid, 'salary'),
                    ),
                    _QuickChip(
                      label: 'خصم',
                      icon: Icons.remove_circle_outline_rounded,
                      color: ChzColors.redLight,
                      onTap: () => _addForEmployee(context, emp.uid, 'deduction'),
                    ),
                    _QuickChip(
                      label: 'دفعة',
                      icon: Icons.payments_rounded,
                      color: ChzColors.greenLight,
                      onTap: () => _addForEmployee(context, emp.uid, 'paid'),
                    ),
                    _QuickChip(
                      label: 'كشف الحساب',
                      icon: Icons.receipt_long_rounded,
                      color: ChzColors.violet,
                      onTap: () => showModalBottomSheet<void>(
                        context: context,
                        isScrollControlled: true,
                        backgroundColor: Colors.transparent,
                        builder: (_) => _EmployeeSheet(uid: emp.uid, fallback: emp),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MiniCol extends StatelessWidget {
  const _MiniCol({required this.label, required this.value, required this.color});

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
              fontSize: 13,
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
            fontSize: 9.5,
            fontWeight: FontWeight.w700,
            color: ChzColors.violet,
          ),
        ),
      ],
    );
  }
}

class _QuickChip extends StatelessWidget {
  const _QuickChip({
    required this.label,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: color.withValues(alpha: 0.1),
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: color.withValues(alpha: 0.3)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 14, color: color),
              const SizedBox(width: 5),
              Text(
                label,
                style: TextStyle(
                  fontFamily: 'Tajawal',
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                  color: color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmployeeSheet extends StatelessWidget {
  const _EmployeeSheet({required this.uid, required this.fallback});

  final String uid;
  final EmployeeAccount fallback;

  Future<void> _payCommission(BuildContext context, CommissionRecord cm) async {
    final c = AccountantScope.read(context);
    final ok = await showConfirmDialog(
      context,
      title: 'صرف العمولة',
      message: 'صرف عمولة ${cm.title} بمبلغ ${formatInt(cm.amount)} ر.ي'
          '${cm.orderRef.isNotEmpty ? ' عن الطلب #${cm.orderRef}' : ''}؟\n\n'
          'سيتم تسجيلها كمصروف مدفوع في الحركات المالية.',
      confirmLabel: 'صرف العمولة',
    );
    if (!ok || !context.mounted) return;
    final err = await c.payCommission(cm);
    if (!context.mounted) return;
    showChzSnack(context, err ?? '✅ تم صرف العمولة', error: err != null);
  }

  Future<void> _cancelCommission(BuildContext context, CommissionRecord cm) async {
    final c = AccountantScope.read(context);
    final ok = await showConfirmDialog(
      context,
      title: 'إلغاء العمولة',
      message: 'إلغاء عمولة ${cm.title} بمبلغ ${formatInt(cm.amount)} ر.ي؟',
      confirmLabel: 'إلغاء العمولة',
      danger: true,
    );
    if (!ok || !context.mounted) return;
    final err = await c.cancelCommission(cm);
    if (!context.mounted) return;
    showChzSnack(context, err ?? '✅ تم إلغاء العمولة', error: err != null);
  }

  @override
  Widget build(BuildContext context) {
    final c = AccountantScope.of(context);
    EmployeeAccount emp = fallback;
    for (final e in c.employees) {
      if (e.uid == uid) {
        emp = e;
        break;
      }
    }
    final txs = c.transactions
        .where((t) => t.userId == uid && t.userRole != 'supplier')
        .toList();
    final cms = c.commissions.where((x) => x.employeeId == uid).toList();
    final maxH = MediaQuery.of(context).size.height * 0.9;
    final owes = emp.outstanding > 0.01;
    return Container(
      height: maxH,
      decoration: const BoxDecoration(
        gradient: ChzColors.cardGradient,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        border: Border(top: BorderSide(color: ChzColors.border)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          children: [
            const SizedBox(height: 10),
            Container(
              width: 42,
              height: 4,
              decoration: BoxDecoration(
                color: ChzColors.violet.withValues(alpha: 0.35),
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 10, 8),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 22,
                    backgroundColor: ChzColors.purple.withValues(alpha: 0.28),
                    child: Text(
                      initialOf(emp.name),
                      style: const TextStyle(
                        fontFamily: 'Tajawal',
                        fontSize: 17,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          emp.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontFamily: 'Tajawal',
                            fontSize: 16,
                            fontWeight: FontWeight.w900,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${roleDisplayName(emp.user.role)}${emp.user.phone.isNotEmpty ? ' • ${emp.user.phone}' : ''}${emp.user.email.isNotEmpty ? ' • ${emp.user.email}' : ''}',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontFamily: 'Tajawal',
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: ChzColors.violet,
                          ),
                        ),
                      ],
                    ),
                  ),
                  ChzIconButton(
                    icon: Icons.close_rounded,
                    tooltip: 'إغلاق',
                    onTap: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
                children: [
                  ChzCard(
                    padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
                    child: Column(
                      children: [
                        SummaryLine(
                          label: 'السلف / التقدمات',
                          value: '${formatInt(emp.advances)} ر.ي',
                          valueColor: ChzColors.amberLight,
                        ),
                        SummaryLine(
                          label: 'الخصومات',
                          value: '${formatInt(emp.deductions)} ر.ي',
                          valueColor: ChzColors.redLight,
                        ),
                        SummaryLine(
                          label: 'الرواتب المدفوعة',
                          value: '${formatInt(emp.salary)} ر.ي',
                          valueColor: ChzColors.cyan,
                        ),
                        SummaryLine(
                          label: 'دفعات ومدفوعات أخرى',
                          value: '${formatInt(emp.paid)} ر.ي',
                          valueColor: ChzColors.greenLight,
                        ),
                        SummaryLine(
                          label: 'مصروفات مسجلة باسمه',
                          value: '${formatInt(emp.expenses)} ر.ي',
                        ),
                        SummaryLine(
                          label: 'صافي المستحق على الموظف',
                          value: owes
                              ? '${formatInt(emp.outstanding)} ر.ي'
                              : (emp.outstanding < -0.01
                                  ? 'مدفوع له زيادة ${formatInt(emp.outstanding.abs())} ر.ي'
                                  : '0 ر.ي'),
                          bold: true,
                          dividerBefore: true,
                          valueColor: owes ? ChzColors.redLight : ChzColors.greenLight,
                        ),
                        SummaryLine(
                          label: 'عمولات مستحقة (غير مصروفة)',
                          value: '${formatInt(emp.commissionsPending)} ر.ي',
                          valueColor: ChzColors.amberLight,
                        ),
                        SummaryLine(
                          label: 'عمولات مصروفة',
                          value: '${formatInt(emp.commissionsPaid)} ر.ي',
                          valueColor: ChzColors.greenLight,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      GradientButton(
                        label: 'سلفة',
                        icon: Icons.handshake_rounded,
                        gradient: ChzColors.goldGradient,
                        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
                        onPressed: () => _addForEmployee(context, uid, 'advance'),
                      ),
                      GradientButton(
                        label: 'راتب',
                        icon: Icons.badge_rounded,
                        gradient: ChzColors.blueGradient,
                        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
                        onPressed: () => _addForEmployee(context, uid, 'salary'),
                      ),
                      GradientButton(
                        label: 'خصم',
                        icon: Icons.remove_circle_outline_rounded,
                        gradient: ChzColors.redGradient,
                        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
                        onPressed: () => _addForEmployee(context, uid, 'deduction'),
                      ),
                      GradientButton(
                        label: 'دفعة',
                        icon: Icons.payments_rounded,
                        gradient: ChzColors.greenGradient,
                        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
                        onPressed: () => _addForEmployee(context, uid, 'paid'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  SectionTitle('سجل العمولات (${cms.length})'),
                  const SizedBox(height: 8),
                  if (cms.isEmpty)
                    const EmptyState(
                      icon: '💰',
                      text: 'لا توجد عمولات مسجلة لهذا الموظف.',
                      padding: EdgeInsets.symmetric(vertical: 18),
                    )
                  else
                    for (final cm in cms) _CommissionRow(
                      cm: cm,
                      onPay: cm.isUnpaid ? () => _payCommission(context, cm) : null,
                      onCancel: cm.isUnpaid ? () => _cancelCommission(context, cm) : null,
                    ),
                  const SizedBox(height: 16),
                  SectionTitle('سجل الحركات المالية (${txs.length})'),
                  const SizedBox(height: 8),
                  if (txs.isEmpty)
                    const EmptyState(
                      icon: '🧾',
                      text: 'لا توجد حركات مالية لهذا الموظف.',
                      padding: EdgeInsets.symmetric(vertical: 18),
                    )
                  else
                    for (final t in txs) TransactionCard(tx: t, showUser: false),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CommissionRow extends StatelessWidget {
  const _CommissionRow({required this.cm, this.onPay, this.onCancel});

  final CommissionRecord cm;
  final VoidCallback? onPay;
  final VoidCallback? onCancel;

  @override
  Widget build(BuildContext context) {
    return ChzCard(
      padding: const EdgeInsets.all(11),
      radius: 13,
      margin: const EdgeInsets.only(bottom: 7),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: const Color(0x3322C55E),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(Icons.savings_rounded, size: 17, color: ChzColors.greenLight),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${cm.title}${cm.orderRef.isNotEmpty ? ' — طلب #${cm.orderRef}' : ''}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: 'Tajawal',
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 3),
                Row(
                  children: [
                    ToneBadge(label: cm.statusLabel, tone: cm.statusTone),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        formatDateTime(cm.isPaid ? (cm.paidAt ?? cm.earnedAt) : cm.earnedAt),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontFamily: 'Tajawal',
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                          color: ChzColors.violet,
                        ),
                      ),
                    ),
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
                style: const TextStyle(
                  fontFamily: 'Tajawal',
                  fontSize: 12.5,
                  fontWeight: FontWeight.w900,
                  color: ChzColors.greenLight,
                ),
              ),
              if (onPay != null) ...[
                const SizedBox(height: 5),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ChzIconButton(
                      icon: Icons.payments_rounded,
                      size: 30,
                      iconSize: 15,
                      tooltip: 'صرف العمولة',
                      color: ChzColors.greenLight,
                      background: const Color(0x2622C55E),
                      borderColor: const Color(0x5522C55E),
                      onTap: onPay,
                    ),
                    if (onCancel != null) ...[
                      const SizedBox(width: 4),
                      ChzIconButton(
                        icon: Icons.close_rounded,
                        size: 30,
                        iconSize: 15,
                        tooltip: 'إلغاء',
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
    );
  }
}
