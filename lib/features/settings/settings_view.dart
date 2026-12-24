import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../core/build_info.dart';
import '../../core/format.dart';
import '../../state/accountant_controller.dart';
import '../../widgets/accountant_widgets.dart';
import '../../widgets/common.dart';

class SettingsView extends StatelessWidget {
  const SettingsView({super.key});

  Future<void> _refresh(BuildContext context) async {
    final c = AccountantScope.read(context);
    final err = await c.refresh();
    if (!context.mounted) return;
    if (err != null) {
      showChzSnack(context, '❌ $err', error: true);
    } else {
      showChzSnack(context, '✅ تم تحديث البيانات');
    }
  }

  Future<void> _logout(BuildContext context) async {
    final c = AccountantScope.read(context);
    final ok = await showConfirmDialog(
      context,
      title: 'تسجيل الخروج',
      message: 'هل تريد تسجيل الخروج من تطبيق المحاسب؟',
      confirmLabel: 'تسجيل الخروج',
      danger: true,
    );
    if (!ok) return;
    await c.signOut();
  }

  @override
  Widget build(BuildContext context) {
    final c = AccountantScope.of(context);
    final me = c.me;
    final s = c.summary;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
      children: [
        const Text(
          'الإعدادات والمزيد',
          style: TextStyle(
            fontFamily: 'Tajawal',
            fontSize: 20,
            fontWeight: FontWeight.w900,
            color: Colors.white,
          ),
        ),
        const SizedBox(height: 3),
        const Text(
          'حساب المحاسب، حالة البيانات، معلومات التطبيق، وتسجيل الخروج',
          style: TextStyle(
            fontFamily: 'Tajawal',
            fontSize: 11.5,
            color: ChzColors.violet,
            height: 1.5,
          ),
        ),
        const SizedBox(height: 14),
        ChzCard(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              CircleAvatar(
                radius: 26,
                backgroundColor: ChzColors.purple.withValues(alpha: 0.3),
                child: Text(
                  initialOf(me?.name ?? 'م'),
                  style: const TextStyle(
                    fontFamily: 'Tajawal',
                    fontSize: 19,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      me?.name ?? 'المحاسب',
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
                      me?.email ?? '—',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textDirection: TextDirection.ltr,
                      style: const TextStyle(
                        fontFamily: 'Tajawal',
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: ChzColors.violet,
                      ),
                    ),
                    const SizedBox(height: 6),
                    ToneBadge(
                      label: me?.isSuper == true
                          ? '👑 المدير العام (صلاحيات كاملة)'
                          : '💼 محاسب',
                      tone: me?.isSuper == true ? 'violet' : 'green',
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        const SectionTitle('حالة البيانات'),
        const SizedBox(height: 10),
        ChzCard(
          padding: const EdgeInsets.fromLTRB(14, 8, 14, 10),
          child: Column(
            children: [
              SummaryLine(
                label: 'آخر تحديث للبيانات',
                value: formatDateTime(c.lastLoadedAt),
                icon: Icons.update_rounded,
                iconColor: ChzColors.greenLight,
              ),
              SummaryLine(
                label: 'الطلبات المحمّلة',
                value: '${c.orders.length}',
                icon: Icons.shopping_bag_rounded,
                iconColor: ChzColors.blueLight,
              ),
              SummaryLine(
                label: 'الحركات المالية',
                value: '${c.transactions.length}',
                icon: Icons.receipt_long_rounded,
                iconColor: ChzColors.goldLight,
              ),
              SummaryLine(
                label: 'الموظفون',
                value: '${c.employees.length}',
                icon: Icons.groups_rounded,
                iconColor: ChzColors.violetSoft,
              ),
              SummaryLine(
                label: 'السندات / النسب',
                value: '${c.receipts.length} / ${c.commissions.length}',
                icon: Icons.description_rounded,
                iconColor: ChzColors.amberLight,
              ),
              SummaryLine(
                label: 'المنتجات',
                value: '${c.products.length}',
                icon: Icons.inventory_2_rounded,
                iconColor: ChzColors.pink,
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        const SectionTitle('إعدادات النسب التلقائية'),
        const SizedBox(height: 10),
        ChzCard(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Icon(Icons.local_shipping_rounded, color: ChzColors.goldLight, size: 20),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'نسبة توصيل المندوب (لكل طلب)',
                      style: TextStyle(
                        fontFamily: 'Tajawal',
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  Text(
                    '${c.commissionRate.toStringAsFixed(c.commissionRate == c.commissionRate.roundToDouble() ? 0 : 1)} ر.ي',
                    style: const TextStyle(
                      fontFamily: 'Tajawal',
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                      color: ChzColors.goldLight,
                    ),
                  ),
                ],
              ),
              const Divider(height: 18, color: ChzColors.borderSoft),
              Row(
                children: [
                  const Icon(Icons.percent_rounded, color: ChzColors.greenLight, size: 20),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'نسبة مدير القسم (من قيمة عناصر قسمه)',
                      style: TextStyle(
                        fontFamily: 'Tajawal',
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  Text(
                    '${c.catCommissionRate.toStringAsFixed(c.catCommissionRate == c.catCommissionRate.roundToDouble() ? 0 : 1)}%',
                    style: const TextStyle(
                      fontFamily: 'Tajawal',
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                      color: ChzColors.greenLight,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              const Text(
                'تُقرأ النسب من إعدادات التطبيق (commission_rates.delivery_mgr و commission_rates.cat_manager) مع القيم الافتراضية 10 ر.ي للمندوب و5% لمدير القسم. تعديل الإعدادات متاح من لوحة الإدارة العامة فقط، وتُحتسب النسب تلقائياً بمجرد تسليم/اكتمال الطلب.',
                style: TextStyle(
                  fontFamily: 'Tajawal',
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: ChzColors.violet,
                  height: 1.6,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        const SectionTitle('ملخص الفترة الحالية'),
        const SizedBox(height: 10),
        ChzCard(
          padding: const EdgeInsets.fromLTRB(14, 8, 14, 10),
          child: Column(
            children: [
              SummaryLine(
                label: 'صافي الربح',
                value: '${formatInt(s.net)} ر.ي',
                bold: true,
                valueColor: s.net >= 0 ? ChzColors.greenLight : ChzColors.redLight,
              ),
              SummaryLine(
                label: 'العناصر غير المرتبطة بموظف',
                value: '${c.transactions.where((t) => t.userId.trim().isEmpty).length} حركة',
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        const SectionTitle('صلاحيات وملاحظات مهمة'),
        const SizedBox(height: 10),
        const InfoBanner(
          icon: Icons.admin_panel_settings_rounded,
          text: 'إنشاء حسابات دخول الموظفين أو تعديلها أو إيقافها يتم من لوحة الإدارة العامة بواسطة المدير العام فقط (قواعد الأمان لا تسمح للمحاسب بكتابة مجموعة المستخدمين أو المشرفين). تطبيق المحاسب يسجّل الجانب المالي لكل موظف: السلف، الخصومات، الرواتب، الدفعات، والنسب.',
        ),
        const SizedBox(height: 8),
        InfoBanner(
          icon: Icons.auto_awesome_rounded,
          tone: 'green',
          text: '«النسب» تُحتسب تلقائياً بمجرد تسليم/اكتمال الطلب: نسبة توصيل ثابتة ${formatInt(c.commissionRate)} ر.ي للمندوب لكل طلب، ونسبة ${formatInt(c.catCommissionRate)}% من قيمة عناصر قسمه لمدير القسم. تُزامَن دورياً وتُحدَّث عند العودة للتطبيق دون تدخل يدوي.',
        ),
        const SizedBox(height: 8),
        const InfoBanner(
          icon: Icons.storefront_rounded,
          tone: 'blue',
          text: 'قائمة الموردين للقراءة فقط ومصدرها إعدادات التطبيق (config/suppliers)، وتظهر جميع الموردين. لا يتضمن التطبيق إضافة أو إنشاء موردين ولا قسم طلبات؛ ديون الموردين تُحسب تلقائياً فور تأكيد التسليم من مندوب الطلبات على أساس سعر التكلفة، ويمكن توثيقها وتسجيل الدفعات لها.',
        ),
        const SizedBox(height: 8),
        const InfoBanner(
          icon: Icons.lock_outline_rounded,
          tone: 'green',
          text: 'الحساب المسموح: حساب بدور محاسب (accountant) في المستخدمين أو المشرفين، أو حساب المدير العام (super_admin). تُعرض البيانات المالية فقط وفق صلاحيات المحاسب في قاعدة البيانات.',
        ),
        const SizedBox(height: 16),
        const SectionTitle('معلومات التطبيق'),
        const SizedBox(height: 10),
        ChzCard(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
          child: Column(
            children: const [
              SummaryLine(
                label: 'التطبيق',
                value: 'CHIZEN Accountant',
                icon: Icons.account_balance_rounded,
                iconColor: ChzColors.goldLight,
              ),
              SummaryLine(
                label: 'الإصدار',
                value: '1.1.0',
                icon: Icons.info_outline_rounded,
              ),
              SummaryLine(
                label: 'بصمة البناء',
                value: kBuildTag,
                icon: Icons.build_rounded,
              ),
              SummaryLine(
                label: 'قاعدة البيانات',
                value: 'cheezan-app (Firestore)',
                icon: Icons.cloud_done_rounded,
                iconColor: ChzColors.blueLight,
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        GradientButton(
          label: 'تحديث البيانات الآن',
          icon: Icons.refresh_rounded,
          gradient: ChzColors.goldGradient,
          expand: true,
          busy: c.refreshing,
          padding: const EdgeInsets.symmetric(vertical: 13),
          onPressed: c.refreshing ? null : () => _refresh(context),
        ),
        const SizedBox(height: 10),
        GradientButton(
          label: 'تسجيل الخروج',
          icon: Icons.logout_rounded,
          gradient: ChzColors.redGradient,
          expand: true,
          padding: const EdgeInsets.symmetric(vertical: 13),
          onPressed: () => _logout(context),
        ),
      ],
    );
  }
}
