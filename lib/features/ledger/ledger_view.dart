import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../core/format.dart';
import '../../data/models.dart';
import '../../state/accountant_controller.dart';
import '../../widgets/accountant_widgets.dart';
import '../../widgets/common.dart';
import 'transaction_form.dart';

const List<String> kLedgerFilters = [
  'all',
  'income',
  'expense',
  'advance',
  'deduction',
  'salary',
  'paid',
  'supplier_due',
];

String _filterLabel(String f) => f == 'all' ? 'الكل' : txDisplayLabel(f);

class LedgerView extends StatefulWidget {
  const LedgerView({super.key});

  @override
  State<LedgerView> createState() => _LedgerViewState();
}

class _LedgerViewState extends State<LedgerView> {
  final TextEditingController _search = TextEditingController();
  String _typeFilter = 'all';
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  bool _matchesType(TransactionRecord t, String f) {
    if (f == 'all') return true;
    if (f == 'supplier_due') {
      return t.type == 'supplier_due' || t.type == 'supplier_debt';
    }
    return t.type == f;
  }

  Future<void> _openForm({TransactionRecord? existing}) async {
    final ok = await showTransactionForm(context, existing: existing);
    if (!mounted || ok != true) return;
    showChzSnack(context, existing == null ? '✅ تم حفظ الحركة المالية' : '✅ تم تعديل الحركة');
  }

  Future<void> _delete(TransactionRecord t) async {
    final c = AccountantScope.read(context);
    final ok = await showConfirmDialog(
      context,
      title: 'حذف الحركة',
      message: 'هل تريد حذف حركة "${txDisplayLabel(t.type)}" بمبلغ ${formatInt(t.amount)} ر.ي؟\n\nلا يمكن التراجع عن هذا الإجراء.',
      confirmLabel: 'حذف',
      danger: true,
    );
    if (!ok || !mounted) return;
    final err = await c.deleteTransaction(t.id);
    if (!mounted) return;
    showChzSnack(context, err ?? '✅ تم حذف الحركة', error: err != null);
  }

  @override
  Widget build(BuildContext context) {
    final c = AccountantScope.of(context);
    final range = c.range;
    final periodTx = c.transactions.where((t) => range.contains(t.createdAt)).toList();
    final q = _query.trim().toLowerCase();
    final filtered = periodTx.where((t) {
      if (!_matchesType(t, _typeFilter)) return false;
      if (q.isEmpty) return true;
      return t.userName.toLowerCase().contains(q) ||
          t.reason.toLowerCase().contains(q) ||
          txDisplayLabel(t.type).toLowerCase().contains(q) ||
          txTypeLabel(t.type).toLowerCase().contains(q) ||
          t.orderRef.toLowerCase().contains(q) ||
          t.orderId.toLowerCase().contains(q) ||
          t.supplierName.toLowerCase().contains(q);
    }).toList();

    var manualIncome = 0.0;
    var manualExpense = 0.0;
    var advances = 0.0;
    for (final t in filtered) {
      if (t.status == 'rejected') continue;
      if (t.type == 'income') manualIncome += t.amount;
      if (t.type == 'expense') manualExpense += t.amount;
      if (t.type == 'advance') advances += t.amount;
    }

    int countType(String f) => periodTx.where((t) => _matchesType(t, f)).length;

    return Stack(
      children: [
        ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 110),
          children: [
            const Text(
              'الحركات المالية',
              style: TextStyle(
                fontFamily: 'Tajawal',
                fontSize: 20,
                fontWeight: FontWeight.w900,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 3),
            const Text(
              'كل الدخل والمصروفات والسلف والرواتب والمدفوعات — إضافة وتعديل وحذف',
              style: TextStyle(
                fontFamily: 'Tajawal',
                fontSize: 11.5,
                color: ChzColors.violet,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 12),
            const PeriodSelector(),
            const SizedBox(height: 12),
            TextField(
              controller: _search,
              style: chzInputStyle,
              decoration: chzInput(
                hint: '🔍 ابحث بالاسم أو السبب أو النوع...',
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
            const SizedBox(height: 10),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final f in kLedgerFilters)
                    Padding(
                      padding: const EdgeInsetsDirectional.only(end: 6),
                      child: ChipPill(
                        label: '${_filterLabel(f)} (${countType(f)})',
                        active: _typeFilter == f,
                        onTap: () => setState(() => _typeFilter = f),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            ChzCard(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              child: Row(
                children: [
                  Expanded(
                    child: _MiniStat(
                      label: 'إيرادات يدوية',
                      value: formatInt(manualIncome),
                      color: ChzColors.greenLight,
                    ),
                  ),
                  Container(width: 1, height: 32, color: ChzColors.borderSoft),
                  Expanded(
                    child: _MiniStat(
                      label: 'مصروفات عامة',
                      value: formatInt(manualExpense),
                      color: ChzColors.redLight,
                    ),
                  ),
                  Container(width: 1, height: 32, color: ChzColors.borderSoft),
                  Expanded(
                    child: _MiniStat(
                      label: 'سلف',
                      value: formatInt(advances),
                      color: ChzColors.amberLight,
                    ),
                  ),
                  Container(width: 1, height: 32, color: ChzColors.borderSoft),
                  Expanded(
                    child: _MiniStat(
                      label: 'الحركات',
                      value: '${filtered.length}',
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            if (filtered.isEmpty)
              const EmptyState(
                icon: '🧾',
                text: 'لا توجد حركات مالية مطابقة للفلتر أو الفترة المحددة.\nاضغط زر «حركة جديدة» لتسجيل أول حركة.',
              )
            else
              for (final t in filtered)
                TransactionCard(
                  tx: t,
                  onEdit: () => _openForm(existing: t),
                  onDelete: () => _delete(t),
                ),
          ],
        ),
        PositionedDirectional(
          end: 16,
          bottom: 16,
          child: FloatingActionButton.extended(
            heroTag: 'ledger_fab',
            backgroundColor: ChzColors.gold,
            foregroundColor: Colors.white,
            elevation: 6,
            onPressed: () => _openForm(),
            icon: const Icon(Icons.add_rounded),
            label: const Text(
              'حركة جديدة',
              style: TextStyle(
                fontFamily: 'Tajawal',
                fontWeight: FontWeight.w900,
                fontSize: 13,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _MiniStat extends StatelessWidget {
  const _MiniStat({required this.label, required this.value, required this.color});

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            value,
            style: TextStyle(
              fontFamily: 'Tajawal',
              fontSize: 14,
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
