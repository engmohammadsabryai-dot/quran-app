import 'package:equatable/equatable.dart';

enum MemorizationSystemType {
  quarterSystem, // 240 Quarters across 30 juz, 280-day cycle (Sat-Thu + Fri review)
  pageSystem, // 604 pages (Madani Mushaf)
  ayahRangeSystem, // Configurable daily limits (3, 5, 10) with waqf awareness
}

extension MemorizationSystemTypeExtension on MemorizationSystemType {
  String get rawValue {
    switch (this) {
      case MemorizationSystemType.quarterSystem:
        return 'QUARTER_SYSTEM';
      case MemorizationSystemType.pageSystem:
        return 'PAGE_SYSTEM';
      case MemorizationSystemType.ayahRangeSystem:
        return 'AYAH_RANGE_SYSTEM';
    }
  }

  String get arabicTitle {
    switch (this) {
      case MemorizationSystemType.quarterSystem:
        return 'نظام الأرباع (٢٤٠ ربع - ٢٨٠ يوم)';
      case MemorizationSystemType.pageSystem:
        return 'نظام الصفحات (٦٠٤ صفحة)';
      case MemorizationSystemType.ayahRangeSystem:
        return 'نظام الآيات والوقف الهادف';
    }
  }

  static MemorizationSystemType fromString(String val) {
    if (val == 'PAGE_SYSTEM') return MemorizationSystemType.pageSystem;
    if (val == 'AYAH_RANGE_SYSTEM') {
      return MemorizationSystemType.ayahRangeSystem;
    }
    return MemorizationSystemType.quarterSystem;
  }
}

class MemorizationPlan extends Equatable {
  final String planId;
  final String userId;
  final MemorizationSystemType systemType;
  final String name;
  final DateTime startDate;
  final DateTime targetEndDate;
  final int totalTasks;
  final int currentStreak;
  final bool isCompleted;

  const MemorizationPlan({
    required this.planId,
    required this.userId,
    required this.systemType,
    required this.name,
    required this.startDate,
    required this.targetEndDate,
    required this.totalTasks,
    this.currentStreak = 0,
    this.isCompleted = false,
  });

  MemorizationPlan copyWith({
    String? planId,
    String? userId,
    MemorizationSystemType? systemType,
    String? name,
    DateTime? startDate,
    DateTime? targetEndDate,
    int? totalTasks,
    int? currentStreak,
    bool? isCompleted,
  }) {
    return MemorizationPlan(
      planId: planId ?? this.planId,
      userId: userId ?? this.userId,
      systemType: systemType ?? this.systemType,
      name: name ?? this.name,
      startDate: startDate ?? this.startDate,
      targetEndDate: targetEndDate ?? this.targetEndDate,
      totalTasks: totalTasks ?? this.totalTasks,
      currentStreak: currentStreak ?? this.currentStreak,
      isCompleted: isCompleted ?? this.isCompleted,
    );
  }

  Map<String, dynamic> toJson() => {
    'planId': planId,
    'userId': userId,
    'systemType': systemType.name,
    'name': name,
    'startDate': startDate.toIso8601String(),
    'targetEndDate': targetEndDate.toIso8601String(),
    'totalTasks': totalTasks,
    'currentStreak': currentStreak,
    'isCompleted': isCompleted,
  };

  factory MemorizationPlan.fromJson(Map<String, dynamic> json) =>
      MemorizationPlan(
        planId: json['planId'] as String,
        userId: json['userId'] as String,
        systemType: MemorizationSystemType.values.byName(
          json['systemType'] as String,
        ),
        name: json['name'] as String,
        startDate: DateTime.parse(json['startDate'] as String),
        targetEndDate: DateTime.parse(json['targetEndDate'] as String),
        totalTasks: json['totalTasks'] as int,
        currentStreak: json['currentStreak'] as int,
        isCompleted: json['isCompleted'] as bool,
      );

  @override
  List<Object?> get props => [
    planId,
    userId,
    systemType,
    name,
    startDate,
    targetEndDate,
    totalTasks,
    currentStreak,
    isCompleted,
  ];
}
