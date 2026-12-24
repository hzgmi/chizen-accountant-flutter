import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../core/format.dart';
import '../../data/models.dart';
import '../../state/accountant_controller.dart';
import '../../widgets/accountant_widgets.dart';
import '../../widgets/common.dart';
import '../ledger/transaction_form.dart';
import '../shell/shell_tabs.dart';

class DashboardView extends StatelessWidget {
  const DashboardView({super.key, required this.onNavigate});

  final ValueChanged<ShellTab> onNavigate;

  Future<void> _quickAdd(BuildContext context, String type) async {
    final ok = await showTransactionForm(context, presetType: type);
    if (!context.mounted || ok != true) return;
    showChzSnack(context, '✅ تم حفظ الحركة المالية');
  }

  @override
  Widget build(BuildContext context) {
    final c = AccountantScope.of(context);
    final s = c.summary;
    final netPositive = s.net >= 0;
    final pendingReceipts = c.receipts
        .where((r) => r.status == 'pending_review')
        .take(3)
        .toList();
    final recent = s.periodTransactions.take(5).toList();

    return RefreshIndicator(
      color: ChzColors.gold,
      backgroundColor: ChzColors.cardBottom,
      onRefresh: () async {
        final err = await c.refresh();
        if (!context.mounted) return;
        if (err != null) showChzSnack(context, '❌ $err', error: true);
      },
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'أهلاً ${c.me?.name ?? 'المحاسب'} 👋',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: 'Tajawal',
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${roleDisplayName(c.me?.role ?? '')} • ملخص الإدارة المالية لـ CHIZEN',
                      style: const TextStyle(
                        fontFamily: 'Tajawal',
                        fontSize: 11.5,
                        color: ChzColors.violet,
                      ),
                    ),
                  ],
                ),
              ),
              ChzIconButton(
                icon: Icons.refresh_rounded,
                tooltip: 'تحديث البيانات',
                color: ChzColors.goldLight,
                background: const Color(0x26F59E0B),
                borderColor: const Color(0x55F59E0B),
                onTap: c.refreshing
                    ? null
                    : () async {
                        final err = await c.refresh();
                        if (!context.mounted) return;
                        if (err != null) {
                          showChzSnack(context, '❌ $err', error: true);
                        } else {
                          showChzSnack(context, '✅ تم تحديث البيانات');
                        }
                      },
              ),
            ],
          ),
          const SizedBox(height: 12),
          const PeriodSelector(),
          const SizedBox(height: 14),
          ResponsiveGrid(
            minItemWidth: 150,
            maxColumns: 4,
            children: [
              KpiCard(
                icon: '💰',
                value: '${formatInt(s.totalIncome)} ر.ي',
                label: 'إجمالي الإيرادات',
                trend: 'طلبات ${formatInt(s.orderRevenue)} + إضافي ${formatInt(s.txIncome)}',
                accent: ChzColors.green,
                accent2: const Color(0xFF16A34A),
              ),
              KpiCard(
                icon: '📦',
                value: '${formatInt(s.cogs)} ر.ي',
                label: 'تكلفة البضاعة المباعة',
                trend: 'من ${s.completedCount} طلب مكتمل',
                accent: ChzColors.amber,
                accent2: const Color(0xFFD97706),
              ),
              KpiCard(
                icon: '📈',
                value: '${formatInt(s.grossProfit)} ر.ي',
                label: 'مجمل الربح',
                trend: s.totalIncome > 0
                    ? 'هامش ${(s.grossProfit / s.totalIncome * 100).toStringAsFixed(1)}%'
                    : 'لا توجد إيرادات في الفترة',
                accent: ChzColors.blue,
                accent2: const Color(0xFF2563EB),
                valueColor: s.grossProfit >= 0 ? null : ChzColors.redLight,
              ),
              KpiCard(
                icon: '🧾',
                value: '${formatInt(s.totalExpense)} ر.ي',
                label: 'المصروفات التشغيلية',
                trend: 'عام ${formatInt(s.txExpense)} • رواتب ${formatInt(s.staffExpense)}',
                accent: ChzColors.pink,
                accent2: ChzColors.red,
                valueColor: ChzColors.redLight,
              ),
              KpiCard(
                icon: netPositive ? '🏆' : '⚠️',
                value: '${formatInt(s.net)} ر.ي',
                label: 'صافي الربح',
                trend: s.totalIncome > 0
                    ? 'هامش صافي ${s.profitMargin.toStringAsFixed(1)}%'
                    : 'صافي الفترة المحددة',
                accent: netPositive ? ChzColors.green : ChzColors.red,
                accent2: netPositive ? const Color(0xFF16A34A) : const Color(0xFFDC2626),
                valueColor: netPositive ? ChzColors.greenLight : ChzColors.redLight,
              ),
              KpiCard(
                icon: '🛒',
                value: '${s.completedCount}',
                label: 'طلبات مكتملة',
                trend: 'متوسط الطلب ${formatInt(s.averageOrderValue)} ر.ي',
                accent: ChzColors.purple,
                accent2: ChzColors.pink,
              ),
              KpiCard(
                icon: '💸',
                value: '${formatInt(c.unpaidCommissionsTotal)} ر.ي',
                label: 'نسب مستحقة للموظفين',
                trend:
                    'زيادة لهم ${formatInt(c.employeeCreditTotal)} • عليهم ${formatInt(c.employeeDebtTotal)}',
                accent: ChzColors.green,
                accent2: const Color(0xFF16A34A),
              ),
            ],
          ),
          const SizedBox(height: 16),
          const SectionTitle('قائمة الأرباح والخسائر للفترة'),
          const SizedBox(height: 10),
          ChzCard(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
            child: Column(
              children: [
                SummaryLine(
                  label: 'إيراد الطلبات المكتملة',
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
                  label: '(−) تكلفة البضاعة المباعة (COGS)',
                  value: '${formatInt(s.cogs)} ر.ي',
                  valueColor: ChzColors.amberLight,
                  icon: Icons.inventory_2_rounded,
                  iconColor: ChzColors.amberLight,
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
                  label: '(−) رواتب ومدفوعات الموظفين',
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
                  valueColor: netPositive ? ChzColors.greenLight : ChzColors.redLight,
                  dividerBefore: true,
                ),
              ],
            ),
          ),
          if (s.ordersWithMissingCost > 0) ...[
            const SizedBox(height: 10),
            InfoBanner(
              icon: Icons.warning_amber_rounded,
              text: 'تنبيه: ${s.ordersWithMissingCost} طلب مكتمل يحتوي منتجات بدون سعر تكلفة مسجّل — تم احتساب تكلفتها صفراً، ما قد يجعل الربح أعلى من الحقيقة.',
            ),
          ],
          const SizedBox(height: 18),
          const SectionTitle('الالتزامات والمستحقات الحالية'),
          const SizedBox(height: 10),
          ChzCard(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
            child: Column(
              children: [
                SummaryLine(
                  label: 'مستحق للموردين الآن (يُحتسب فور تأكيد التسليم)',
                  value: '${formatInt(c.supplierDueReady)} ر.ي',
                  icon: Icons.local_shipping_rounded,
                  iconColor: ChzColors.amberLight,
                  valueColor: ChzColors.amberLight,
                ),
                SummaryLine(
                  label: 'إجمالي ديون الموردين غير المسددة',
                  value: '${formatInt(c.supplierDueTotal)} ر.ي',
                  icon: Icons.account_balance_rounded,
                  iconColor: ChzColors.violet,
                ),
                SummaryLine(
                  label: 'سلف الموظفين القائمة',
                  value: '${formatInt(c.employeeAdvancesOutstanding)} ر.ي',
                  icon: Icons.handshake_rounded,
                  iconColor: ChzColors.redLight,
                  valueColor: ChzColors.redLight,
                ),
                SummaryLine(
                  label: 'نسب مستحقة غير مصروفة للموظفين',
                  value: '${formatInt(c.unpaidCommissionsTotal)} ر.ي',
                  icon: Icons.savings_rounded,
                  iconColor: ChzColors.greenLight,
                ),
                SummaryLine(
                  label: 'زيادة مستحقة للموظفين (لهم)',
                  value: '${formatInt(c.employeeCreditTotal)} ر.ي',
                  icon: Icons.trending_up_rounded,
                  iconColor: ChzColors.greenLight,
                  valueColor: ChzColors.greenLight,
                ),
                SummaryLine(
                  label: 'نقص/مستحق على الموظفين (عليهم)',
                  value: '${formatInt(c.employeeDebtTotal)} ر.ي',
                  icon: Icons.trending_down_rounded,
                  iconColor: ChzColors.redLight,
                  valueColor: ChzColors.redLight,
                ),
                SummaryLine(
                  label: 'سندات بانتظار المراجعة (${c.pendingReceiptsCount})',
                  value: '${formatInt(c.pendingReceiptsTotal)} ر.ي',
                  icon: Icons.description_rounded,
                  iconColor: ChzColors.blueLight,
                ),
                SummaryLine(
                  label: 'طلبات قيد الانتظار (${s.pendingOrdersCount})',
                  value: '${formatInt(s.pendingValue)} ر.ي',
                  icon: Icons.hourglass_top_rounded,
                  iconColor: ChzColors.violet,
                  dividerBefore: true,
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          const SectionTitle('إجراءات سريعة'),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              GradientButton(
                label: 'حركة جديدة',
                icon: Icons.add_rounded,
                gradient: ChzColors.goldGradient,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                onPressed: () => _quickAdd(context, 'expense'),
              ),
              GradientButton(
                label: 'إيراد إضافي',
                icon: Icons.south_west_rounded,
                gradient: ChzColors.greenGradient,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                onPressed: () => _quickAdd(context, 'income'),
              ),
              GradientButton(
                label: 'مصروف عام',
                icon: Icons.north_east_rounded,
                gradient: ChzColors.redGradient,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                onPressed: () => _quickAdd(context, 'expense'),
              ),
              GradientButton(
                label: 'سلفة موظف',
                icon: Icons.handshake_rounded,
                gradient: ChzColors.blueGradient,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                onPressed: () => _quickAdd(context, 'advance'),
              ),
              GradientButton(
                label: 'المديونيات',
                icon: Icons.account_balance_wallet_rounded,
                gradient: const LinearGradient(colors: [Color(0xFF7C3AED), Color(0xFF5B21B6)]),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                onPressed: () => onNavigate(ShellTab.debts),
              ),
              GradientButton(
                label: 'السندات',
                icon: Icons.description_rounded,
                gradient: const LinearGradient(colors: [Color(0xFF0EA5E9), Color(0xFF0369A1)]),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                onPressed: () => onNavigate(ShellTab.receipts),
              ),
            ],
          ),
          if (pendingReceipts.isNotEmpty) ...[
            const SizedBox(height: 18),
            SectionTitle(
              'سندات بانتظار المراجعة (${c.pendingReceiptsCount})',
              trailing: TextButton(
                onPressed: () => onNavigate(ShellTab.receipts),
                child: const Text(
                  'عرض الكل',
                  style: TextStyle(
                    fontFamily: 'Tajawal',
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: ChzColors.goldLight,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 6),
            for (final r in pendingReceipts)
              ChzCard(
                padding: const EdgeInsets.all(12),
                radius: 14,
                margin: const EdgeInsets.only(bottom: 8),
                child: Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: ChzColors.amber.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(Icons.receipt_long_rounded,
                          color: ChzColors.amberLight, size: 18),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'طلب #${r.orderRef} — ${r.deliveryMgrName.isEmpty ? 'مندوب غير محدد' : r.deliveryMgrName}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontFamily: 'Tajawal',
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${r.isCod ? 'تحصيل COD' : 'سند دفع'} • ${formatDateTime(r.sentAt)}',
                            style: const TextStyle(
                              fontFamily: 'Tajawal',
                              fontSize: 10.5,
                              color: ChzColors.violet,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '${formatInt(r.total)} ر.ي',
                      style: const TextStyle(
                        fontFamily: 'Tajawal',
                        fontSize: 13,
                        fontWeight: FontWeight.w900,
                        color: ChzColors.amberLight,
                      ),
                    ),
                  ],
                ),
              ),
          ],
          const SizedBox(height: 18),
          SectionTitle(
            'أحدث الحركات المالية',
            trailing: TextButton(
              onPressed: () => onNavigate(ShellTab.ledger),
              child: const Text(
                'عرض الكل',
                style: TextStyle(
                  fontFamily: 'Tajawal',
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: ChzColors.goldLight,
                ),
              ),
            ),
          ),
          const SizedBox(height: 6),
          if (recent.isEmpty)
            const EmptyState(
              icon: '🧾',
              text: 'لا توجد حركات مالية مسجلة في هذه الفترة بعد.',
            )
          else
            for (final t in recent) TransactionCard(tx: t),
        ],
      ),
    );
  }
}
