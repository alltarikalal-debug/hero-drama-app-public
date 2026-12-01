import '../core/zt.dart';
/// Festival splash variant: a greeting line and accent for days around a
/// festival. Dates 2027-2028 checked against timeanddate.com/holidays/china/2027
/// and calendarowl.com (Spring Festival 2028: 2028-01-26 from the 2028-01-25 eve).
class Festival {
  const Festival(this.id, this.greeting, this.date, {this.before = 2, this.after = 2});
  final String id, greeting;
  final DateTime date;
  final int before, after;
  bool covers(DateTime d) {
    final day = DateTime(d.year, d.month, d.day);
    return !day.isBefore(date.subtract(Duration(days: before))) && !day.isAfter(date.add(Duration(days: after)));
  }
}

final kFestivals = <Festival>[
  Festival('spring27', zt('新春快乐', 'Happy New Year'), DateTime(2027, 2, 6), before: 3, after: 7),
  Festival('lantern27', zt('元宵节快乐', 'Happy Lantern Festival'), DateTime(2027, 2, 20)),
  Festival('dragon27', zt('端午安康', 'Happy Dragon Boat Festival'), DateTime(2027, 6, 9)),
  Festival('qixi27', zt('七夕快乐', 'Happy Qixi'), DateTime(2027, 8, 8)),
  Festival('mid27', zt('中秋快乐', 'Happy Mid-Autumn'), DateTime(2027, 9, 15)),
  Festival('spring28', zt('新春快乐', 'Happy New Year'), DateTime(2028, 1, 26), before: 3, after: 7),
];

Festival? festivalFor(DateTime now) {
  for (final f in kFestivals) {
    if (f.covers(now)) return f;
  }
  return null;
}
