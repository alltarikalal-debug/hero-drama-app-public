import 'dart:math' as math;

/// Everything a companion says is simplified Chinese (the app is Chinese
/// first; no Arabic next to characters). One place, easy to review.
class CharacterLines {
  CharacterLines._();

  static final math.Random _r = math.Random();

  static const Map<String, List<String>> _lines = {
    'tab0': ['欢迎回来。点“立即播放”，我就安静地陪着你。', '今天想看哪一部？我陪你。'],
    'tab2': ['每日奖励在这里，一小步也算数。', '今天的奖励别忘了领取。'],
    'tab3': ['你的片单在等你。', '收藏的剧都在这里。'],
    'tab4': ['这是你的主页：世界、等级、设置。'],
    'endEpisode': ['这一集真精彩，下一集马上开始。', '好戏连台，继续吧。'],
    'rain': ['下雨了，我撑把伞。', '雨声真好听。', '别淋湿了，靠过来些。'],
    'storm': ['哇！好响的雷！', '雷声吓了我一跳。'],
    'lightning': ['快看，闪电！'],
    'clouds': ['那朵云好大。', '抬头看，云在走。'],
    'snow': ['下雪了，伸手接一片。', '雪落无声，真安静。'],
    'petals': ['花瓣随风飘来了。', '风里有花香。'],
    'sparks': ['火星飞起来了。', '金光闪闪，真好看。'],
    'lantern': ['有灯笼落下来了，快点一下！', '接住这盏灯笼。'],
    'lanternGot': ['接到了，经验加一点。'],
    'night': ['夜深了，我有点困了。', '晚安，明天再追剧。'],
    'dawn': ['天亮了，新的一天。', '清晨好，今天也一起看剧。'],
    'sleepy': ['呼……我先打个盹。'],
    'seal': ['整部看完了，盖个金印留念。'],
    'continue': ['从上次停下的地方继续吧。'],
    'calm': ['安静模式：只有声音，没有动画。'],
    'watcher': ['刚才那一幕，我也看呆了。', '那一刻我心跳都快了。', '名场面！你看到了吗？'],
    'newYear': ['新春快乐，万事如意！'],
    'autumn': ['秋叶落了，一页一页翻过。'],
  };

  static String of(String key, {int? salt}) {
    final l = _lines[key];
    if (l == null || l.isEmpty) return '';
    return l[(salt ?? _r.nextInt(1 << 20)) % l.length];
  }

  static bool has(String key) => _lines.containsKey(key);
}
