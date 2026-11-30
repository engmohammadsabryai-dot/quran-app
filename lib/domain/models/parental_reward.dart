import 'package:equatable/equatable.dart';

class ParentalReward extends Equatable {
  final String rewardId;
  final String userId;
  final String title;
  final String
  description; // e.g. "رحلة إلى الملاهي", "هدية دراجة جديدة", "شراء كتاب مفضل"
  final int targetQuarterMilestone; // e.g. 10 quarters
  final int targetStreakMilestone; // e.g. 14 days
  final bool isUnlocked;
  final bool isClaimed;
  final DateTime createdAt;

  const ParentalReward({
    required this.rewardId,
    required this.userId,
    required this.title,
    required this.description,
    required this.targetQuarterMilestone,
    this.targetStreakMilestone = 0,
    this.isUnlocked = false,
    this.isClaimed = false,
    required this.createdAt,
  });

  ParentalReward copyWith({
    String? rewardId,
    String? userId,
    String? title,
    String? description,
    int? targetQuarterMilestone,
    int? targetStreakMilestone,
    bool? isUnlocked,
    bool? isClaimed,
    DateTime? createdAt,
  }) {
    return ParentalReward(
      rewardId: rewardId ?? this.rewardId,
      userId: userId ?? this.userId,
      title: title ?? this.title,
      description: description ?? this.description,
      targetQuarterMilestone:
          targetQuarterMilestone ?? this.targetQuarterMilestone,
      targetStreakMilestone:
          targetStreakMilestone ?? this.targetStreakMilestone,
      isUnlocked: isUnlocked ?? this.isUnlocked,
      isClaimed: isClaimed ?? this.isClaimed,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, dynamic> toJson() => {
    'rewardId': rewardId,
    'userId': userId,
    'title': title,
    'description': description,
    'targetQuarterMilestone': targetQuarterMilestone,
    'targetStreakMilestone': targetStreakMilestone,
    'isUnlocked': isUnlocked,
    'isClaimed': isClaimed,
    'createdAt': createdAt.toIso8601String(),
  };

  factory ParentalReward.fromJson(Map<String, dynamic> json) => ParentalReward(
    rewardId: json['rewardId'] as String,
    userId: json['userId'] as String,
    title: json['title'] as String,
    description: json['description'] as String,
    targetQuarterMilestone: json['targetQuarterMilestone'] as int,
    targetStreakMilestone: json['targetStreakMilestone'] as int,
    isUnlocked: json['isUnlocked'] as bool,
    isClaimed: json['isClaimed'] as bool,
    createdAt: DateTime.parse(json['createdAt'] as String),
  );

  @override
  List<Object?> get props => [
    rewardId,
    userId,
    title,
    description,
    targetQuarterMilestone,
    targetStreakMilestone,
    isUnlocked,
    isClaimed,
    createdAt,
  ];
}
