const _months = <String>[
  'janvier',
  'février',
  'mars',
  'avril',
  'mai',
  'juin',
  'juillet',
  'août',
  'septembre',
  'octobre',
  'novembre',
  'décembre',
];

String formatCount(int value) {
  if (value <= 0) return '0';
  if (value < 1000) return '$value';
  if (value < 10000) {
    final tenths = (value / 100).round();
    final whole = tenths ~/ 10;
    final decimal = tenths % 10;
    return decimal == 0 ? '$whole k' : '$whole,$decimal k';
  }
  return '${(value / 1000).round()} k';
}

/// « 2026-12-07T20:04:11.000Z » → « 7 décembre 2026 », sans dépendre d'`intl`.
String formatPublishedTime(String? iso) {
  if (iso == null) return '';
  final date = DateTime.tryParse(iso);
  if (date == null) return '';
  final local = date.toLocal();
  return '${local.day} ${_months[local.month - 1]} ${local.year}';
}

const _twoDigits = ['00', '01', '02', '03', '04', '05', '06', '07', '08', '09'];

String formatClock(DateTime date) {
  final hour = date.hour < 10 ? _twoDigits[date.hour] : '${date.hour}';
  final minute = date.minute < 10 ? _twoDigits[date.minute] : '${date.minute}';
  return '$hour:$minute';
}
