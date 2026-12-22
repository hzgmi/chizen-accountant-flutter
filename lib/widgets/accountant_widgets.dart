import 'package:flutter/material.dart';

import '../app/theme.dart';
import '../core/format.dart';
import '../data/models.dart';
import '../state/accountant_controller.dart';
import 'common.dart';

// ───────────────────────── ledger presentation helpers ─────────────────────────

const List<String> kPeriodLabels = ['today', 'week', 'month', 'all', 'custom'];

String periodLabel(String p) {
  switch (p) {
    case 'today':
      return 'اليوم';
    case 'week':
      return 'الأسبوع';
    case 'month':
      return 'الشهر';
    case 'custom':
      return 'مخصص';
    default:
      return 'الكل';
  }
}

String txDisplayLabel(String type) {
  switch (type) {
    case 'income':
      return 'إيراد';
    case 'expense':
      return 'مصروف';
    case 'advance':
      return 'سلفة / تقدمة';
    case 'deduction':
      return 'خصم';
    case 'paid':
      return 'دفعة';
    case 'salary':
      return 'راتب';
    case 'supplier_due':
    case 'supplier_debt':
      return 'توثيق دين مورد';
    default:
      return txTypeLabel(type);
  }
}

Color txColor(String type) {
  switch (type) {
    case 'income':
      return ChzColors.blueLight;
    case 'expense':
      return ChzColors.pink;
    case 'advance':
      return ChzColors.amberLight;
    case 'deduction':
      return ChzColors.redLight;
    case 'paid':
      return ChzColors.greenLight;
    case 'salary':
      return ChzColors.cyan;
    case 'supplier_due':
    case 'supplier_debt':
      return ChzColors.violet;
    default:
      return Colors.white;
  }
}

IconData txIcon(String type) {
  switch (type) {
    case 'income':
      return Icons.south_west_rounded;
    case 'expense':
      return Icons.north_east_rounded;
    case 'advance':
      return Icons.handshake_rounded;
    case 'deduction':
      return Icons.remove_circle_outline_rounded;
    case 'paid':
      return Icons.payments_rounded;
    case 'salary':
      return Icons.badge_rounded;
    case 'supplier_due':
    case 'supplier_debt':
      return Icons.receipt_long_rounded;
    default:
      return Icons.swap_horiz_rounded;
  }
}

bool txIsIncomeLike(String type) => type == 'income';

/// + للمبالغ الداخلة (إيراد) و − لبقية الحركات (خارج أو التزامات).
String signedMoney(double amount, {required bool plus}) {
  final v = amount.abs().round();
  return '${plus ? '+' : '−'}${formatInt(v)} ر.ي';
}

// ───────────────────────── period selector ─────────────────────────

class PeriodSelector extends StatelessWidget {
  const PeriodSelector({super.key, this.allowCustom = true});

  final bool allowCustom;

  Future<void> _pickCustom(BuildContext context, AccountantController c) async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    var start = c.customStart ?? today.subtract(const Duration(days: 30));
    var end = c.customEnd ?? today;
    if (end.isBefore(start)) {
      final t = start;
      start = end;
      end = t;
    }
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(now.year - 5),
      lastDate: DateTime(now.year + 2, 12, 31),
      initialDateRange: DateTimeRange(start: start, end: end),
      locale: const Locale('ar'),
      helpText: 'اختر الفترة',
      saveText: 'تطبيق',
      cancelText: 'إلغاء',
    );
    if (picked != null) {
      c.setPeriod('custom', start: picked.start, end: picked.end);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = AccountantScope.of(context);
    final periods = allowCustom ? kPeriodLabels : const ['today', 'week', 'month', 'all'];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final p in periods)
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 8),
              child: _PeriodChip(
                label: p == 'custom' && c.period == 'custom' && c.customStart != null
                    ? '📅 ${formatDate(c.customStart)} - ${formatDate(c.customEnd)}'
                    : (p == 'custom' ? '📅 مخصص' : periodLabel(p)),
                active: c.period == p,
                onTap: () {
                  if (p == 'custom') {
                    _pickCustom(context, c);
                  } else {
                    c.setPeriod(p);
                  }
                },
              ),
            ),
        ],
      ),
    );
  }
}

class _PeriodChip extends StatelessWidget {
  const _PeriodChip({required this.label, required this.active, required this.onTap});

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
          gradient: active ? ChzColors.goldGradient : null,
          color: active ? null : const Color(0x149B4DFF),
          borderRadius: radius,
          border: Border.all(color: active ? Colors.transparent : ChzColors.border),
        ),
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            child: Text(
              label,
              style: TextStyle(
                fontFamily: 'Tajawal',
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: active ? Colors.white : ChzColors.violet,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ───────────────────────── small reusable blocks ─────────────────────────

class InfoBanner extends StatelessWidget {
  const InfoBanner({
    super.key,
    required this.icon,
    required this.text,
    this.tone = 'gold',
  });

  final IconData icon;
  final String text;
  final String tone;

  @override
  Widget build(BuildContext context) {
    final Color color;
    switch (tone) {
      case 'green':
        color = ChzColors.greenLight;
        break;
      case 'red':
        color = ChzColors.redLight;
        break;
      case 'blue':
        color = ChzColors.blueLight;
        break;
      default:
        color = ChzColors.amberLight;
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.09),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.28)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Icon(icon, size: 16, color: color),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                fontFamily: 'Tajawal',
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: ChzColors.violetSoft,
                height: 1.6,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class SummaryLine extends StatelessWidget {
  const SummaryLine({
    super.key,
    required this.label,
    required this.value,
    this.valueColor,
    this.icon,
    this.iconColor,
    this.bold = false,
    this.dividerBefore = false,
    this.valueSize = 13,
  });

  final String label;
  final String value;
  final Color? valueColor;
  final IconData? icon;
  final Color? iconColor;
  final bool bold;
  final bool dividerBefore;
  final double valueSize;

  @override
  Widget build(BuildContext context) {
    final row = Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        children: [
          if (icon != null) ...[
            Icon(icon, size: 15, color: iconColor ?? ChzColors.violet),
            const SizedBox(width: 7),
          ],
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontFamily: 'Tajawal',
                fontSize: 12.5,
                fontWeight: bold ? FontWeight.w900 : FontWeight.w600,
                color: bold ? Colors.white : ChzColors.violetSoft,
                height: 1.4,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: TextStyle(
                fontFamily: 'Tajawal',
                fontSize: valueSize,
                fontWeight: bold ? FontWeight.w900 : FontWeight.w800,
                color: valueColor ?? Colors.white,
                height: 1.3,
              ),
            ),
          ),
        ],
      ),
    );
    if (!dividerBefore) return row;
    return Column(
      children: [
        const Divider(height: 18, color: ChzColors.borderSoft),
        row,
      ],
    );
  }
}

class StatusPill extends StatelessWidget {
  const StatusPill({super.key, required this.label, required this.tone});

  final String label;
  final String tone;

  @override
  Widget build(BuildContext context) => ToneBadge(label: label, tone: tone);
}

class TransactionCard extends StatelessWidget {
  const TransactionCard({
    super.key,
    required this.tx,
    this.onEdit,
    this.onDelete,
    this.showUser = true,
  });

  final TransactionRecord tx;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;
  final bool showUser;

  @override
  Widget build(BuildContext context) {
    final color = txColor(tx.type);
    final plus = txIsIncomeLike(tx.type);
    final isRejected = tx.status == 'rejected';
    final who = tx.userName.trim().isNotEmpty ? tx.userName.trim() : 'عام';
    final statusLabel = kTxStatusLabels[tx.status] ?? tx.status;
    final statusTone = tx.status == 'approved'
        ? 'green'
        : (tx.status == 'rejected' ? 'red' : 'amber');
    return ChzCard(
      padding: const EdgeInsets.all(12),
      radius: 14,
      margin: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(11),
              border: Border.all(color: color.withValues(alpha: 0.35)),
            ),
            child: Icon(txIcon(tx.type), color: color, size: 19),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        txDisplayLabel(tx.type),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'Tajawal',
                          fontSize: 13,
                          fontWeight: FontWeight.w900,
                          color: color,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      signedMoney(tx.amount, plus: plus),
                      style: TextStyle(
                        fontFamily: 'Tajawal',
                        fontSize: 13.5,
                        fontWeight: FontWeight.w900,
                        color: isRejected
                            ? ChzColors.violet.withValues(alpha: 0.55)
                            : (plus ? ChzColors.greenLight : Colors.white),
                        decoration: isRejected ? TextDecoration.lineThrough : null,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  showUser ? '$who • ${formatDateTime(tx.createdAt)}' : formatDateTime(tx.createdAt),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: 'Tajawal',
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: ChzColors.violet,
                  ),
                ),
                if (tx.reason.trim().isNotEmpty) ...[
                  const SizedBox(height: 5),
                  Text(
                    tx.reason.trim(),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontFamily: 'Tajawal',
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: ChzColors.violetSoft,
                      height: 1.45,
                    ),
                  ),
                ],
                const SizedBox(height: 6),
                Row(
                  children: [
                    StatusPill(label: statusLabel, tone: statusTone),
                    if (tx.orderRef.isNotEmpty || tx.orderId.isNotEmpty) ...[
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          'طلب #${tx.orderRef.isNotEmpty ? tx.orderRef : last6(tx.orderId).toUpperCase()}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontFamily: 'Tajawal',
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            color: ChzColors.violet,
                          ),
                        ),
                      ),
                    ],
                    const Spacer(),
                    if (onEdit != null)
                      ChzIconButton(
                        icon: Icons.edit_rounded,
                        size: 30,
                        iconSize: 15,
                        tooltip: 'تعديل',
                        onTap: onEdit,
                      ),
                    if (onEdit != null && onDelete != null) const SizedBox(width: 5),
                    if (onDelete != null)
                      ChzIconButton(
                        icon: Icons.delete_outline_rounded,
                        size: 30,
                        iconSize: 15,
                        tooltip: 'حذف',
                        color: ChzColors.redLight,
                        background: const Color(0x26EF4444),
                        borderColor: const Color(0x55EF4444),
                        onTap: onDelete,
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// شريط تقدم بسيط لعرض النسب في التقارير.
class SimpleBar extends StatelessWidget {
  const SimpleBar({
    super.key,
    required this.label,
    required this.value,
    required this.maxValue,
    required this.color,
    required this.valueText,
  });

  final String label;
  final double value;
  final double maxValue;
  final Color color;
  final String valueText;

  @override
  Widget build(BuildContext context) {
    final ratio = maxValue <= 0 ? 0.0 : (value / maxValue).clamp(0.0, 1.0);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: 'Tajawal',
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: ChzColors.violetSoft,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                valueText,
                style: TextStyle(
                  fontFamily: 'Tajawal',
                  fontSize: 12,
                  fontWeight: FontWeight.w900,
                  color: color,
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: Container(
              height: 7,
              color: Colors.white.withValues(alpha: 0.06),
              child: FractionallySizedBox(
                alignment: AlignmentDirectional.centerStart,
                widthFactor: ratio,
                child: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [color, color.withValues(alpha: 0.55)],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
