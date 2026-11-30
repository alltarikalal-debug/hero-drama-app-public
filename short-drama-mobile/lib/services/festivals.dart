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
  Festival('spring27', '新春快乐', DateTime(2027, 2, 6), before: 3, after: 7),
  Festival('lantern27', '元宵节快乐', DateTime(2027, 2, 20)),
  Festival('dragon27', '端午安康', DateTime(2027, 6, 9)),
  Festival('qixi27', '七夕快乐', DateTime(2027, 8, 8)),
  Festival('mid27', '中秋快乐', DateTime(2027, 9, 15)),
  Festival('spring28', '新春快乐', DateTime(2028, 1, 26), before: 3, after: 7),
];

Festival? festivalFor(DateTime now) {
  for (final f in kFestivals) {
    if (f.covers(now)) return f;
  }
  return null;
}
