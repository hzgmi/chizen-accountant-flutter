import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../core/format.dart';
import '../../state/accountant_controller.dart';
import '../../widgets/common.dart';
import '../dashboard/dashboard_view.dart';
import '../debts/debts_view.dart';
import '../employees/employees_view.dart';
import '../ledger/ledger_view.dart';
import '../receipts/receipts_view.dart';
import '../reports/reports_view.dart';
import '../settings/settings_view.dart';
import 'shell_tabs.dart';

class _NavMeta {
  const _NavMeta({
    required this.tab,
    required this.label,
    required this.icon,
    required this.activeIcon,
    this.mobile = false,
  });

  final ShellTab tab;
  final String label;
  final IconData icon;
  final IconData activeIcon;
  final bool mobile;
}

const List<_NavMeta> _allNav = [
  _NavMeta(
    tab: ShellTab.dashboard,
    label: 'الرئيسية',
    icon: Icons.dashboard_outlined,
    activeIcon: Icons.dashboard_rounded,
    mobile: true,
  ),
  _NavMeta(
    tab: ShellTab.ledger,
    label: 'الحركات',
    icon: Icons.receipt_long_outlined,
    activeIcon: Icons.receipt_long_rounded,
    mobile: true,
  ),
  _NavMeta(
    tab: ShellTab.employees,
    label: 'الموظفون',
    icon: Icons.groups_outlined,
    activeIcon: Icons.groups_rounded,
    mobile: true,
  ),
  _NavMeta(
    tab: ShellTab.debts,
    label: 'المديونيات',
    icon: Icons.account_balance_wallet_outlined,
    activeIcon: Icons.account_balance_wallet_rounded,
    mobile: true,
  ),
  _NavMeta(
    tab: ShellTab.receipts,
    label: 'السندات',
    icon: Icons.description_outlined,
    activeIcon: Icons.description_rounded,
    mobile: true,
  ),
  _NavMeta(
    tab: ShellTab.reports,
    label: 'التقارير',
    icon: Icons.bar_chart_outlined,
    activeIcon: Icons.bar_chart_rounded,
    mobile: true,
  ),
  _NavMeta(
    tab: ShellTab.settings,
    label: 'الإعدادات',
    icon: Icons.settings_outlined,
    activeIcon: Icons.settings_rounded,
  ),
];

String _tabTitle(ShellTab tab) {
  switch (tab) {
    case ShellTab.dashboard:
      return 'لوحة المحاسب';
    case ShellTab.ledger:
      return 'الحركات المالية';
    case ShellTab.employees:
      return 'الموظفون والعمال';
    case ShellTab.debts:
      return 'المديونيات';
    case ShellTab.receipts:
      return 'السندات والعمولات';
    case ShellTab.reports:
      return 'التقارير المالية';
    case ShellTab.settings:
      return 'الإعدادات والمزيد';
  }
}

class AccountantShell extends StatefulWidget {
  const AccountantShell({super.key});

  @override
  State<AccountantShell> createState() => _AccountantShellState();
}

class _AccountantShellState extends State<AccountantShell> {
  ShellTab _tab = ShellTab.dashboard;

  void _go(ShellTab t) {
    if (_tab == t) return;
    setState(() => _tab = t);
  }

  Widget _pageFor(ShellTab tab) {
    switch (tab) {
      case ShellTab.dashboard:
        return DashboardView(onNavigate: _go);
      case ShellTab.ledger:
        return const LedgerView();
      case ShellTab.employees:
        return const EmployeesView();
      case ShellTab.debts:
        return const DebtsView();
      case ShellTab.receipts:
        return const ReceiptsView();
      case ShellTab.reports:
        return const ReportsView();
      case ShellTab.settings:
        return const SettingsView();
    }
  }

  Future<void> _refresh(BuildContext context) async {
    final c = AccountantScope.read(context);
    if (c.refreshing) return;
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
    final narrow = MediaQuery.of(context).size.width < 900;

    final content = IndexedStack(
      index: _tab.index,
      children: [for (final n in _allNav) _pageFor(n.tab)],
    );

    if (!narrow) {
      return Scaffold(
        backgroundColor: ChzColors.bg,
        body: Container(
          decoration: const BoxDecoration(gradient: ChzColors.scaffoldGradient),
          child: SafeArea(
            child: Row(
              children: [
                _Sidebar(
                  current: _tab,
                  onSelect: _go,
                  onRefresh: () => _refresh(context),
                  onLogout: () => _logout(context),
                ),
                Expanded(child: content),
              ],
            ),
          ),
        ),
      );
    }

    final pending = c.pendingReceiptsCount;
    return Scaffold(
      backgroundColor: ChzColors.bg,
      body: Container(
        decoration: const BoxDecoration(gradient: ChzColors.scaffoldGradient),
        child: SafeArea(
          bottom: false,
          child: Column(
            children: [
              _MobileHeader(
                title: _tabTitle(_tab),
                subtitle: c.me?.name ?? 'المحاسب',
                onRefresh: () => _refresh(context),
                onSettings: () => _go(ShellTab.settings),
                onBack: _tab == ShellTab.settings
                    ? () => _go(ShellTab.dashboard)
                    : null,
                refreshing: c.refreshing,
              ),
              Expanded(child: content),
            ],
          ),
        ),
      ),
      bottomNavigationBar: _MobileBottomBar(
        current: _tab == ShellTab.settings ? ShellTab.dashboard : _tab,
        onSelect: _go,
        receiptsBadge: pending,
      ),
    );
  }
}

class _Sidebar extends StatelessWidget {
  const _Sidebar({
    required this.current,
    required this.onSelect,
    required this.onRefresh,
    required this.onLogout,
  });

  final ShellTab current;
  final ValueChanged<ShellTab> onSelect;
  final VoidCallback onRefresh;
  final VoidCallback onLogout;

  @override
  Widget build(BuildContext context) {
    final c = AccountantScope.of(context);
    final me = c.me;
    return Container(
      width: 240,
      decoration: BoxDecoration(
        color: ChzColors.layer.withValues(alpha: 0.82),
        border: const BorderDirectional(
          end: BorderSide(color: ChzColors.borderSoft),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 12),
            child: Row(
              children: [
                const ChzLogo(size: 40, radius: 11, withShadow: true),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: const [
                      ChzGradientText(
                        'CHIZEN',
                        style: TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 2,
                        ),
                      ),
                      Text(
                        'ACCOUNTANT',
                        style: TextStyle(
                          fontFamily: 'Tajawal',
                          fontSize: 9,
                          letterSpacing: 3,
                          color: ChzColors.gold,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16),
            child: Divider(height: 1, color: ChzColors.borderSoft),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              children: [
                for (final n in _allNav)
                  _SidebarItem(
                    meta: n,
                    active: current == n.tab,
                    onTap: () => onSelect(n.tab),
                    badge: n.tab == ShellTab.receipts ? c.pendingReceiptsCount : 0,
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    gradient: ChzColors.darkGradient,
                    borderRadius: BorderRadius.circular(13),
                    border: Border.all(color: ChzColors.borderSoft),
                  ),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 16,
                        backgroundColor: ChzColors.purple.withValues(alpha: 0.3),
                        child: Text(
                          initialOf(me?.name ?? 'م'),
                          style: const TextStyle(
                            fontFamily: 'Tajawal',
                            fontSize: 12,
                            fontWeight: FontWeight.w900,
                            color: Colors.white,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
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
                                fontSize: 11.5,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                              ),
                            ),
                            Text(
                              me?.isSuper == true ? 'المدير العام' : 'محاسب',
                              style: const TextStyle(
                                fontFamily: 'Tajawal',
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                                color: ChzColors.violet,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: GradientButton(
                        label: c.refreshing ? 'تحديث...' : 'تحديث',
                        icon: Icons.refresh_rounded,
                        gradient: ChzColors.goldGradient,
                        fontSize: 11.5,
                        padding: const EdgeInsets.symmetric(vertical: 9),
                        onPressed: c.refreshing ? null : onRefresh,
                      ),
                    ),
                    const SizedBox(width: 6),
                    ChzIconButton(
                      icon: Icons.logout_rounded,
                      tooltip: 'تسجيل الخروج',
                      color: ChzColors.redLight,
                      background: const Color(0x26EF4444),
                      borderColor: const Color(0x55EF4444),
                      onTap: onLogout,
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

class _SidebarItem extends StatelessWidget {
  const _SidebarItem({
    required this.meta,
    required this.active,
    required this.onTap,
    this.badge = 0,
  });

  final _NavMeta meta;
  final bool active;
  final VoidCallback onTap;
  final int badge;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        clipBehavior: Clip.antiAlias,
        child: Ink(
          decoration: BoxDecoration(
            gradient: active ? ChzColors.brandGradient : null,
            color: active ? null : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
          ),
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
              child: Row(
                children: [
                  Icon(
                    active ? meta.activeIcon : meta.icon,
                    size: 19,
                    color: active ? Colors.white : ChzColors.violet,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      meta.label,
                      style: TextStyle(
                        fontFamily: 'Tajawal',
                        fontSize: 13,
                        fontWeight: active ? FontWeight.w900 : FontWeight.w700,
                        color: active ? Colors.white : ChzColors.violetSoft,
                      ),
                    ),
                  ),
                  if (badge > 0)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                      decoration: BoxDecoration(
                        color: ChzColors.gold,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        badge > 99 ? '99+' : '$badge',
                        style: const TextStyle(
                          fontFamily: 'Tajawal',
                          fontSize: 10,
                          fontWeight: FontWeight.w900,
                          color: Colors.white,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _MobileHeader extends StatelessWidget {
  const _MobileHeader({
    required this.title,
    required this.subtitle,
    required this.onRefresh,
    required this.onSettings,
    required this.refreshing,
    this.onBack,
  });

  final String title;
  final String subtitle;
  final VoidCallback onRefresh;
  final VoidCallback onSettings;
  final bool refreshing;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 8, 10, 8),
      decoration: const BoxDecoration(
        color: Color(0x66100C2E),
        border: Border(bottom: BorderSide(color: ChzColors.borderSoft)),
      ),
      child: Row(
        children: [
          if (onBack != null)
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 6),
              child: ChzIconButton(
                icon: Icons.arrow_forward_rounded,
                tooltip: 'رجوع',
                onTap: onBack,
              ),
            )
          else
            const ChzLogo(size: 36, radius: 10, withShadow: true),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: 'Tajawal',
                    fontSize: 15,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                  ),
                ),
                Text(
                  subtitle,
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
          ChzIconButton(
            icon: Icons.refresh_rounded,
            tooltip: 'تحديث البيانات',
            color: ChzColors.goldLight,
            background: const Color(0x26F59E0B),
            borderColor: const Color(0x55F59E0B),
            size: 34,
            iconSize: 17,
            onTap: refreshing ? null : onRefresh,
          ),
          const SizedBox(width: 6),
          ChzIconButton(
            icon: onBack == null ? Icons.settings_rounded : Icons.settings_outlined,
            tooltip: 'الإعدادات',
            size: 34,
            iconSize: 17,
            onTap: onSettings,
          ),
        ],
      ),
    );
  }
}

class _MobileBottomBar extends StatelessWidget {
  const _MobileBottomBar({
    required this.current,
    required this.onSelect,
    required this.receiptsBadge,
  });

  final ShellTab current;
  final ValueChanged<ShellTab> onSelect;
  final int receiptsBadge;

  @override
  Widget build(BuildContext context) {
    final items = _allNav.where((n) => n.mobile).toList();
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF15102F), Color(0xFF0C0924)],
        ),
        border: Border(top: BorderSide(color: ChzColors.borderSoft)),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 60,
          child: Row(
            children: [
              for (final n in items)
                Expanded(
                  child: _BottomItem(
                    meta: n,
                    active: current == n.tab,
                    badge: n.tab == ShellTab.receipts ? receiptsBadge : 0,
                    onTap: () => onSelect(n.tab),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BottomItem extends StatelessWidget {
  const _BottomItem({
    required this.meta,
    required this.active,
    required this.onTap,
    this.badge = 0,
  });

  final _NavMeta meta;
  final bool active;
  final VoidCallback onTap;
  final int badge;

  @override
  Widget build(BuildContext context) {
    final color = active ? ChzColors.goldLight : ChzColors.violet;
    return InkWell(
      onTap: onTap,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              Icon(active ? meta.activeIcon : meta.icon, size: 21, color: color),
              if (badge > 0)
                PositionedDirectional(
                  top: -5,
                  end: -8,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                    decoration: BoxDecoration(
                      color: ChzColors.red,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      badge > 9 ? '9+' : '$badge',
                      style: const TextStyle(
                        fontFamily: 'Tajawal',
                        fontSize: 8.5,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                        height: 1.2,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 3),
          Text(
            meta.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: 'Tajawal',
              fontSize: 9.5,
              fontWeight: active ? FontWeight.w900 : FontWeight.w700,
              color: active ? Colors.white : ChzColors.violet,
            ),
          ),
          const SizedBox(height: 2),
          AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            width: active ? 16 : 0,
            height: 2.5,
            decoration: BoxDecoration(
              gradient: ChzColors.goldGradient,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        ],
      ),
    );
  }
}
