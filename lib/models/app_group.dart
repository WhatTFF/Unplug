class BannedFeature {
  final String id;
  final String name;
  final String packageName;
  bool isEnabled;
  final List<String> contentKeywords;
  final String? activityPattern;

  /// When true, a keyword match only counts if the matched node is the
  /// active/selected tab (or has a selected ancestor). Stops a tab label or
  /// button that merely appears on another screen — e.g. Snapchat's new
  /// "Spotlight" button in the top chat bar — from falsely triggering the
  /// blocker while the user is actually in a chat.
  final bool requireSelectedTab;

  BannedFeature({
    required this.id,
    required this.name,
    required this.packageName,
    this.isEnabled = true,
    required this.contentKeywords,
    this.activityPattern,
    this.requireSelectedTab = false,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'packageName': packageName,
    'isEnabled': isEnabled,
    'contentKeywords': contentKeywords,
    if (activityPattern != null) 'activityPattern': activityPattern,
    if (requireSelectedTab) 'requireSelectedTab': true,
  };

  factory BannedFeature.fromJson(Map<String, dynamic> json) => BannedFeature(
    id: json['id'] as String? ?? json['name'] as String,
    name: json['name'] as String,
    packageName: json['packageName'] as String? ?? '',
    isEnabled: json['isEnabled'] as bool? ?? true,
    contentKeywords: json['contentKeywords'] != null
        ? List<String>.from(json['contentKeywords'] as List)
        : [],
    activityPattern: json['activityPattern'] as String?,
    requireSelectedTab: json['requireSelectedTab'] as bool? ?? false,
  );
}

class AppGroup {
  String name;
  List<String> packageNames;
  int timeLimitMinutes;
  List<BannedFeature> bannedFeatures;

  /// Ask "was this meant to be a long sit or a quick check?" once the user has
  /// been in one of this group's apps continuously for
  /// [breakReminderMinutes]. Off by default — it is friction the user opts
  /// into per group, never something a new group silently inherits.
  bool breakReminderEnabled;

  /// Gate every launch of this group's apps behind a short countdown with an
  /// explicit "Open X" / "Go back" choice. Off by default, same reasoning.
  bool openGateEnabled;

  /// How long continuous use must last before the break reminder fires.
  /// Minutes, matching [timeLimitMinutes] so both are read on the same scale.
  /// Clamped on read, so a hand-edited value cannot make the reminder fire
  /// instantly or effectively never.
  int breakReminderMinutes;

  /// Remaining-time alerts are opt-in per group. Values encode either minutes
  /// remaining or the percentage of the effective daily limit remaining.
  bool timeAlertEnabled;
  List<int> timeAlertMinutes;
  List<int> timeAlertPercentages;

  static const int defaultBreakReminderMinutes = 10;
  static const int minBreakReminderMinutes = 1;
  static const int maxBreakReminderMinutes = 60;

  AppGroup({
    required this.name,
    required this.packageNames,
    required this.timeLimitMinutes,
    List<BannedFeature>? bannedFeatures,
    this.breakReminderEnabled = false,
    this.openGateEnabled = false,
    int breakReminderMinutes = defaultBreakReminderMinutes,
    this.timeAlertEnabled = false,
    List<int> timeAlertMinutes = const [],
    List<int> timeAlertPercentages = const [],
  })  : bannedFeatures = bannedFeatures ?? [],
        breakReminderMinutes = breakReminderMinutes.clamp(
          minBreakReminderMinutes,
          maxBreakReminderMinutes,
        ),
        timeAlertMinutes = timeAlertMinutes
            .where((value) => value > 0)
            .toSet()
            .toList()
          ..sort(),
        timeAlertPercentages = timeAlertPercentages
            .where((value) => value > 0 && value < 100)
            .toSet()
            .toList()
          ..sort((a, b) => b.compareTo(a));

  int getRemainingTime(int totalUsageMinutes, {int bonusMinutes = 0}) {
    final effective = timeLimitMinutes + bonusMinutes - totalUsageMinutes;
    return effective < 0 ? 0 : effective;
  }

  /// Thresholds crossed between two usage readings; each threshold fires once.
  List<String> crossedTimeAlerts({
    required int previousUsedMinutes,
    required int currentUsedMinutes,
    required int effectiveLimitMinutes,
  }) {
    if (!timeAlertEnabled || effectiveLimitMinutes <= 0 ||
        currentUsedMinutes <= previousUsedMinutes) {
      return [];
    }
    final previousRemaining = effectiveLimitMinutes - previousUsedMinutes;
    final currentRemaining = effectiveLimitMinutes - currentUsedMinutes;
    final alerts = <String>[];
    for (final minutes in timeAlertMinutes) {
      if (previousRemaining > minutes && currentRemaining <= minutes) {
        alerts.add('$minutes minutes left');
      }
    }
    for (final percentage in timeAlertPercentages) {
      final threshold = effectiveLimitMinutes * percentage / 100;
      if (previousRemaining > threshold && currentRemaining <= threshold) {
        alerts.add('$percentage% of time left');
      }
    }
    return alerts;
  }

  Map<String, dynamic> toJson() => {
    'name': name,
    'packageNames': packageNames,
    'timeLimitMinutes': timeLimitMinutes,
    'bannedFeatures': bannedFeatures.map((b) => b.toJson()).toList(),
    'breakReminderEnabled': breakReminderEnabled,
    'openGateEnabled': openGateEnabled,
    'breakReminderMinutes': breakReminderMinutes,
    'timeAlertEnabled': timeAlertEnabled,
    'timeAlertMinutes': timeAlertMinutes,
    'timeAlertPercentages': timeAlertPercentages,
  };

  // Older builds have no opt-in reminder or alert keys. They default to off,
  // so upgrading never silently adds friction or notifications.
  factory AppGroup.fromJson(Map<String, dynamic> json) => AppGroup(
        name: json['name'] as String,
        packageNames: List<String>.from(json['packageNames'] as List),
        timeLimitMinutes: json['timeLimitMinutes'] as int,
        bannedFeatures: json['bannedFeatures'] != null
            ? (json['bannedFeatures'] as List)
                .map((e) => BannedFeature.fromJson(Map<String, dynamic>.from(e as Map)))
                .toList()
            : [],
        breakReminderEnabled: json['breakReminderEnabled'] as bool? ?? false,
        openGateEnabled: json['openGateEnabled'] as bool? ?? false,
        breakReminderMinutes: (json['breakReminderMinutes'] as int?) ??
            defaultBreakReminderMinutes,
        timeAlertEnabled: json['timeAlertEnabled'] as bool? ?? false,
        timeAlertMinutes: json['timeAlertMinutes'] == null
            ? []
            : List<int>.from(json['timeAlertMinutes'] as List),
        timeAlertPercentages: json['timeAlertPercentages'] == null
            ? []
            : List<int>.from(json['timeAlertPercentages'] as List),
      );
}
