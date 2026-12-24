import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app/theme.dart';
import '../../core/format.dart';
import '../../data/accountant_calc.dart';
import '../../data/models.dart';
import '../../state/accountant_controller.dart';
import '../../widgets/accountant_widgets.dart';
import '../../widgets/common.dart';

class ReportsView extends StatelessWidget {
  const ReportsView({super.key});

  String _buildReportText(AccountantController c, AccountantSummary s) {
    final range = c.range;
    final periodText = c.period == 'custom' && range.start != null && range.end != null
        ? '${formatDate(range.start)} - ${formatDate(range.end)}'
        : periodLabel(c.period);
    final b = StringBuffer()
      ..writeln('📊 تقرير CHIZEN المالي — $periodText')
      ..writeln('━━━━━━━━━━━━━━━━━━━━')
      ..writeln('إيراد الطلبات المكتملة: ${formatInt(s.orderRevenue)} ر.ي (${s.completedCount} طلب)')
      ..writeln('إيرادات إضافية: ${formatInt(s.txIncome)} ر.ي')
      ..writeln('إجمالي الإيرادات: ${formatInt(s.totalIncome)} ر.ي')
      ..writeln('تكلفة البضاعة المباعة: ${formatInt(s.cogs)} ر.ي')
      ..writeln('مجمل الربح: ${formatInt(s.grossProfit)} ر.ي')
      ..writeln('مصروفات عامة: ${formatInt(s.txExpense)} ر.ي')
      ..writeln('رواتب ومدفوعات موظفين: ${formatInt(s.staffExpense)} ر.ي')
      ..writeln('نسب مستحقة: ${formatInt(s.commissionsExpense)} ر.ي')
      ..writeln('مرتجعات: ${formatInt(s.refundedValue)} ر.ي')
      ..writeln('صافي الربح: ${formatInt(s.net)} ر.ي (هامش ${s.profitMargin.toStringAsFixed(1)}%)')
      ..writeln('━━━━━━━━━━━━━━━━━━━━')
      ..writeln('مستحق للموردين (مستحق فور التسليم): ${formatInt(c.supplierDueReady)} ر.ي')
      ..writeln('إجمالي ديون الموردين غير المسددة: ${formatInt(c.supplierDueTotal)} ر.ي')
      ..writeln('سلف الموظفين القائمة: ${formatInt(c.employeeAdvancesOutstanding)} ر.ي')
      ..writeln('نسب غير مصروفة للموظفين: ${formatInt(c.unpaidCommissionsTotal)} ر.ي')
      ..writeln('زيادة مستحقة للموظفين (لهم): ${formatInt(c.employeeCreditTotal)} ر.ي')
      ..writeln('نقص/مستحق على الموظفين (عليهم): ${formatInt(c.employeeDebtTotal)} ر.ي')
      ..writeln('سندات بانتظار المراجعة: ${c.pendingReceiptsCount} (${formatInt(c.pendingReceiptsTotal)} ر.ي)');
    return b.toString();
  }

  @override
  Widget build(BuildContext context) {
    final c = AccountantScope.of(context);
    final s = c.summary;
    final trend = monthlyTrend(
      orders: c.orders,
      transactions: c.transactions,
      commissions: c.commissions,
    );
    final payEntries = s.payMap.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final catMap = revenueByCategory(s.completedOrders);
    final catEntries = catMap.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final payroll = c.employees.where((e) => e.hasActivity).toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
      children: [
        Row(
          children: [
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'التقارير المالية',
                    style: TextStyle(
                      fontFamily: 'Tajawal',
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                    ),
                  ),
                  SizedBox(height: 3),
                  Text(
                    'قائمة الأرباح والخسائر، الإيرادات حسب القسم وطريقة الدفع، وحركة آخر 6 أشهر',
                    style: TextStyle(
                      fontFamily: 'Tajawal',
                      fontSize: 11.5,
                      color: ChzColors.violet,
                      height: 1.5,
                    ),
                  ),
                ],
              ),
            ),
            ChzIconButton(
              icon: Icons.copy_rounded,
              tooltip: 'نسخ ملخص التقرير',
              color: ChzColors.goldLight,
              background: const Color(0x26F59E0B),
              borderColor: const Color(0x55F59E0B),
              onTap: () async {
                await Clipboard.setData(ClipboardData(text: _buildReportText(c, s)));
                if (!context.mounted) return;
                showChzSnack(context, '✅ تم نسخ ملخص التقرير للحافظة');
              },
            ),
          ],
        ),
        const SizedBox(height: 12),
        const PeriodSelector(),
        const SizedBox(height: 14),
        ResponsiveGrid(
          minItemWidth: 130,
          maxColumns: 4,
          spacing: 8,
          children: [
            _ReportStat(
              label: 'إجمالي الإيرادات',
              value: '${formatInt(s.totalIncome)} ر.ي',
              color: ChzColors.greenLight,
            ),
            _ReportStat(
              label: 'مجمل الربح',
              value: '${formatInt(s.grossProfit)} ر.ي',
              color: ChzColors.blueLight,
            ),
            _ReportStat(
              label: 'صافي الربح',
              value: '${formatInt(s.net)} ر.ي',
              color: s.net >= 0 ? ChzColors.greenLight : ChzColors.redLight,
            ),
            _ReportStat(
              label: 'هامش صافي الربح',
              value: '${s.profitMargin.toStringAsFixed(1)}%',
              color: s.profitMargin >= 0 ? ChzColors.goldLight : ChzColors.redLight,
            ),
          ],
        ),
        const SizedBox(height: 16),
        const SectionTitle('قائمة الأرباح والخسائر'),
        const SizedBox(height: 10),
        ChzCard(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
          child: Column(
            children: [
              SummaryLine(
                label: 'إيراد الطلبات المكتملة (${s.completedCount} طلب)',
                value: '${formatInt(s.orderRevenue)} ر.ي',
                icon: Icons.shopping_bag_rounded,
                iconColor: ChzColors.greenLight,
              ),
              SummaryLine(
                label: 'إيرادات إضافية يدوية',
                value: '${formatInt(s.txIncome)} ر.ي',
                icon: Icons.add_card_rounded,
                iconColor: ChzColors.blueLight,
              ),
              SummaryLine(
                label: 'إجمالي الإيرادات',
                value: '${formatInt(s.totalIncome)} ر.ي',
                bold: true,
                dividerBefore: true,
              ),
              SummaryLine(
                label: '(−) تكلفة البضاعة المباعة',
                value: '${formatInt(s.cogs)} ر.ي',
                valueColor: ChzColors.amberLight,
              ),
              SummaryLine(
                label: 'مجمل الربح',
                value: '${formatInt(s.grossProfit)} ر.ي',
                bold: true,
                valueColor: s.grossProfit >= 0 ? ChzColors.greenLight : ChzColors.redLight,
                dividerBefore: true,
              ),
              SummaryLine(
                label: '(−) مصروفات عامة',
                value: '${formatInt(s.txExpense)} ر.ي',
                valueColor: ChzColors.redLight,
              ),
              SummaryLine(
                label: '(−) رواتب ومدفوعات موظفين',
                value: '${formatInt(s.staffExpense)} ر.ي',
                valueColor: ChzColors.redLight,
              ),
              SummaryLine(
                label: '(−) نسب مستحقة (عمولات)',
                value: '${formatInt(s.commissionsExpense)} ر.ي',
                valueColor: ChzColors.redLight,
              ),
              SummaryLine(
                label: '(−) مرتجعات',
                value: '${formatInt(s.refundedValue)} ر.ي',
                valueColor: ChzColors.redLight,
              ),
              SummaryLine(
                label: 'صافي الربح',
                value: '${formatInt(s.net)} ر.ي',
                bold: true,
                valueSize: 16,
                valueColor: s.net >= 0 ? ChzColors.greenLight : ChzColors.redLight,
                dividerBefore: true,
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        InfoBanner(
          icon: Icons.lightbulb_outline_rounded,
          tone: 'blue',
          text: 'منهجية الحساب: إيراد الطلبات المكتملة + الإيرادات اليدوية − تكلفة البضاعة المباعة − المصروفات العامة − الرواتب والمدفوعات للموظفين − النسب المستحقة − المرتجعات. سلف الموظفين لا تُعتبر مصروفاً حتى تُسوّى، ومدفوعات الموردين لا تُخصم مرة أخرى لأنها مسددة ضمن تكلفة البضاعة.',
        ),
        const SizedBox(height: 18),
        const SectionTitle('حركة الإيرادات والمصروفات — آخر 6 أشهر'),
        const SizedBox(height: 6),
        ChzCard(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
          child: Column(
            children: [
              Row(
                children: const [
                  _LegendDot(color: ChzColors.greenLight, label: 'الإيراد'),
                  SizedBox(width: 12),
                  _LegendDot(color: ChzColors.redLight, label: 'المصروف'),
                  SizedBox(width: 12),
                  _LegendDot(color: ChzColors.goldLight, label: 'صافي الشهر'),
                ],
              ),
              const SizedBox(height: 12),
              _MonthBars(points: trend),
            ],
          ),
        ),
        const SizedBox(height: 18),
        const SectionTitle('الإيرادات حسب طريقة الدفع'),
        const SizedBox(height: 8),
        if (payEntries.isEmpty)
          const EmptyState(
            icon: '💳',
            text: 'لا توجد طلبات مكتملة في الفترة المحددة.',
            padding: EdgeInsets.symmetric(vertical: 18),
          )
        else
          ChzCard(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
            child: Column(
              children: [
                for (final e in payEntries)
                  SimpleBar(
                    label: paymentMethodLabel(e.key),
                    value: e.value,
                    maxValue: payEntries.first.value,
                    color: ChzColors.greenLight,
                    valueText: '${formatInt(e.value)} ر.ي',
                  ),
              ],
            ),
          ),
        const SizedBox(height: 18),
        const SectionTitle('الإيرادات حسب القسم'),
        const SizedBox(height: 8),
        if (catEntries.isEmpty)
          const EmptyState(
            icon: '🗂️',
            text: 'لا توجد تفاصيل أقسام في الطلبات المكتملة بالفترة.',
            padding: EdgeInsets.symmetric(vertical: 18),
          )
        else
          ChzCard(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
            child: Column(
              children: [
                for (final e in catEntries)
                  SimpleBar(
                    label: kCatNames[e.key] ?? (e.key == 'other' ? 'أخرى' : e.key),
                    value: e.value,
                    maxValue: catEntries.first.value,
                    color: ChzColors.purple,
                    valueText: '${formatInt(e.value)} ر.ي',
                  ),
              ],
            ),
          ),
        const SizedBox(height: 18),
        const SectionTitle('كشف رواتب ومدفوعات الموظفين (كل الفترات)'),
        const SizedBox(height: 8),
        if (payroll.isEmpty)
          const EmptyState(
            icon: '👥',
            text: 'لا توجد حركات أو نسب مسجلة للموظفين بعد.',
            padding: EdgeInsets.symmetric(vertical: 18),
          )
        else
          for (final e in payroll)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: ChzCard(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            e.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontFamily: 'Tajawal',
                              fontSize: 13,
                              fontWeight: FontWeight.w900,
                              color: Colors.white,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        ToneBadge(
                          label: employeeNetLabel(e.netPosition),
                          tone: e.hasNetCredit
                              ? 'green'
                              : (e.hasNetDebt ? 'red' : 'blue'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      roleDisplayName(e.user.role),
                      style: const TextStyle(
                        fontFamily: 'Tajawal',
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        color: ChzColors.violet,
                      ),
                    ),
                    const SizedBox(height: 7),
                    Wrap(
                      spacing: 12,
                      runSpacing: 5,
                      children: [
                        _PayrollItem(label: 'راتب', value: e.salary, color: ChzColors.cyan),
                        _PayrollItem(label: 'دفعات', value: e.paid, color: ChzColors.greenLight),
                        _PayrollItem(label: 'سلف', value: e.advances, color: ChzColors.amberLight),
                        _PayrollItem(label: 'خصومات', value: e.deductions, color: ChzColors.redLight),
                        _PayrollItem(
                          label: 'نسب مستحقة',
                          value: e.commissionsPending,
                          color: ChzColors.blueLight,
                        ),
                        _PayrollItem(
                          label: 'نسب مصروفة',
                          value: e.commissionsPaid,
                          color: ChzColors.violetSoft,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
      ],
    );
  }
}

String paymentMethodLabel(String raw) {
  final s = raw.trim().toLowerCase();
  switch (s) {
    case 'cod':
      return 'الدفع عند الاستلام (COD)';
    case 'bank':
    case 'bank_transfer':
    case 'transfer':
      return 'تحويل بنكي';
    case 'wallet':
    case 'mobile_wallet':
      return 'محفظة إلكترونية';
    case 'cash':
      return 'نقداً';
    case 'card':
      return 'بطاقة';
    case 'غير محدد':
      return 'غير محدد';
    default:
      return raw.trim().isEmpty ? 'غير محدد' : raw;
  }
}

class _ReportStat extends StatelessWidget {
  const _ReportStat({required this.label, required this.value, required this.color});

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return ChzCard(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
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

class _PayrollItem extends StatelessWidget {
  const _PayrollItem({required this.label, required this.value, required this.color});

  final String label;
  final double value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Text(
      '$label: ${formatInt(value)} ر.ي',
      style: TextStyle(
        fontFamily: 'Tajawal',
        fontSize: 11,
        fontWeight: FontWeight.w700,
        color: value == 0 ? ChzColors.violet : color,
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 9,
          height: 9,
          decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3)),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: const TextStyle(
            fontFamily: 'Tajawal',
            fontSize: 10.5,
            fontWeight: FontWeight.w700,
            color: ChzColors.violetSoft,
          ),
        ),
      ],
    );
  }
}

class _MonthBars extends StatelessWidget {
  const _MonthBars({required this.points});

  final List<MonthPoint> points;

  @override
  Widget build(BuildContext context) {
    var maxValue = 1.0;
    for (final p in points) {
      if (p.revenue > maxValue) maxValue = p.revenue;
      if (p.expenses > maxValue) maxValue = p.expenses;
      if (p.profit.abs() > maxValue) maxValue = p.profit.abs();
    }
    const chartH = 96.0;
    double hFor(double v) {
      if (v <= 0) return 0.0;
      final h = (v / maxValue) * chartH;
      return h < 3 ? 3 : h;
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        for (final p in points)
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  height: chartH,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      _Bar(height: hFor(p.revenue), color: ChzColors.green),
                      const SizedBox(width: 2),
                      _Bar(height: hFor(p.expenses), color: ChzColors.red),
                      const SizedBox(width: 2),
                      _Bar(
                        height: hFor(p.profit.abs()),
                        color: p.profit >= 0 ? ChzColors.amber : ChzColors.violet,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  p.label,
                  style: const TextStyle(
                    fontFamily: 'Tajawal',
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: ChzColors.violet,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar({required this.height, required this.color});

  final double height;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 7,
      height: height,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [color, color.withValues(alpha: 0.55)],
        ),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(3)),
      ),
    );
  }
}
