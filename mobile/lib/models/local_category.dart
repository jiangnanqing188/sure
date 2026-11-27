import 'category.dart';

class LocalCategory {
  final String id;
  final String? parentId;
  final String name;
  final String direction; // 'expense', 'income', or 'special'
  final String color;
  final String lucideIcon;
  final int sortOrder;
  final bool isBuiltin;
  final bool isArchived;
  final String? serverId;
  final DateTime createdAt;
  final DateTime updatedAt;

  const LocalCategory({
    required this.id,
    this.parentId,
    required this.name,
    required this.direction,
    required this.color,
    required this.lucideIcon,
    required this.sortOrder,
    this.isBuiltin = true,
    this.isArchived = false,
    this.serverId,
    required this.createdAt,
    required this.updatedAt,
  });

  bool get isExpense => direction == 'expense';
  bool get isIncome => direction == 'income';
  bool get isSpecial => direction == 'special';

  factory LocalCategory.fromDatabaseMap(Map<String, dynamic> map) {
    return LocalCategory(
      id: map['id'] as String,
      parentId: map['parent_id'] as String?,
      name: map['name'] as String,
      direction: map['direction'] as String,
      color: map['color'] as String,
      lucideIcon: map['lucide_icon'] as String,
      sortOrder: (map['sort_order'] as num?)?.toInt() ?? 0,
      isBuiltin: ((map['is_builtin'] as num?)?.toInt() ?? 1) != 0,
      isArchived: ((map['is_archived'] as num?)?.toInt() ?? 0) != 0,
      serverId: map['server_id'] as String?,
      createdAt: DateTime.parse(map['created_at'] as String),
      updatedAt: DateTime.parse(map['updated_at'] as String),
    );
  }

  Map<String, dynamic> toDatabaseMap() {
    return {
      'id': id,
      'parent_id': parentId,
      'name': name,
      'direction': direction,
      'color': color,
      'lucide_icon': lucideIcon,
      'sort_order': sortOrder,
      'is_builtin': isBuiltin ? 1 : 0,
      'is_archived': isArchived ? 1 : 0,
      'server_id': serverId,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
    };
  }

  Category toCategory() {
    return Category(
      id: id,
      name: name,
      color: color,
      icon: lucideIcon,
    );
  }

  static const String refundOffsetCategoryId = 'cat_spec_refund';
  static const String refundOffsetCategoryName = '退款冲抵';
  static const String internalTransferCategoryId = 'cat_spec_transfer';
  static const String internalTransferCategoryName = '内部转账';
  static const String otherExpenseCategoryId = 'cat_exp_other';
  static const String otherExpenseCategoryName = '其他支出';
  static const String otherIncomeCategoryId = 'cat_inc_other';
  static const String otherIncomeCategoryName = '其他收入';

  static List<LocalCategory> builtinDefaults({DateTime? now}) {
    final ts = now ?? DateTime.now();
    return [
      // Expense categories (12)
      LocalCategory(
        id: 'cat_exp_dining',
        name: '餐饮美食',
        direction: 'expense',
        color: '#EB5429',
        lucideIcon: 'utensils',
        sortOrder: 10,
        createdAt: ts,
        updatedAt: ts,
      ),
      LocalCategory(
        id: 'cat_exp_shopping',
        name: '日常购物',
        direction: 'expense',
        color: '#6471EB',
        lucideIcon: 'shopping-bag',
        sortOrder: 20,
        createdAt: ts,
        updatedAt: ts,
      ),
      LocalCategory(
        id: 'cat_exp_transport',
        name: '交通出行',
        direction: 'expense',
        color: '#4DA568',
        lucideIcon: 'car',
        sortOrder: 30,
        createdAt: ts,
        updatedAt: ts,
      ),
      LocalCategory(
        id: 'cat_exp_utilities',
        name: '居家缴费',
        direction: 'expense',
        color: '#61C9EA',
        lucideIcon: 'receipt',
        sortOrder: 40,
        createdAt: ts,
        updatedAt: ts,
      ),
      LocalCategory(
        id: 'cat_exp_housing',
        name: '房租居住',
        direction: 'expense',
        color: '#805DEE',
        lucideIcon: 'house',
        sortOrder: 50,
        createdAt: ts,
        updatedAt: ts,
      ),
      LocalCategory(
        id: 'cat_exp_entertainment',
        name: '休闲娱乐',
        direction: 'expense',
        color: '#DF4E92',
        lucideIcon: 'shapes',
        sortOrder: 60,
        createdAt: ts,
        updatedAt: ts,
      ),
      LocalCategory(
        id: 'cat_exp_health',
        name: '医疗健康',
        direction: 'expense',
        color: '#DB5A54',
        lucideIcon: 'heart-pulse',
        sortOrder: 70,
        createdAt: ts,
        updatedAt: ts,
      ),
      LocalCategory(
        id: 'cat_exp_digital',
        name: '数码电器',
        direction: 'expense',
        color: '#E99537',
        lucideIcon: 'smartphone',
        sortOrder: 80,
        createdAt: ts,
        updatedAt: ts,
      ),
      LocalCategory(
        id: 'cat_exp_apparel',
        name: '服饰美容',
        direction: 'expense',
        color: '#C44FE9',
        lucideIcon: 'shirt',
        sortOrder: 90,
        createdAt: ts,
        updatedAt: ts,
      ),
      LocalCategory(
        id: 'cat_exp_gift',
        name: '人情红包',
        direction: 'expense',
        color: '#F13636',
        lucideIcon: 'hand-coins',
        sortOrder: 100,
        createdAt: ts,
        updatedAt: ts,
      ),
      LocalCategory(
        id: 'cat_exp_education',
        name: '学习办公',
        direction: 'expense',
        color: '#6AD28A',
        lucideIcon: 'book-open',
        sortOrder: 110,
        createdAt: ts,
        updatedAt: ts,
      ),
      LocalCategory(
        id: otherExpenseCategoryId,
        name: otherExpenseCategoryName,
        direction: 'expense',
        color: '#737373',
        lucideIcon: 'shapes',
        sortOrder: 120,
        createdAt: ts,
        updatedAt: ts,
      ),
      // Income categories (6)
      LocalCategory(
        id: 'cat_inc_salary',
        name: '工资薪酬',
        direction: 'income',
        color: '#078C52',
        lucideIcon: 'landmark',
        sortOrder: 210,
        createdAt: ts,
        updatedAt: ts,
      ),
      LocalCategory(
        id: 'cat_inc_bonus',
        name: '奖金补贴',
        direction: 'income',
        color: '#4DA568',
        lucideIcon: 'trending-up',
        sortOrder: 220,
        createdAt: ts,
        updatedAt: ts,
      ),
      LocalCategory(
        id: 'cat_inc_investment',
        name: '理财收益',
        direction: 'income',
        color: '#E99537',
        lucideIcon: 'trending-up',
        sortOrder: 230,
        createdAt: ts,
        updatedAt: ts,
      ),
      LocalCategory(
        id: 'cat_inc_side',
        name: '兼职副业',
        direction: 'income',
        color: '#6471EB',
        lucideIcon: 'wallet',
        sortOrder: 240,
        createdAt: ts,
        updatedAt: ts,
      ),
      LocalCategory(
        id: 'cat_inc_gift',
        name: '人情收款',
        direction: 'income',
        color: '#DF4E92',
        lucideIcon: 'hand-coins',
        sortOrder: 250,
        createdAt: ts,
        updatedAt: ts,
      ),
      LocalCategory(
        id: otherIncomeCategoryId,
        name: otherIncomeCategoryName,
        direction: 'income',
        color: '#737373',
        lucideIcon: 'shapes',
        sortOrder: 260,
        createdAt: ts,
        updatedAt: ts,
      ),
      // Special categories (2)
      LocalCategory(
        id: refundOffsetCategoryId,
        name: refundOffsetCategoryName,
        direction: 'special',
        color: '#32D583',
        lucideIcon: 'refresh-cw',
        sortOrder: 310,
        createdAt: ts,
        updatedAt: ts,
      ),
      LocalCategory(
        id: internalTransferCategoryId,
        name: internalTransferCategoryName,
        direction: 'special',
        color: '#444CE7',
        lucideIcon: 'refresh-cw',
        sortOrder: 320,
        createdAt: ts,
        updatedAt: ts,
      ),
    ];
  }
}
