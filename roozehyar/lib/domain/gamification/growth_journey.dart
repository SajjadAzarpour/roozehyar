/// Device-local, cosmetic progression. XP rewards recorded habits and learning;
/// neither a longer fast nor a lower calorie intake makes a reward more valuable.
library;

enum GrowthRewardKind {
  badge,
  title,
  frame,
  trail,
  chest,
  sticker,
  avatar,
  crown,
}

extension GrowthRewardKindLabel on GrowthRewardKind {
  String get labelFa => switch (this) {
    GrowthRewardKind.badge => 'نشان',
    GrowthRewardKind.title => 'عنوان',
    GrowthRewardKind.frame => 'قاب آواتار',
    GrowthRewardKind.trail => 'جلوه مسیر',
    GrowthRewardKind.chest => 'صندوق باغ',
    GrowthRewardKind.sticker => 'برچسب',
    GrowthRewardKind.avatar => 'آواتار',
    GrowthRewardKind.crown => 'تاج و آواتار ویژه',
  };
}

class GrowthAvatar {
  const GrowthAvatar({
    required this.id,
    required this.nameFa,
    required this.unlockLevel,
    required this.assetKey,
    required this.icon,
  });
  final String id;
  final String nameFa;
  final int unlockLevel;

  /// Cell name in the illustrated companion atlas, independent of its file path.
  final String assetKey;
  final String icon;
}

class GrowthChapter {
  const GrowthChapter({
    required this.number,
    required this.titleFa,
    required this.subtitleFa,
    required this.assetKey,
    required this.biome,
    required this.icon,
    required this.colorHex,
    required this.avatarId,
  });
  final int number;
  final String titleFa;
  final String subtitleFa;
  final String assetKey;
  final String biome;
  final String icon;

  /// ARGB value; the domain has no dependency on Flutter's Color.
  final int colorHex;
  final String avatarId;
  int get startLevel => (number - 1) * GrowthJourney.levelsPerChapter + 1;
  int get endLevel => number * GrowthJourney.levelsPerChapter;
}

class GrowthReward {
  const GrowthReward({
    required this.id,
    required this.level,
    required this.kind,
    required this.titleFa,
    required this.detailFa,
    required this.icon,
    required this.assetKey,
    this.avatarId,
  });
  final String id;
  final int level;
  final GrowthRewardKind kind;
  final String titleFa;
  final String detailFa;
  final String icon;
  final String assetKey;
  final String? avatarId;
  int get chapterNumber => (level - 1) ~/ GrowthJourney.levelsPerChapter + 1;
  bool get isMajor =>
      kind == GrowthRewardKind.avatar || kind == GrowthRewardKind.crown;
  bool get isChest => kind == GrowthRewardKind.chest;
}

class JourneyProgress {
  const JourneyProgress({
    required this.level,
    required this.totalXp,
    required this.xpInLevel,
    required this.xpForNextLevel,
    required this.xpToNextLevel,
    required this.fraction,
  });
  final int level;
  final int totalXp;
  final int xpInLevel;
  final int xpForNextLevel;
  final int xpToNextLevel;
  final double fraction;
  bool get isMaxLevel => level == GrowthJourney.maxLevel;
  int? get nextLevel => isMaxLevel ? null : level + 1;
  GrowthChapter get chapter => GrowthJourney.chapterForLevel(level);
}

abstract final class GrowthJourney {
  static const int maxLevel = 110;
  static const int levelsPerChapter = 10;
  static const String defaultAvatarId = 'sprout';

  static const List<GrowthAvatar> avatars = [
    GrowthAvatar(
      id: 'sprout',
      nameFa: 'جوانه',
      unlockLevel: 1,
      assetKey: 'sprout',
      icon: 'sprout',
    ),
    GrowthAvatar(
      id: 'spring_bird',
      nameFa: 'پرنده بهاری',
      unlockLevel: 10,
      assetKey: 'bird',
      icon: 'bird',
    ),
    GrowthAvatar(
      id: 'emerald_bird',
      nameFa: 'پرنده زمردی',
      unlockLevel: 20,
      assetKey: 'gardenbird',
      icon: 'bird',
    ),
    GrowthAvatar(
      id: 'garden_cat',
      nameFa: 'گربه باغبان',
      unlockLevel: 30,
      assetKey: 'cat',
      icon: 'cat',
    ),
    GrowthAvatar(
      id: 'oak_squirrel',
      nameFa: 'سنجاب بلوط',
      unlockLevel: 40,
      assetKey: 'squirrel',
      icon: 'squirrel',
    ),
    GrowthAvatar(
      id: 'lotus_fish',
      nameFa: 'ماهی نیلوفر',
      unlockLevel: 50,
      assetKey: 'fish',
      icon: 'fish',
    ),
    GrowthAvatar(
      id: 'blossom_fairy',
      nameFa: 'خرگوش شکوفه',
      unlockLevel: 60,
      assetKey: 'rabbit',
      icon: 'flower-2',
    ),
    GrowthAvatar(
      id: 'cypress_guardian',
      nameFa: 'جغد دانا',
      unlockLevel: 70,
      assetKey: 'owl',
      icon: 'tree-pine',
    ),
    GrowthAvatar(
      id: 'moon_companion',
      nameFa: 'روباه مهتاب',
      unlockLevel: 80,
      assetKey: 'fox',
      icon: 'moon',
    ),
    GrowthAvatar(
      id: 'sun_guardian',
      nameFa: 'گوزن آفتاب',
      unlockLevel: 90,
      assetKey: 'deer',
      icon: 'sun',
    ),
    GrowthAvatar(
      id: 'cloud_hero',
      nameFa: 'پرنده بلورین',
      unlockLevel: 100,
      assetKey: 'crystalbird',
      icon: 'mountain',
    ),
    GrowthAvatar(
      id: 'simurgh',
      nameFa: 'سیمرغ زندگی',
      unlockLevel: 110,
      assetKey: 'simorgh',
      icon: 'crown',
    ),
  ];

  static const List<GrowthChapter> chapters = [
    GrowthChapter(
      number: 1,
      titleFa: 'جزیره جوانه‌ها',
      subtitleFa: 'اولین ریشه‌ها',
      assetKey: 'sprout_island',
      biome: 'garden',
      icon: 'sprout',
      colorHex: 0xff176a4b,
      avatarId: 'spring_bird',
    ),
    GrowthChapter(
      number: 2,
      titleFa: 'باغ همراهان',
      subtitleFa: 'عادت‌ها کنار هم رشد می‌کنند',
      assetKey: 'companion_garden',
      biome: 'garden',
      icon: 'bird',
      colorHex: 0xff24734d,
      avatarId: 'emerald_bird',
    ),
    GrowthChapter(
      number: 3,
      titleFa: 'چشمه آرامش',
      subtitleFa: 'هر روز، یک قدم سبزتر',
      assetKey: 'calm_spring',
      biome: 'water',
      icon: 'droplets',
      colorHex: 0xff268f8b,
      avatarId: 'garden_cat',
    ),
    GrowthChapter(
      number: 4,
      titleFa: 'جنگل بلوط',
      subtitleFa: 'ریشه‌های محکم‌تر',
      assetKey: 'oak_forest',
      biome: 'garden',
      icon: 'tree-deciduous',
      colorHex: 0xff477245,
      avatarId: 'oak_squirrel',
    ),
    GrowthChapter(
      number: 5,
      titleFa: 'دریاچه نیلوفر',
      subtitleFa: 'آرام و پیوسته',
      assetKey: 'lotus_lake',
      biome: 'water',
      icon: 'fish',
      colorHex: 0xff327e92,
      avatarId: 'lotus_fish',
    ),
    GrowthChapter(
      number: 6,
      titleFa: 'دشت شکوفه‌ها',
      subtitleFa: 'عادت‌های کوچک شکوفا می‌شوند',
      assetKey: 'blossom_meadow',
      biome: 'flower',
      icon: 'flower-2',
      colorHex: 0xffa76678,
      avatarId: 'blossom_fairy',
    ),
    GrowthChapter(
      number: 7,
      titleFa: 'قله سروها',
      subtitleFa: 'استوار مثل سرو',
      assetKey: 'cypress_peak',
      biome: 'pine',
      icon: 'tree-pine',
      colorHex: 0xff3f715b,
      avatarId: 'cypress_guardian',
    ),
    GrowthChapter(
      number: 8,
      titleFa: 'باغ مهتاب',
      subtitleFa: 'تعادل، در روشنایی و آرامش',
      assetKey: 'moon_garden',
      biome: 'moon',
      icon: 'moon',
      colorHex: 0xff656a91,
      avatarId: 'moon_companion',
    ),
    GrowthChapter(
      number: 9,
      titleFa: 'سرزمین آفتاب',
      subtitleFa: 'روشن‌تر از دیروز',
      assetKey: 'sun_land',
      biome: 'flower',
      icon: 'sun',
      colorHex: 0xffb38438,
      avatarId: 'sun_guardian',
    ),
    GrowthChapter(
      number: 10,
      titleFa: 'ابرهای بلورین',
      subtitleFa: 'سفر از بالا زیباتر است',
      assetKey: 'crystal_clouds',
      biome: 'summit',
      icon: 'mountain',
      colorHex: 0xff6d8fa0,
      avatarId: 'cloud_hero',
    ),
    GrowthChapter(
      number: 11,
      titleFa: 'درخت زندگی',
      subtitleFa: 'صد و ده قدم، یک باغ برای همیشه',
      assetKey: 'life_tree',
      biome: 'life',
      icon: 'crown',
      colorHex: 0xff987329,
      avatarId: 'simurgh',
    ),
  ];

  static final List<GrowthReward> rewards = List.unmodifiable(
    List.generate(maxLevel, (index) => _makeReward(index + 1)),
  );

  /// Each transition costs 40 XP plus 5 XP for every preceding transition.
  /// This keeps early rewards close, with a finite, predictable 110-level path.
  static int xpThreshold(int level) {
    final steps = level.clamp(1, maxLevel) - 1;
    return steps * 40 + 5 * steps * (steps - 1) ~/ 2;
  }

  static int levelForXp(int xp) {
    if (xp <= 0) return 1;
    var low = 1;
    var high = maxLevel;
    while (low < high) {
      final mid = (low + high + 1) ~/ 2;
      if (xp >= xpThreshold(mid)) {
        low = mid;
      } else {
        high = mid - 1;
      }
    }
    return low;
  }

  static int xpToNextLevel(int xp) {
    final level = levelForXp(xp);
    return level == maxLevel
        ? 0
        : xpThreshold(level + 1) - xp.clamp(0, xpThreshold(maxLevel));
  }

  static double levelProgress(int xp) {
    final level = levelForXp(xp);
    if (level == maxLevel) return 1;
    final base = xpThreshold(level);
    return ((xp.clamp(0, xpThreshold(maxLevel)) - base) /
            (xpThreshold(level + 1) - base))
        .clamp(0.0, 1.0);
  }

  static int xpInLevel(int xp) =>
      (xp.clamp(0, xpThreshold(maxLevel)) - xpThreshold(levelForXp(xp))).clamp(
        0,
        xpThreshold(maxLevel),
      );

  static int xpForNextLevel(int xp) {
    final level = levelForXp(xp);
    return level == maxLevel ? 0 : xpThreshold(level + 1) - xpThreshold(level);
  }

  static JourneyProgress progressForXp(int xp, {int? earnedLevel}) {
    final xpLevel = levelForXp(xp);
    final retainedLevel = (earnedLevel ?? 1).clamp(1, maxLevel);
    final level = retainedLevel > xpLevel ? retainedLevel : xpLevel;
    final totalXp = xp.clamp(0, 1 << 31);
    final base = xpThreshold(level);
    final complete = level == maxLevel;
    final required = complete ? 0 : xpThreshold(level + 1) - base;
    final inLevel = complete ? 0 : (totalXp - base).clamp(0, required);
    return JourneyProgress(
      level: level,
      totalXp: totalXp,
      xpInLevel: inLevel,
      xpForNextLevel: required,
      xpToNextLevel: complete ? 0 : xpThreshold(level + 1) - totalXp,
      fraction: complete ? 1 : inLevel / required,
    );
  }

  static GrowthChapter chapterForLevel(int level) =>
      chapters[(level.clamp(1, maxLevel) - 1) ~/ levelsPerChapter];
  static GrowthReward rewardForLevel(int level) =>
      rewards[level.clamp(1, maxLevel) - 1];
  static GrowthReward? rewardById(String id) {
    for (final reward in rewards) {
      if (reward.id == id) return reward;
    }
    return null;
  }

  static GrowthAvatar avatarById(String id) => avatars.firstWhere(
    (avatar) => avatar.id == id,
    orElse: () => avatars.first,
  );
  static bool isKnownAvatar(String id) =>
      avatars.any((avatar) => avatar.id == id);

  static String titleForLevel(int level) => switch (level.clamp(1, maxLevel)) {
    110 => 'نگهبان درخت زندگی',
    >= 70 => 'نگهبان باغ',
    >= 30 => 'باغبان باتجربه',
    >= 10 => 'باغبان پیگیر',
    _ => 'باغبان نوپا',
  };

  static GrowthReward _makeReward(int level) {
    final chapter = chapterForLevel(level);
    final offset = (level - 1) % levelsPerChapter;
    final id = 'level_${level.toString().padLeft(3, '0')}';
    if (offset == 9) {
      final avatar = avatarById(chapter.avatarId);
      return GrowthReward(
        id: id,
        level: level,
        kind: level == maxLevel
            ? GrowthRewardKind.crown
            : GrowthRewardKind.avatar,
        titleFa: avatar.nameFa,
        detailFa: level == maxLevel
            ? 'تاج زندگی و آواتار سیمرغ؛ یادگار تمام قدم‌های شما در باغ‌های آسمانی.'
            : 'این همراه تازه برای همیشه به مجموعه آواتارهای شما اضافه می‌شود.',
        icon: avatar.icon,
        assetKey: avatar.assetKey,
        avatarId: avatar.id,
      );
    }
    final (kind, title, icon, detail) = switch (offset) {
      0 => (
        GrowthRewardKind.badge,
        'نشان جوانه',
        'sprout',
        'یادگار اولین قدم در این سرزمین؛ در مجموعه نشان‌های شما می‌ماند.',
      ),
      1 => (
        GrowthRewardKind.title,
        'باغبان ${chapter.titleFa}',
        'badge-check',
        'یک عنوان تازه برای نمایش زیر نام شما در پروفایل.',
      ),
      2 => (
        GrowthRewardKind.frame,
        'قاب برگ زمردی',
        'scan-face',
        'قاب تازه برای همراه باغ؛ در پروفایل می‌توانید آن را انتخاب کنید.',
      ),
      3 => (
        GrowthRewardKind.trail,
        'ردپای طلایی',
        'sparkles',
        'یک جلوه تازه برای مسیر در باغ‌های آسمانی.',
      ),
      4 => (
        GrowthRewardKind.chest,
        'صندوق کوچک باغ',
        'gift',
        'صندوقی از برگ‌ها و ستاره‌ها؛ یک یادگار تزئینی برای پروفایل.',
      ),
      5 => (
        GrowthRewardKind.badge,
        'نشان آرامش',
        'heart',
        'نشانِ قدم‌های آرام و پیوسته در این سرزمین.',
      ),
      6 => (
        GrowthRewardKind.frame,
        'قاب شبنم',
        'droplets',
        'قاب تازه‌ای از قطره‌های شبنم برای آواتار شما.',
      ),
      7 => (
        GrowthRewardKind.sticker,
        'سلام به باغ',
        'flower-2',
        'یک برچسب شکوفه برای کارت شخصی شما در پروفایل.',
      ),
      _ => (
        GrowthRewardKind.badge,
        'نشان همراه وفادار',
        'bird',
        'یادگاری از همراهی شما با عادت‌های روزانه.',
      ),
    };
    return GrowthReward(
      id: id,
      level: level,
      kind: kind,
      titleFa: '$title · ${chapter.titleFa}',
      detailFa: detail,
      icon: icon,
      assetKey: '${chapter.assetKey}_$icon',
    );
  }
}
