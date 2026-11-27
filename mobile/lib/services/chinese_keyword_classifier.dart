import '../models/local_category.dart';
import '../models/merchant_rule.dart';

class ClassificationResult {
  final String categoryId;
  final String categoryName;
  final String classifySource; // 'merchant_rule', 'keyword_rule', 'unclassified'
  final String? matchedRuleId;

  const ClassificationResult({
    required this.categoryId,
    required this.categoryName,
    required this.classifySource,
    this.matchedRuleId,
  });
}

class _KeywordRule {
  final String categoryId;
  final String categoryName;
  final String direction; // 'expense' or 'income'
  final List<String> keywords;
  final List<String> excludeKeywords;
  final List<String> rawTypeExactKeywords;

  const _KeywordRule({
    required this.categoryId,
    required this.categoryName,
    required this.direction,
    required this.keywords,
    this.excludeKeywords = const [],
    this.rawTypeExactKeywords = const [],
  });
}

/// Local two-tier classifier:
/// 1) User merchant memory rules (`merchant_rules`),
/// 2) Ordered Chinese keyword rules with negative exclusions,
/// 3) Direction fallback (`其他支出` / `其他收入`).
class ChineseKeywordClassifier {
  ChineseKeywordClassifier._();

  static const List<_KeywordRule> _rules = [
    // 1. 医疗健康
    _KeywordRule(
      categoryId: 'cat_exp_health',
      categoryName: '医疗健康',
      direction: 'expense',
      keywords: [
        '医院',
        '诊所',
        '口腔',
        '牙科',
        '眼科',
        '体检',
        '药房',
        '大药房',
        '药店',
        '医药',
        '美团买药',
        '阿里健康',
        '京东健康',
        '叮当快药',
        '挂号',
        '医保',
        '健身',
        '游泳馆',
        '瑜伽',
      ],
    ),
    // 2. 交通出行
    _KeywordRule(
      categoryId: 'cat_exp_transport',
      categoryName: '交通出行',
      direction: 'expense',
      keywords: [
        '滴滴',
        '高德打车',
        '曹操出行',
        't3出行',
        '花小猪',
        '哈啰',
        '青桔',
        '美团单车',
        '地铁',
        '公交',
        '一卡通',
        '乘车码',
        '12306',
        '铁路',
        '携程',
        '去哪儿',
        '飞猪',
        '航旅',
        '航空',
        '机场',
        '高速',
        'etc',
        '中石化',
        '中石油',
        '中国石化',
        '中国石油',
        '壳牌',
        '加油',
        '充电桩',
        '特来电',
        '星星充电',
        '停车',
      ],
      excludeKeywords: ['美团外卖', '饿了么', '携程酒店'],
    ),
    // 3. 居家缴费
    _KeywordRule(
      categoryId: 'cat_exp_utilities',
      categoryName: '居家缴费',
      direction: 'expense',
      keywords: [
        '国家电网',
        '南方电网',
        '电费',
        '水费',
        '自来水',
        '燃气',
        '天然气',
        '煤气',
        '供暖',
        '物业',
        '中国移动',
        '中国联通',
        '中国电信',
        '中国广电',
        '话费',
        '宽带',
        '充流量',
      ],
      excludeKeywords: ['手机专卖', '营业厅购机'],
    ),
    // 4. 房租居住
    _KeywordRule(
      categoryId: 'cat_exp_housing',
      categoryName: '房租居住',
      direction: 'expense',
      keywords: [
        '房租',
        '租金',
        '贝壳',
        '链家',
        '自如',
        '我爱我家',
        '公寓',
        '月租',
        '房贷',
        '按揭',
        '宜家',
        'ikea',
        '家政',
        '保洁',
        '开锁',
        '维修',
      ],
      excludeKeywords: ['软件月租', '会员月租', '共享单车月租'],
    ),
    // 5. 数码电器
    _KeywordRule(
      categoryId: 'cat_exp_digital',
      categoryName: '数码电器',
      direction: 'expense',
      keywords: [
        'apple',
        '苹果官网',
        '华为',
        '小米之家',
        'oppo',
        'vivo',
        '大疆',
        '联想',
        '戴尔',
        '索尼',
        '任天堂',
        '苏宁易购',
        '国美',
        '笔记本电脑',
        'icloud',
        '会员订阅',
        'chatgpt',
        'claude',
        '服务器',
        '域名',
        '云服务器',
      ],
      excludeKeywords: ['苹果水果', '小米粥', '小米杂粮'],
    ),
    // 6. 休闲娱乐
    _KeywordRule(
      categoryId: 'cat_exp_entertainment',
      categoryName: '休闲娱乐',
      direction: 'expense',
      keywords: [
        '电影',
        '影城',
        '万达影城',
        '淘票票',
        '猫眼',
        '大麦',
        '演唱会',
        'ktv',
        '网吧',
        '电竞',
        'steam',
        '腾讯视频',
        '爱奇艺',
        '优酷',
        'bilibili',
        '哔哩哔哩',
        '网易云音乐',
        'qq音乐',
        '门票',
        '景区',
        '游乐',
        '剧本杀',
        '密室',
      ],
    ),
    // 7. 学习办公
    _KeywordRule(
      categoryId: 'cat_exp_education',
      categoryName: '学习办公',
      direction: 'expense',
      keywords: [
        '书店',
        '新华书店',
        '当当',
        '得到',
        '知乎',
        '极客时间',
        '慕课',
        '文具',
        '晨光',
        '得力',
        '打印',
        '复印',
        '学费',
        '培训',
        '考试',
        '报名费',
        'wps',
        'office',
      ],
    ),
    // 8. 服饰美容
    _KeywordRule(
      categoryId: 'cat_exp_apparel',
      categoryName: '服饰美容',
      direction: 'expense',
      keywords: [
        '优衣库',
        'uniqlo',
        'zara',
        'hm',
        '海澜之家',
        '波司登',
        '耐克',
        'nike',
        '阿迪达斯',
        'adidas',
        '李宁',
        '安踏',
        '丝芙兰',
        '屈臣氏',
        '理发',
        '美发',
        '剪发',
        '美容',
        '美甲',
        '护肤',
        '化妆品',
      ],
    ),
    // 9. 餐饮美食
    _KeywordRule(
      categoryId: 'cat_exp_dining',
      categoryName: '餐饮美食',
      direction: 'expense',
      keywords: [
        '美团外卖',
        '饿了么',
        '美团',
        '瑞幸',
        '星巴克',
        '喜茶',
        '奈雪',
        '蜜雪冰城',
        '霸王茶姬',
        '库迪',
        'manner',
        '麦当劳',
        '肯德基',
        '汉堡王',
        '必胜客',
        '海底捞',
        '西贝',
        '萨莉亚',
        '面馆',
        '拉面',
        '米线',
        '麻辣烫',
        '烧烤',
        '火锅',
        '奶茶',
        '咖啡',
        '茶饮',
        '烘焙',
        '面包',
        '蛋糕',
        '早餐',
        '午餐',
        '晚餐',
        '食堂',
        '餐厅',
        '饭店',
        '餐饮',
        '外卖',
        '小吃',
      ],
      excludeKeywords: ['买药', '单车', '门票', '酒店', '买菜', '超市'],
    ),
    // 10. 日常购物
    _KeywordRule(
      categoryId: 'cat_exp_shopping',
      categoryName: '日常购物',
      direction: 'expense',
      keywords: [
        '京东',
        '淘宝',
        '天猫',
        '拼多多',
        '抖音电商',
        '得物',
        '唯品会',
        '闲鱼',
        '亚马逊',
        '沃尔玛',
        '山姆',
        '开市客',
        'costco',
        '盒马',
        '永辉',
        '大润发',
        '物美',
        '华润万家',
        '美宜佳',
        '全家',
        '罗森',
        '7-11',
        '7-eleven',
        '便利店',
        '超市',
        '百货',
        '商场',
        '菜市场',
        '生鲜',
        '叮咚买菜',
        '美团买菜',
        '小象超市',
        '朴朴',
        '名创优品',
      ],
      excludeKeywords: ['健康', '医药', '充话费', '加油'],
    ),
    // 11. 人情红包 (expense)
    _KeywordRule(
      categoryId: 'cat_exp_gift',
      categoryName: '人情红包',
      direction: 'expense',
      keywords: [
        '微信红包',
        '红包',
        '礼金',
        '份子钱',
        '花店',
        '鲜花',
      ],
      rawTypeExactKeywords: ['转账'],
    ),
    // 12. 工资薪酬 (income)
    _KeywordRule(
      categoryId: 'cat_inc_salary',
      categoryName: '工资薪酬',
      direction: 'income',
      keywords: ['工资', '薪酬', '薪资', '代发工资', '发薪', '月薪'],
    ),
    // 13. 奖金补贴 (income)
    _KeywordRule(
      categoryId: 'cat_inc_bonus',
      categoryName: '奖金补贴',
      direction: 'income',
      keywords: ['奖金', '年终奖', '绩效', '补贴', '补助', '津贴', '报销'],
    ),
    // 14. 理财收益 (income)
    _KeywordRule(
      categoryId: 'cat_inc_investment',
      categoryName: '理财收益',
      direction: 'income',
      keywords: ['零钱通收益', '理财通收益', '利息', '分红', '红利', '基金收益', '收益发放'],
    ),
    // 15. 兼职副业 (income)
    _KeywordRule(
      categoryId: 'cat_inc_side',
      categoryName: '兼职副业',
      direction: 'income',
      keywords: ['闲鱼', '转转', '稿费', '兼职', '劳务', '咨询费'],
    ),
    // 16. 人情收款 (income)
    _KeywordRule(
      categoryId: 'cat_inc_gift',
      categoryName: '人情收款',
      direction: 'income',
      keywords: ['微信红包', '红包', 'aa收款', '群收款'],
      rawTypeExactKeywords: ['转账'],
    ),
  ];

  /// Classifies a non-refund, non-transfer record using Priority 1
  /// (`merchant_rules`) -> Priority 2 (`_rules`) -> Priority 3 (fallback).
  static ClassificationResult classify({
    required String nature,
    required bool isInternalTransfer,
    required bool isRefund,
    String? normalizedMerchant,
    String? rawCounterparty,
    String? productDesc,
    String? rawType,
    List<MerchantRule> merchantRules = const [],
    Map<String, LocalCategory> categoryById = const {},
  }) {
    if (isInternalTransfer) {
      return const ClassificationResult(
        categoryId: LocalCategory.internalTransferCategoryId,
        categoryName: LocalCategory.internalTransferCategoryName,
        classifySource: 'keyword_rule',
      );
    }

    if (isRefund) {
      return const ClassificationResult(
        categoryId: LocalCategory.refundOffsetCategoryId,
        categoryName: LocalCategory.refundOffsetCategoryName,
        classifySource: 'keyword_rule',
      );
    }

    // Priority 1: User merchant memory rules.
    if (normalizedMerchant != null && normalizedMerchant.isNotEmpty) {
      final matchedRule = _findBestMerchantRule(
        normalizedMerchant: normalizedMerchant,
        nature: nature,
        rules: merchantRules,
      );
      if (matchedRule != null) {
        final category = categoryById[matchedRule.categoryId];
        if (category != null && !category.isArchived) {
          return ClassificationResult(
            categoryId: category.id,
            categoryName: category.name,
            classifySource: 'merchant_rule',
            matchedRuleId: matchedRule.id,
          );
        }
      }
    }

    // Priority 2: Local Chinese keyword dictionary with exclusions.
    final combined = [
      normalizedMerchant ?? '',
      rawCounterparty ?? '',
      productDesc ?? '',
      rawType ?? '',
    ].join(' ').toLowerCase();
    final trimmedRawType = rawType?.trim() ?? '';

    for (final rule in _rules) {
      if (rule.direction != nature) continue;
      if (rule.excludeKeywords.any(combined.contains)) continue;

      final keywordHit = rule.keywords.any(combined.contains);
      final rawTypeHit = rule.rawTypeExactKeywords.contains(trimmedRawType);
      if (keywordHit || rawTypeHit) {
        final resolved = categoryById[rule.categoryId];
        return ClassificationResult(
          categoryId: rule.categoryId,
          categoryName: resolved?.name ?? rule.categoryName,
          classifySource: 'keyword_rule',
        );
      }
    }

    // Priority 3: Direction fallback.
    if (nature == 'income') {
      final resolved = categoryById[LocalCategory.otherIncomeCategoryId];
      return ClassificationResult(
        categoryId: LocalCategory.otherIncomeCategoryId,
        categoryName: resolved?.name ?? LocalCategory.otherIncomeCategoryName,
        classifySource: 'unclassified',
      );
    }
    final resolved = categoryById[LocalCategory.otherExpenseCategoryId];
    return ClassificationResult(
      categoryId: LocalCategory.otherExpenseCategoryId,
      categoryName: resolved?.name ?? LocalCategory.otherExpenseCategoryName,
      classifySource: 'unclassified',
    );
  }

  static MerchantRule? _findBestMerchantRule({
    required String normalizedMerchant,
    required String nature,
    required List<MerchantRule> rules,
  }) {
    final active = rules.where((r) => r.isEnabled).toList();
    if (active.isEmpty) return null;

    // Exact direction match first, then 'any'. Higher priority wins, then newer.
    for (final targetDir in [nature, 'any']) {
      final candidates = active.where((r) {
        if (r.direction != targetDir) return false;
        switch (r.matchType) {
          case 'exact':
            return r.normalizedMerchant == normalizedMerchant;
          case 'prefix':
            return normalizedMerchant.startsWith(r.normalizedMerchant);
          case 'contains':
            return normalizedMerchant.contains(r.normalizedMerchant);
          default:
            return false;
        }
      }).toList();

      if (candidates.isNotEmpty) {
        candidates.sort((a, b) {
          final p = b.priority.compareTo(a.priority);
          if (p != 0) return p;
          final t = b.updatedAt.compareTo(a.updatedAt);
          if (t != 0) return t;
          return _matchRank(a.matchType).compareTo(_matchRank(b.matchType));
        });
        return candidates.first;
      }
    }
    return null;
  }

  static int _matchRank(String matchType) {
    switch (matchType) {
      case 'exact':
        return 0;
      case 'prefix':
        return 1;
      case 'contains':
        return 2;
      default:
        return 3;
    }
  }
}
