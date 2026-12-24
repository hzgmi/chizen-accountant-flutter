import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../core/format.dart';
import '../../data/accountant_calc.dart';
import '../../data/models.dart';
import '../../state/accountant_controller.dart';
import '../../widgets/accountant_widgets.dart';
import '../../widgets/common.dart';

String _netText(double v) {
  if (v > 0.5) return 'زيادة له ${formatInt(v)} ر.ي';
  if (v < -0.5) return 'نقص عليه ${formatInt(v.abs())} ر.ي';
  return 'متوازن (0 ر.ي)';
}

Color _netColor(double v) {
  if (v > 0.5) return ChzColors.greenLight;
  if (v < -0.5) return ChzColors.redLight;
  return ChzColors.blueLight;
}

String _txEffectHint(String type) {
  switch (type) {
    case 'advance':
      return 'السلفة تُسجَّل ديناً على الموظف فينقص مركزه.';
    case 'deduction':
      return 'الخصم يُخفّض ما على الموظف فيرتفع مركزه.';
    case 'salary':
      return 'الراتب المدفوع يُخفّض ما على الموظف فيرتفع مركزه.';
    case 'paid':
      return 'الدفعة/السداد تُخفّض ما على الموظف فيرتفع مركزه.';
    default:
      return '';
  }
}

const List<String> kManualTxTypes = [
  'income',
  'expense',
  'advance',
  'deduction',
  'salary',
  'paid',
];

class _Person {
  const _Person({required this.id, required this.name, required this.role});

  final String id;
  final String name;
  final String role;

  bool get isGeneral => id.isEmpty;
}

Future<bool?> showTransactionForm(
  BuildContext context, {
  TransactionRecord? existing,
  String? presetType,
  String? presetUserId,
  bool lockType = false,
  bool lockUser = false,
}) {
  final c = AccountantScope.read(context);
  return showChzDialog<bool>(
    context,
    title: existing == null ? '➕ حركة مالية جديدة' : '✏️ تعديل الحركة',
    child: _TransactionForm(
      controller: c,
      existing: existing,
      presetType: presetType,
      presetUserId: presetUserId,
      lockType: lockType,
      lockUser: lockUser,
    ),
  );
}

class _TransactionForm extends StatefulWidget {
  const _TransactionForm({
    required this.controller,
    this.existing,
    this.presetType,
    this.presetUserId,
    this.lockType = false,
    this.lockUser = false,
  });

  final AccountantController controller;
  final TransactionRecord? existing;
  final String? presetType;
  final String? presetUserId;
  final bool lockType;
  final bool lockUser;

  @override
  State<_TransactionForm> createState() => _TransactionFormState();
}

class _TransactionFormState extends State<_TransactionForm> {
  late String _type;
  late String _userId;
  late String _userName;
  late String _userRole;
  late final TextEditingController _amount;
  late final TextEditingController _reason;
  bool _saving = false;
  String? _error;

  bool get _isEdit => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final ex = widget.existing;
    var t = ex?.type ?? widget.presetType ?? 'expense';
    if (!kManualTxTypes.contains(t)) {
      if (ex != null) {
        // أنواع مثل supplier_due لا تُعدّل من هنا (تُدار من شاشة المديونيات)
        t = t == 'supplier_due' || t == 'supplier_debt' ? t : 'expense';
      } else {
        t = 'expense';
      }
    }
    _type = t;
    _userId = ex?.userId ?? widget.presetUserId ?? '';
    _userName = ex?.userName ?? '';
    _userRole = ex?.userRole ?? '';
    if (_userId.isNotEmpty && _userName.isEmpty) {
      final u = _findStaff(_userId, widget.controller);
      if (u != null) {
        _userName = u.name;
        _userRole = u.role;
      }
    }
    _amount = TextEditingController(
      text: ex == null ? '' : (ex.amount == ex.amount.roundToDouble() ? ex.amount.round().toString() : ex.amount.toString()),
    );
    _reason = TextEditingController(text: ex?.reason ?? '');
  }

  @override
  void dispose() {
    _amount.dispose();
    _reason.dispose();
    super.dispose();
  }

  List<_Person> get _people {
    final list = <_Person>[];
    final seen = <String>{};
    for (final e in widget.controller.employees) {
      if (!seen.add(e.uid)) continue;
      list.add(_Person(id: e.uid, name: e.name, role: e.user.role));
    }
    if (_userId.isNotEmpty && seen.add(_userId)) {
      list.add(_Person(
        id: _userId,
        name: _userName.isNotEmpty ? _userName : 'مستخدم',
        role: _userRole,
      ));
    }
    return list;
  }

  static _Person? _findStaff(String id, AccountantController c) {
    for (final e in c.employees) {
      if (e.uid == id) {
        return _Person(id: e.uid, name: e.name, role: e.user.role);
      }
    }
    return null;
  }

  bool get _allowsGeneral => _type == 'income' || _type == 'expense';

  Future<void> _pickPerson() async {
    if (widget.lockUser) return;
    final people = _people;
    final picked = await showModalBottomSheet<_Person>(
      context: context,
      backgroundColor: ChzColors.cardBottom,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => _PersonPickerSheet(
        people: people,
        allowGeneral: _allowsGeneral,
        selectedId: _userId,
      ),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _userId = picked.id;
      _userName = picked.isGeneral ? 'عام' : picked.name;
      _userRole = picked.isGeneral ? 'general' : picked.role;
    });
  }

  Future<void> _save() async {
    if (_saving) return;
    FocusScope.of(context).unfocus();
    final amount = double.tryParse(_amount.text.trim().replaceAll(',', '')) ?? 0;
    if (amount <= 0) {
      setState(() => _error = 'أدخل مبلغاً صحيحاً أكبر من صفر');
      return;
    }
    if (!_allowsGeneral && _userId.trim().isEmpty) {
      setState(() => _error = 'اختر الموظف أو الجهة المرتبطة بالحركة');
      return;
    }
    if (_type == 'supplier_due' || _type == 'supplier_debt') {
      setState(() => _error = 'حركات ديون الموردين تُعدّل من شاشة المديونيات');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final userId = _allowsGeneral ? _userId.trim() : _userId.trim();
    final userName = userId.isEmpty
        ? 'عام'
        : (_userName.trim().isNotEmpty ? _userName.trim() : 'موظف');
    final userRole = userId.isEmpty
        ? 'general'
        : (_userRole.trim().isNotEmpty ? _userRole.trim() : 'employee');
    String? err;
    if (_isEdit) {
      err = await widget.controller.updateTransaction(
        id: widget.existing!.id,
        type: _type,
        userId: userId,
        userName: userName,
        userRole: userRole,
        amount: amount,
        reason: _reason.text.trim(),
      );
    } else {
      err = await widget.controller.addTransaction(
        type: _type,
        userId: userId,
        userName: userName,
        userRole: userRole,
        amount: amount,
        reason: _reason.text.trim(),
      );
    }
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
    final ex = widget.existing;
    final typeOptions = <String>[
      ...kManualTxTypes,
      if (ex != null &&
          (ex.type == 'supplier_due' || ex.type == 'supplier_debt') &&
          !kManualTxTypes.contains(ex.type))
        ex.type,
    ];
    final currentType = typeOptions.contains(_type) ? _type : 'expense';
    final amountNow =
        double.tryParse(_amount.text.trim().replaceAll(',', '')) ?? 0;
    final emp = widget.controller.employeeByUid[_userId];
    const balanceTypes = {'advance', 'deduction', 'salary', 'paid'};
    EmployeeBalanceProjection? proj;
    if (emp != null &&
        balanceTypes.contains(_type) &&
        (ex == null || ex.userId == _userId)) {
      proj = projectEmployeeBalance(
        emp,
        addType: _type,
        addAmount: amountNow > 0 ? amountNow : 0,
        removeType: ex != null && balanceTypes.contains(ex.type)
            ? ex.type
            : null,
        removeAmount: ex != null && balanceTypes.contains(ex.type)
            ? ex.amount
            : 0,
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_error != null) InlineError(text: _error!),
        const Text('نوع الحركة', style: chzFieldLabel),
        const SizedBox(height: 6),
        DropdownButtonFormField<String>(
          value: currentType,
          isExpanded: true,
          dropdownColor: ChzColors.cardBottom,
          style: chzInputStyle,
          decoration: chzInput(),
          items: [
            for (final t in typeOptions)
              DropdownMenuItem<String>(
                value: t,
                child: Row(
                  children: [
                    Icon(txIcon(t), size: 16, color: txColor(t)),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        txDisplayLabel(t),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: chzInputStyle.copyWith(color: txColor(t)),
                      ),
                    ),
                  ],
                ),
              ),
          ],
          onChanged: (widget.lockType ||
                  _type == 'supplier_due' ||
                  _type == 'supplier_debt')
              ? null
              : (v) {
                  if (v == null) return;
                  setState(() {
                    _type = v;
                  });
                },
        ),
        const SizedBox(height: 6),
        Text(
          _type == 'income'
              ? 'إيراد إضافي يدوي (غير مرتبط بطلبات التطبيق)'
              : _type == 'expense'
                  ? 'مصروف عام: إيجار، إعلانات، كهرباء، نقل...'
                  : _type == 'advance'
                      ? 'سلفة/تقدمة لموظف — تُسجّل كدين على الموظف'
                      : _type == 'deduction'
                          ? 'خصم على الموظف يسدد جزءاً من سلفته'
                          : _type == 'salary'
                              ? 'صرف راتب شهري للموظف'
                              : 'دفعة/سداد لموظف',
          style: const TextStyle(
            fontFamily: 'Tajawal',
            fontSize: 10.5,
            color: ChzColors.violet,
            height: 1.5,
          ),
        ),
        const SizedBox(height: 12),
        const Text('الموظف / الجهة', style: chzFieldLabel),
        const SizedBox(height: 6),
        ChzCard(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          radius: 12,
          gradient: const LinearGradient(colors: [ChzColors.fieldFill, ChzColors.fieldFill]),
          child: InkWell(
            onTap: widget.lockUser ? null : _pickPerson,
            child: Row(
              children: [
                Icon(Icons.person_search_rounded, size: 18, color: ChzColors.violet),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _userId.isEmpty
                        ? (_allowsGeneral ? 'عام (بدون موظف)' : 'اختر الموظف...')
                        : '${_userName.isNotEmpty ? _userName : _userId}${_userRole.isNotEmpty ? ' — ${roleDisplayName(_userRole)}' : ''}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: chzInputStyle.copyWith(
                      color: _userId.isEmpty && !_allowsGeneral
                          ? ChzColors.violet.withValues(alpha: 0.7)
                          : Colors.white,
                    ),
                  ),
                ),
                if (!widget.lockUser)
                  Icon(Icons.expand_more_rounded, size: 18, color: ChzColors.violet),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        const Text('المبلغ (ر.ي)', style: chzFieldLabel),
        const SizedBox(height: 6),
        TextField(
          controller: _amount,
          enabled: !_saving,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          textDirection: TextDirection.ltr,
          style: chzInputStyle,
          decoration: chzInput(hint: '0'),
          onChanged: (_) => setState(() {}),
        ),
        if (proj != null && emp != null) ...[
          const SizedBox(height: 12),
          ChzCard(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
            radius: 12,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const Icon(Icons.balance_rounded,
                        size: 16, color: ChzColors.amberLight),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'أثر الحركة على رصيد ${emp.name}',
                        style: const TextStyle(
                          fontFamily: 'Tajawal',
                          fontSize: 12.5,
                          fontWeight: FontWeight.w900,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                SummaryLine(
                  label: 'المركز الحالي',
                  value: _netText(proj.beforeNet),
                  valueColor: _netColor(proj.beforeNet),
                ),
                SummaryLine(
                  label: 'المركز بعد الحفظ',
                  value: _netText(proj.afterNet),
                  bold: true,
                  valueColor: _netColor(proj.afterNet),
                ),
                const SizedBox(height: 6),
                Text(
                  [
                    _txEffectHint(_type),
                    if (ex != null && ex.userId == _userId)
                      'مع إزالة أثر الحركة السابقة (${txDisplayLabel(ex.type)} ${formatInt(ex.amount)} ر.ي).',
                    if (amountNow > 0)
                      proj.delta > 0.5
                          ? 'النتيجة: يرتفع مركزه لصالحه بمقدار ${formatInt(proj.delta)} ر.ي.'
                          : (proj.delta < -0.5
                              ? 'النتيجة: ينخفض مركزه ويزيد ما عليه بمقدار ${formatInt(proj.delta.abs())} ر.ي.'
                              : 'النتيجة: لا تغيير على مركزه.')
                    else
                      'أدخل المبلغ لمعاينة الأثر.',
                  ].where((s) => s.trim().isNotEmpty).join('\n'),
                  style: const TextStyle(
                    fontFamily: 'Tajawal',
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    color: ChzColors.violet,
                    height: 1.6,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'النسب المستحقة ${formatInt(emp.commissionsPending)} ر.ي • السلف القائمة ${formatInt(emp.outstanding > 0 ? emp.outstanding : 0)} ر.ي',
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
        const SizedBox(height: 12),
        const Text('السبب / الملاحظات', style: chzFieldLabel),
        const SizedBox(height: 6),
        TextField(
          controller: _reason,
          enabled: !_saving,
          maxLines: 2,
          style: chzInputStyle,
          decoration: chzInput(
            hint: _type == 'salary' ? 'مثال: راتب شهر ديسمبر 2026' : 'مثال: سلفة نصف الشهر...',
          ),
        ),
        const SizedBox(height: 18),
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
                label: _isEdit ? 'حفظ التعديلات' : 'حفظ الحركة',
                icon: Icons.save_rounded,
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

class _PersonPickerSheet extends StatefulWidget {
  const _PersonPickerSheet({
    required this.people,
    required this.allowGeneral,
    required this.selectedId,
  });

  final List<_Person> people;
  final bool allowGeneral;
  final String selectedId;

  @override
  State<_PersonPickerSheet> createState() => _PersonPickerSheetState();
}

class _PersonPickerSheetState extends State<_PersonPickerSheet> {
  final TextEditingController _search = TextEditingController();
  String _q = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final q = _q.trim().toLowerCase();
    final filtered = widget.people.where((p) {
      if (q.isEmpty) return true;
      return p.name.toLowerCase().contains(q) ||
          roleDisplayName(p.role).toLowerCase().contains(q);
    }).toList();
    final maxH = MediaQuery.of(context).size.height * 0.72;
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxH),
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            14,
            12,
            14,
            12 + MediaQuery.of(context).viewInsets.bottom,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: ChzColors.violet.withValues(alpha: 0.35),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'اختر الموظف / الجهة',
                style: TextStyle(
                  fontFamily: 'Tajawal',
                  fontSize: 15,
                  fontWeight: FontWeight.w900,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _search,
                style: chzInputStyle,
                decoration: chzInput(
                  hint: '🔍 ابحث بالاسم أو الدور...',
                  prefixIcon: const Padding(
                    padding: EdgeInsetsDirectional.only(start: 12, end: 6),
                    child: Icon(Icons.search_rounded, size: 18, color: ChzColors.violet),
                  ),
                ),
                onChanged: (v) => setState(() => _q = v),
              ),
              const SizedBox(height: 10),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    if (widget.allowGeneral && q.isEmpty)
                      _personTile(
                        _Person(id: '', name: 'عام (بدون موظف)', role: 'general'),
                      ),
                    if (filtered.isEmpty && !(widget.allowGeneral && q.isEmpty))
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 24),
                        child: Text(
                          'لا توجد نتائج',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontFamily: 'Tajawal',
                            color: ChzColors.violet,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    for (final p in filtered) _personTile(p),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _personTile(_Person p) {
    final selected = (widget.selectedId.isEmpty && p.isGeneral) ||
        (widget.selectedId.isNotEmpty && p.id == widget.selectedId);
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Material(
        color: selected ? const Color(0x267C3AED) : const Color(0x12000000),
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => Navigator.of(context).pop(p),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 16,
                  backgroundColor: p.isGeneral
                      ? ChzColors.gold.withValues(alpha: 0.2)
                      : ChzColors.purple.withValues(alpha: 0.25),
                  child: Text(
                    initialOf(p.name),
                    style: const TextStyle(
                      fontFamily: 'Tajawal',
                      fontSize: 12,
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
                        p.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontFamily: 'Tajawal',
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                      if (!p.isGeneral)
                        Text(
                          roleDisplayName(p.role),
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
                if (selected)
                  const Icon(Icons.check_circle_rounded, size: 18, color: ChzColors.greenLight),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
