const List<String> _arMonths = [
  'يناير',
  'فبراير',
  'مارس',
  'أبريل',
  'مايو',
  'يونيو',
  'يوليو',
  'أغسطس',
  'سبتمبر',
  'أكتوبر',
  'نوفمبر',
  'ديسمبر',
];

/// تنسيق الأعداد بفواصل الآلاف (123,456).
String formatInt(num? n) {
  final v = (n ?? 0).round();
  final negative = v < 0;
  final s = v.abs().toString();
  final buf = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) buf.write(',');
    buf.write(s[i]);
  }
  return '${negative ? '-' : ''}$buf';
}

String formatMoney(num? n) => '${formatInt(n)} ر.ي';

String formatMoneyShort(num? n) => '${formatInt(n)} ر';

String formatDate(DateTime? d) {
  if (d == null) return '—';
  final local = d.toLocal();
  return '${local.day} ${_arMonths[local.month - 1]}';
}

String formatDateTime(DateTime? d) {
  if (d == null) return '—';
  final local = d.toLocal();
  final hh = local.hour.toString().padLeft(2, '0');
  final mm = local.minute.toString().padLeft(2, '0');
  return '${formatDate(local)} · $hh:$mm';
}

String last6(String id) => id.length <= 6 ? id : id.substring(id.length - 6);

/// رقم صحيح بدون لاحقة عملة (تُستخدم في النصوص والإشعارات).
String formatPlain(num? n) => '${(n ?? 0).round()}';

String initialOf(String s) {
  final t = s.trim();
  if (t.isEmpty) return '?';
  return t.substring(0, 1).toUpperCase();
}
