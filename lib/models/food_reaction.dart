class FoodReaction {
  const FoodReaction({
    required this.userId,
    required this.foodId,
    required this.reaction,
    required this.createdAt,
  });

  final String userId;
  final String foodId;
  final String reaction;
  final DateTime createdAt;

  factory FoodReaction.fromJson(Map<String, dynamic> json) => FoodReaction(
    userId: json['user_id'] as String,
    foodId: json['food_id'] as String,
    reaction: json['reaction'] as String,
    createdAt: DateTime.parse(json['created_at'] as String),
  );

  Map<String, dynamic> toJson() => {
    'user_id': userId,
    'food_id': foodId,
    'reaction': reaction,
    'created_at': createdAt.toIso8601String(),
  };
}
