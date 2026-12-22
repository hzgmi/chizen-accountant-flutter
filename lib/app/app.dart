import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import '../features/auth/login_screen.dart';
import '../features/shell/accountant_shell.dart';
import '../state/accountant_controller.dart';
import '../widgets/common.dart';
import 'theme.dart';

class ChizenAccountantApp extends StatefulWidget {
  const ChizenAccountantApp({super.key});

  @override
  State<ChizenAccountantApp> createState() => _ChizenAccountantAppState();
}

class _ChizenAccountantAppState extends State<ChizenAccountantApp> {
  late final AccountantController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AccountantController();
    _controller.start();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AccountantScope(
      controller: _controller,
      child: MaterialApp(
        title: 'CHIZEN Accountant',
        debugShowCheckedModeBanner: false,
        theme: buildAccountantTheme(),
        locale: const Locale('ar'),
        supportedLocales: const [Locale('ar'), Locale('en')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        scrollBehavior: const _AccountantScrollBehavior(),
        home: const _RootGate(),
      ),
    );
  }
}

class _AccountantScrollBehavior extends MaterialScrollBehavior {
  const _AccountantScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => {
        ...super.dragDevices,
        PointerDeviceKind.mouse,
        PointerDeviceKind.trackpad,
      };
}

class _RootGate extends StatelessWidget {
  const _RootGate();

  @override
  Widget build(BuildContext context) {
    final c = AccountantScope.of(context);

    if (c.me != null && c.status == AccountantStatus.ready) {
      return const AccountantShell();
    }

    if (c.status == AccountantStatus.failure) {
      return MessageScreen(
        icon: c.me == null ? '⚠️' : '📡',
        title: 'تعذر تحميل البيانات',
        message: c.dataError ?? 'حدث خطأ غير متوقع',
        actionLabel: '🔄 إعادة المحاولة',
        onAction: c.retry,
        secondaryLabel: c.me != null ? 'تسجيل الخروج' : null,
        onSecondary: c.me != null ? c.signOut : null,
      );
    }

    if (c.status == AccountantStatus.signedOut && c.me == null) {
      return const LoginScreen();
    }

    if (c.status == AccountantStatus.loading && c.me != null) {
      return const BootScreen(message: 'جاري تحميل البيانات المالية...');
    }

    return const BootScreen(message: 'جاري تجهيز تطبيق المحاسب...');
  }
}
