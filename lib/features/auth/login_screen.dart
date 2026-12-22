import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../state/accountant_controller.dart';
import '../../widgets/common.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final TextEditingController _email = TextEditingController();
  final TextEditingController _password = TextEditingController();
  bool _obscure = true;
  bool _sendingReset = false;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    final controller = AccountantScope.read(context);
    final email = _email.text.trim();
    final pass = _password.text;
    if (email.isEmpty || !email.contains('@')) {
      showChzSnack(context, '⚠️ أدخل بريداً إلكترونياً صحيحاً', error: true);
      return;
    }
    if (pass.isEmpty) {
      showChzSnack(context, '⚠️ أدخل كلمة السر', error: true);
      return;
    }
    await controller.signIn(email, pass);
  }

  Future<void> _reset() async {
    FocusScope.of(context).unfocus();
    final controller = AccountantScope.read(context);
    final email = _email.text.trim();
    if (email.isEmpty || !email.contains('@')) {
      showChzSnack(
        context,
        '⚠️ أدخل بريدك الإلكتروني أولاً لإرسال رابط الاستعادة',
        error: true,
      );
      return;
    }
    setState(() => _sendingReset = true);
    final err = await controller.sendPasswordReset(email);
    if (!mounted) return;
    setState(() => _sendingReset = false);
    if (err == null) {
      showChzSnack(
        context,
        '✅ تم إرسال رابط إعادة تعيين كلمة السر إلى $email',
        duration: const Duration(seconds: 4),
      );
    } else {
      showChzSnack(context, '❌ $err', error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = AccountantScope.of(context);
    final busy = controller.signingIn;
    return Scaffold(
      backgroundColor: ChzColors.bg,
      body: Container(
        decoration: const BoxDecoration(gradient: ChzColors.scaffoldGradient),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 430),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const ChzLogo(size: 88, radius: 24, withShadow: true),
                    const SizedBox(height: 14),
                    ChzGradientText(
                      'CHIZEN',
                      style: const TextStyle(
                        fontSize: 32,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 3,
                      ),
                    ),
                    const SizedBox(height: 2),
                    const Text(
                      'ACCOUNTANT',
                      style: TextStyle(
                        fontFamily: 'Tajawal',
                        fontSize: 10,
                        letterSpacing: 4,
                        color: ChzColors.gold,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 26),
                    ChzCard(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Text(
                            'تسجيل دخول المحاسب',
                            style: TextStyle(
                              fontFamily: 'Tajawal',
                              fontSize: 18,
                              fontWeight: FontWeight.w900,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            'الإدارة المالية لـ CHIZEN — الدخل والمصروفات والموظفون والمديونيات والأرباح',
                            style: TextStyle(
                              fontFamily: 'Tajawal',
                              fontSize: 12,
                              color: ChzColors.violet,
                              height: 1.5,
                            ),
                          ),
                          const SizedBox(height: 18),
                          if (controller.authError != null)
                            InlineError(text: controller.authError!),
                          TextField(
                            controller: _email,
                            enabled: !busy,
                            keyboardType: TextInputType.emailAddress,
                            textDirection: TextDirection.ltr,
                            textInputAction: TextInputAction.next,
                            style: chzInputStyle,
                            decoration: chzInput(
                              hint: 'accountant@example.com',
                              label: 'البريد الإلكتروني',
                              prefixIcon: const Padding(
                                padding: EdgeInsetsDirectional.only(start: 12, end: 6),
                                child: Icon(Icons.alternate_email_rounded,
                                    color: ChzColors.gold, size: 19),
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: _password,
                            enabled: !busy,
                            obscureText: _obscure,
                            textDirection: TextDirection.ltr,
                            style: chzInputStyle,
                            onSubmitted: (_) => _submit(),
                            decoration: chzInput(
                              hint: '••••••••',
                              label: 'كلمة السر',
                              prefixIcon: const Padding(
                                padding: EdgeInsetsDirectional.only(start: 12, end: 6),
                                child: Icon(Icons.lock_outline_rounded,
                                    color: ChzColors.gold, size: 19),
                              ),
                              suffixIcon: IconButton(
                                onPressed: () => setState(() => _obscure = !_obscure),
                                icon: Icon(
                                  _obscure
                                      ? Icons.visibility_off_rounded
                                      : Icons.visibility_rounded,
                                  color: ChzColors.gold,
                                  size: 19,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 18),
                          GradientButton(
                            label: 'تسجيل الدخول',
                            icon: Icons.login_rounded,
                            gradient: ChzColors.goldGradient,
                            expand: true,
                            busy: busy,
                            fontSize: 14,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            onPressed: busy ? null : _submit,
                          ),
                          const SizedBox(height: 12),
                          TextButton(
                            onPressed: busy || _sendingReset ? null : _reset,
                            child: Text(
                              _sendingReset
                                  ? 'جاري الإرسال...'
                                  : 'نسيت كلمة السر؟ إعادة تعيين',
                              style: const TextStyle(
                                fontFamily: 'Tajawal',
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: ChzColors.violet,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'متاح لحساب المحاسب (accountant) والمدير العام (super_admin)',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: 'Tajawal',
                        fontSize: 11,
                        color: ChzColors.violet.withValues(alpha: 0.6),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
