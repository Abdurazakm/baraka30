/// Civil dates only. Never change a prayer instant or the daily reset boundary.
class EthiopianDate {
  final int year, month, day;
  const EthiopianDate(this.year, this.month, this.day);
  static const names = [
    'Meskerem',
    'Tikimt',
    'Hidar',
    'Tahsas',
    'Tir',
    'Yekatit',
    'Megabit',
    'Miazia',
    'Ginbot',
    'Sene',
    'Hamle',
    'Nehase',
    'Pagume',
  ];
  static const amharic = [
    'መስከረም',
    'ጥቅምት',
    'ኅዳር',
    'ታኅሣሥ',
    'ጥር',
    'የካቲት',
    'መጋቢት',
    'ሚያዝያ',
    'ግንቦት',
    'ሰኔ',
    'ሐምሌ',
    'ነሐሴ',
    'ጳጉሜ',
  ];
  factory EthiopianDate.fromCivil(DateTime local) {
    final elapsed = DateTime.utc(
      local.year,
      local.month,
      local.day,
    ).difference(DateTime.utc(2019, 9, 12)).inDays;
    final cycleDay = elapsed % 1461;
    final cycle = (elapsed - cycleDay) ~/ 1461;
    final pos = (cycleDay ~/ 365).clamp(0, 3);
    final dayOfYear = cycleDay - 365 * pos;
    return EthiopianDate(
      2012 + cycle * 4 + pos,
      dayOfYear ~/ 30 + 1,
      dayOfYear % 30 + 1,
    );
  }
  String label(bool am) => '${(am ? amharic : names)[month - 1]} $day, $year';
  static String clock(DateTime local, {bool am = false}) {
    final h = (local.hour + 6) % 12;
    final daylight = local.hour >= 6 && local.hour < 18;
    return '${h == 0 ? 12 : h}:${local.minute.toString().padLeft(2, '0')} ${daylight ? (am ? "ቀን" : "day") : (am ? "ሌሊት" : "night")}';
  }
}
