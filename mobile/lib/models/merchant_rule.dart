class MerchantRule {
  final String id;
  final String normalizedMerchant;
  final String? rawMerchantSample;
  final String direction; // 'expense', 'income', or 'any'
  final String categoryId;
  final String matchType; // 'exact', 'prefix', or 'contains'
  final int priority;
  final int hitCount;
  final String? lastHitAt;
  final String source; // 'user', 'seed', or 'imported'
  final bool isEnabled;
  final DateTime createdAt;
  final DateTime updatedAt;

  const MerchantRule({
    required this.id,
    required this.normalizedMerchant,
    this.rawMerchantSample,
    this.direction = 'expense',
    required this.categoryId,
    this.matchType = 'exact',
    this.priority = 100,
    this.hitCount = 0,
    this.lastHitAt,
    this.source = 'user',
    this.isEnabled = true,
    required this.createdAt,
    required this.updatedAt,
  });

  factory MerchantRule.fromDatabaseMap(Map<String, dynamic> map) {
    return MerchantRule(
      id: map['id'] as String,
      normalizedMerchant: map['normalized_merchant'] as String,
      rawMerchantSample: map['raw_merchant_sample'] as String?,
      direction: (map['direction'] as String?) ?? 'expense',
      categoryId: map['category_id'] as String,
      matchType: (map['match_type'] as String?) ?? 'exact',
      priority: (map['priority'] as num?)?.toInt() ?? 100,
      hitCount: (map['hit_count'] as num?)?.toInt() ?? 0,
      lastHitAt: map['last_hit_at'] as String?,
      source: (map['source'] as String?) ?? 'user',
      isEnabled: ((map['is_enabled'] as num?)?.toInt() ?? 1) != 0,
      createdAt: DateTime.parse(map['created_at'] as String),
      updatedAt: DateTime.parse(map['updated_at'] as String),
    );
  }

  Map<String, dynamic> toDatabaseMap() {
    return {
      'id': id,
      'normalized_merchant': normalizedMerchant,
      'raw_merchant_sample': rawMerchantSample,
      'direction': direction,
      'category_id': categoryId,
      'match_type': matchType,
      'priority': priority,
      'hit_count': hitCount,
      'last_hit_at': lastHitAt,
      'source': source,
      'is_enabled': isEnabled ? 1 : 0,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
    };
  }
}
