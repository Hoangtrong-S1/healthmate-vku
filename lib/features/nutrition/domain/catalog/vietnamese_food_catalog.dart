import 'package:equatable/equatable.dart';
import 'package:healthmate_vku/features/nutrition/domain/entities/meal_log.dart';

class FoodCatalogItem extends Equatable {
  const FoodCatalogItem({
    required this.id,
    required this.name,
    required this.category,
    required this.servingLabel,
    required this.servingGrams,
    required this.calories,
    required this.proteinG,
    required this.carbsG,
    required this.fatG,
  });

  final String id;
  final String name;
  final String category;
  final String servingLabel;
  final int servingGrams;
  final int calories;
  final double proteinG;
  final double carbsG;
  final double fatG;

  /// Scales calories & macros by [multiplier] (e.g. 0.5, 1.0, 1.5, 2.0).
  NutritionFacts toScaledFacts(double multiplier) {
    final safe = multiplier.clamp(0.1, 20.0);
    final suffix = safe == 1.0
        ? ''
        : ' (${safe == safe.roundToDouble() ? safe.round() : safe.toStringAsFixed(1)}× $servingLabel)';
    return NutritionFacts(
      name: '$name$suffix',
      calories: (calories * safe).round(),
      proteinG: double.parse((proteinG * safe).toStringAsFixed(1)),
      carbsG: double.parse((carbsG * safe).toStringAsFixed(1)),
      fatG: double.parse((fatG * safe).toStringAsFixed(1)),
      source: 'manual',
    );
  }

  @override
  List<Object?> get props => [
        id,
        name,
        category,
        servingLabel,
        servingGrams,
        calories,
        proteinG,
        carbsG,
        fatG,
      ];
}

class VietnameseFoodCatalog {
  const VietnameseFoodCatalog._();

  static const List<String> categories = [
    'Tất cả',
    'Cơm & Bún/Phở',
    'Đạm & Thịt/Trứng',
    'Bánh mì & Sáng',
    'Rau & Trái cây',
    'Đồ uống & Sữa',
    'Ăn vặt',
  ];

  static const List<FoodCatalogItem> items = [
    // Cơm & Bún/Phở
    FoodCatalogItem(
      id: 'com_trang',
      name: 'Cơm trắng',
      category: 'Cơm & Bún/Phở',
      servingLabel: '1 chén vừa',
      servingGrams: 150,
      calories: 195,
      proteinG: 4.0,
      carbsG: 43.0,
      fatG: 0.4,
    ),
    FoodCatalogItem(
      id: 'com_gao_lut',
      name: 'Cơm gạo lứt',
      category: 'Cơm & Bún/Phở',
      servingLabel: '1 chén vừa',
      servingGrams: 150,
      calories: 170,
      proteinG: 4.2,
      carbsG: 35.0,
      fatG: 1.4,
    ),
    FoodCatalogItem(
      id: 'pho_bo',
      name: 'Phở bò tái chín',
      category: 'Cơm & Bún/Phở',
      servingLabel: '1 tô tiêu chuẩn',
      servingGrams: 500,
      calories: 480,
      proteinG: 28.0,
      carbsG: 58.0,
      fatG: 14.0,
    ),
    FoodCatalogItem(
      id: 'pho_ga',
      name: 'Phở gà ta',
      category: 'Cơm & Bún/Phở',
      servingLabel: '1 tô tiêu chuẩn',
      servingGrams: 480,
      calories: 420,
      proteinG: 27.0,
      carbsG: 54.0,
      fatG: 10.0,
    ),
    FoodCatalogItem(
      id: 'bun_bo_hue',
      name: 'Bún bò Huế',
      category: 'Cơm & Bún/Phở',
      servingLabel: '1 tô',
      servingGrams: 550,
      calories: 560,
      proteinG: 30.0,
      carbsG: 62.0,
      fatG: 21.0,
    ),
    FoodCatalogItem(
      id: 'mi_quang',
      name: 'Mì Quảng gà trứng',
      category: 'Cơm & Bún/Phở',
      servingLabel: '1 tô',
      servingGrams: 450,
      calories: 510,
      proteinG: 26.0,
      carbsG: 58.0,
      fatG: 18.0,
    ),
    FoodCatalogItem(
      id: 'com_tam_suon',
      name: 'Cơm tấm sườn nướng',
      category: 'Cơm & Bún/Phở',
      servingLabel: '1 đĩa',
      servingGrams: 420,
      calories: 650,
      proteinG: 31.0,
      carbsG: 78.0,
      fatG: 23.0,
    ),
    FoodCatalogItem(
      id: 'com_ga_xe',
      name: 'Cơm gà xé Hội An',
      category: 'Cơm & Bún/Phở',
      servingLabel: '1 đĩa',
      servingGrams: 400,
      calories: 580,
      proteinG: 30.0,
      carbsG: 72.0,
      fatG: 18.0,
    ),
    FoodCatalogItem(
      id: 'com_uc_ga',
      name: 'Cơm ức gà áp chảo & rau',
      category: 'Cơm & Bún/Phở',
      servingLabel: '1 phần eat-clean',
      servingGrams: 380,
      calories: 470,
      proteinG: 42.0,
      carbsG: 52.0,
      fatG: 9.0,
    ),
    FoodCatalogItem(
      id: 'bun_thit_nuong',
      name: 'Bún thịt nướng',
      category: 'Cơm & Bún/Phở',
      servingLabel: '1 tô',
      servingGrams: 420,
      calories: 520,
      proteinG: 25.0,
      carbsG: 65.0,
      fatG: 17.0,
    ),
    FoodCatalogItem(
      id: 'bun_cha',
      name: 'Bún chả Hà Nội',
      category: 'Cơm & Bún/Phở',
      servingLabel: '1 phần',
      servingGrams: 450,
      calories: 550,
      proteinG: 27.0,
      carbsG: 64.0,
      fatG: 20.0,
    ),
    FoodCatalogItem(
      id: 'hu_tieu',
      name: 'Hủ tiếu Nam Vang',
      category: 'Cơm & Bún/Phở',
      servingLabel: '1 tô',
      servingGrams: 480,
      calories: 440,
      proteinG: 24.0,
      carbsG: 56.0,
      fatG: 13.0,
    ),
    FoodCatalogItem(
      id: 'mi_goi_trung',
      name: 'Mì gói nấu trứng & rau',
      category: 'Cơm & Bún/Phở',
      servingLabel: '1 tô',
      servingGrams: 350,
      calories: 460,
      proteinG: 15.0,
      carbsG: 56.0,
      fatG: 19.0,
    ),

    // Đạm & Thịt/Trứng
    FoodCatalogItem(
      id: 'uc_ga_luoc',
      name: 'Ức gà luộc / áp chảo',
      category: 'Đạm & Thịt/Trứng',
      servingLabel: '100g chín',
      servingGrams: 100,
      calories: 165,
      proteinG: 31.0,
      carbsG: 0.0,
      fatG: 3.6,
    ),
    FoodCatalogItem(
      id: 'trung_luoc',
      name: 'Trứng gà luộc',
      category: 'Đạm & Thịt/Trứng',
      servingLabel: '1 quả vừa',
      servingGrams: 55,
      calories: 78,
      proteinG: 6.5,
      carbsG: 0.6,
      fatG: 5.3,
    ),
    FoodCatalogItem(
      id: 'trung_op_la',
      name: 'Trứng ốp la',
      category: 'Đạm & Thịt/Trứng',
      servingLabel: '1 quả',
      servingGrams: 60,
      calories: 110,
      proteinG: 6.5,
      carbsG: 0.6,
      fatG: 8.8,
    ),
    FoodCatalogItem(
      id: 'thit_heo_luoc',
      name: 'Thịt heo nạc luộc',
      category: 'Đạm & Thịt/Trứng',
      servingLabel: '100g',
      servingGrams: 100,
      calories: 195,
      proteinG: 27.0,
      carbsG: 0.0,
      fatG: 9.0,
    ),
    FoodCatalogItem(
      id: 'thit_bo_xao',
      name: 'Thịt bò xào hành tây',
      category: 'Đạm & Thịt/Trứng',
      servingLabel: '100g',
      servingGrams: 100,
      calories: 215,
      proteinG: 24.0,
      carbsG: 5.0,
      fatG: 11.0,
    ),
    FoodCatalogItem(
      id: 'ca_hoi_ap_chao',
      name: 'Cá hồi áp chảo',
      category: 'Đạm & Thịt/Trứng',
      servingLabel: '100g',
      servingGrams: 100,
      calories: 208,
      proteinG: 20.0,
      carbsG: 0.0,
      fatG: 13.0,
    ),
    FoodCatalogItem(
      id: 'ca_thu_kho',
      name: 'Cá thu kho cà chua',
      category: 'Đạm & Thịt/Trứng',
      servingLabel: '1 khúc (100g)',
      servingGrams: 100,
      calories: 190,
      proteinG: 21.0,
      carbsG: 4.0,
      fatG: 10.0,
    ),
    FoodCatalogItem(
      id: 'dau_hu_trang',
      name: 'Đậu hũ trắng hấp / luộc',
      category: 'Đạm & Thịt/Trứng',
      servingLabel: '1 miếng (100g)',
      servingGrams: 100,
      calories: 82,
      proteinG: 8.5,
      carbsG: 2.0,
      fatG: 4.5,
    ),
    FoodCatalogItem(
      id: 'tom_luoc',
      name: 'Tôm sú hấp / luộc',
      category: 'Đạm & Thịt/Trứng',
      servingLabel: '100g bóc vỏ',
      servingGrams: 100,
      calories: 99,
      proteinG: 24.0,
      carbsG: 0.2,
      fatG: 0.3,
    ),

    // Bánh mì & Sáng
    FoodCatalogItem(
      id: 'banh_mi_thit',
      name: 'Bánh mì thịt chả pate',
      category: 'Bánh mì & Sáng',
      servingLabel: '1 ổ',
      servingGrams: 180,
      calories: 430,
      proteinG: 18.0,
      carbsG: 52.0,
      fatG: 16.0,
    ),
    FoodCatalogItem(
      id: 'banh_mi_trung',
      name: 'Bánh mì ốp la 2 trứng',
      category: 'Bánh mì & Sáng',
      servingLabel: '1 ổ',
      servingGrams: 170,
      calories: 390,
      proteinG: 17.0,
      carbsG: 46.0,
      fatG: 15.0,
    ),
    FoodCatalogItem(
      id: 'xoi_ga',
      name: 'Xôi gà xé',
      category: 'Bánh mì & Sáng',
      servingLabel: '1 gói',
      servingGrams: 220,
      calories: 480,
      proteinG: 18.0,
      carbsG: 68.0,
      fatG: 14.0,
    ),
    FoodCatalogItem(
      id: 'banh_cuon',
      name: 'Bánh cuốn chả lụa',
      category: 'Bánh mì & Sáng',
      servingLabel: '1 đĩa',
      servingGrams: 280,
      calories: 360,
      proteinG: 14.0,
      carbsG: 54.0,
      fatG: 9.0,
    ),
    FoodCatalogItem(
      id: 'chao_thit_bam',
      name: 'Cháo thịt bằm trứng bắc thảo',
      category: 'Bánh mì & Sáng',
      servingLabel: '1 tô',
      servingGrams: 380,
      calories: 310,
      proteinG: 17.0,
      carbsG: 42.0,
      fatG: 8.0,
    ),
    FoodCatalogItem(
      id: 'yen_mach_sua',
      name: 'Yến mạch sữa tươi & chuối',
      category: 'Bánh mì & Sáng',
      servingLabel: '1 chén',
      servingGrams: 280,
      calories: 320,
      proteinG: 12.0,
      carbsG: 52.0,
      fatG: 7.0,
    ),
    FoodCatalogItem(
      id: 'banh_bao',
      name: 'Bánh bao nhân thịt trứng cút',
      category: 'Bánh mì & Sáng',
      servingLabel: '1 cái lớn',
      servingGrams: 150,
      calories: 340,
      proteinG: 13.0,
      carbsG: 48.0,
      fatG: 10.5,
    ),

    // Rau & Trái cây
    FoodCatalogItem(
      id: 'khoai_lang',
      name: 'Khoai lang luộc',
      category: 'Rau & Trái cây',
      servingLabel: '1 củ vừa (150g)',
      servingGrams: 150,
      calories: 130,
      proteinG: 2.4,
      carbsG: 30.0,
      fatG: 0.2,
    ),
    FoodCatalogItem(
      id: 'rau_luoc',
      name: 'Rau củ luộc thập cẩm',
      category: 'Rau & Trái cây',
      servingLabel: '1 đĩa (150g)',
      servingGrams: 150,
      calories: 55,
      proteinG: 3.0,
      carbsG: 10.0,
      fatG: 0.4,
    ),
    FoodCatalogItem(
      id: 'salad_uc_ga',
      name: 'Salad rau trộn ức gà',
      category: 'Rau & Trái cây',
      servingLabel: '1 tô',
      servingGrams: 260,
      calories: 260,
      proteinG: 26.0,
      carbsG: 14.0,
      fatG: 11.0,
    ),
    FoodCatalogItem(
      id: 'chuoi',
      name: 'Chuối tiêu / chuối già',
      category: 'Rau & Trái cây',
      servingLabel: '1 quả vừa',
      servingGrams: 110,
      calories: 98,
      proteinG: 1.2,
      carbsG: 25.0,
      fatG: 0.3,
    ),
    FoodCatalogItem(
      id: 'tao',
      name: 'Táo tươi',
      category: 'Rau & Trái cây',
      servingLabel: '1 quả vừa',
      servingGrams: 160,
      calories: 85,
      proteinG: 0.4,
      carbsG: 22.0,
      fatG: 0.3,
    ),
    FoodCatalogItem(
      id: 'oi',
      name: 'Ổi tươi',
      category: 'Rau & Trái cây',
      servingLabel: '1 quả (150g)',
      servingGrams: 150,
      calories: 102,
      proteinG: 3.8,
      carbsG: 21.0,
      fatG: 1.4,
    ),
    FoodCatalogItem(
      id: 'bo',
      name: 'Quả bơ tươi',
      category: 'Rau & Trái cây',
      servingLabel: '1/2 quả (100g)',
      servingGrams: 100,
      calories: 160,
      proteinG: 2.0,
      carbsG: 8.5,
      fatG: 14.7,
    ),

    // Đồ uống & Sữa
    FoodCatalogItem(
      id: 'sua_tuoi_khong_duong',
      name: 'Sữa tươi không đường',
      category: 'Đồ uống & Sữa',
      servingLabel: '1 hộp 180ml',
      servingGrams: 180,
      calories: 110,
      proteinG: 5.8,
      carbsG: 8.5,
      fatG: 6.0,
    ),
    FoodCatalogItem(
      id: 'sua_chua_khong_duong',
      name: 'Sữa chua không đường',
      category: 'Đồ uống & Sữa',
      servingLabel: '1 hộp 100g',
      servingGrams: 100,
      calories: 65,
      proteinG: 3.8,
      carbsG: 5.0,
      fatG: 3.2,
    ),
    FoodCatalogItem(
      id: 'sua_dau_nanh',
      name: 'Sữa đậu nành ít đường',
      category: 'Đồ uống & Sữa',
      servingLabel: '1 hộp 200ml',
      servingGrams: 200,
      calories: 105,
      proteinG: 6.2,
      carbsG: 12.0,
      fatG: 3.6,
    ),
    FoodCatalogItem(
      id: 'ca_phe_sua_da',
      name: 'Cà phê sữa đá',
      category: 'Đồ uống & Sữa',
      servingLabel: '1 ly',
      servingGrams: 220,
      calories: 150,
      proteinG: 2.5,
      carbsG: 24.0,
      fatG: 4.5,
    ),
    FoodCatalogItem(
      id: 'tra_sua_it_duong',
      name: 'Trà sữa trân châu (50% đường)',
      category: 'Đồ uống & Sữa',
      servingLabel: '1 ly size M',
      servingGrams: 450,
      calories: 320,
      proteinG: 4.0,
      carbsG: 54.0,
      fatG: 10.0,
    ),
    FoodCatalogItem(
      id: 'whey_protein',
      name: 'Whey Protein pha nước',
      category: 'Đồ uống & Sữa',
      servingLabel: '1 muỗng (30g)',
      servingGrams: 30,
      calories: 120,
      proteinG: 24.0,
      carbsG: 3.0,
      fatG: 1.5,
    ),

    // Ăn vặt
    FoodCatalogItem(
      id: 'goi_cuon',
      name: 'Gỏi cuốn tôm thịt',
      category: 'Ăn vặt',
      servingLabel: '2 cuốn',
      servingGrams: 140,
      calories: 160,
      proteinG: 11.0,
      carbsG: 22.0,
      fatG: 3.0,
    ),
    FoodCatalogItem(
      id: 'banh_trang_tron',
      name: 'Bánh tráng trộn',
      category: 'Ăn vặt',
      servingLabel: '1 bịch',
      servingGrams: 180,
      calories: 350,
      proteinG: 9.0,
      carbsG: 52.0,
      fatG: 12.0,
    ),
    FoodCatalogItem(
      id: 'hat_hanh_nhan',
      name: 'Hạt hạnh nhân rang',
      category: 'Ăn vặt',
      servingLabel: '1 nắm nhỏ (28g)',
      servingGrams: 28,
      calories: 165,
      proteinG: 6.0,
      carbsG: 6.0,
      fatG: 14.0,
    ),
  ];

  static String _stripDiacritics(String input) {
    const from =
        'àáạảãâầấậẩẫăằắặẳẵèéẹẻẽêềếệểễìíịỉĩòóọỏõôồốộổỗơờớợởỡùúụủũưừứựửữỳýỵỷỹđ';
    const to =
        'aaaaaaaaaaaaaaaaaeeeeeeeeeeeiiiiiooooooooooooooooouuuuuuuuuuuyyyyyd';
    var lower = input.toLowerCase();
    for (var i = 0; i < from.length; i++) {
      lower = lower.replaceAll(from[i], to[i]);
    }
    return lower;
  }

  static List<FoodCatalogItem> search({
    String query = '',
    String category = 'Tất cả',
  }) {
    final normQuery = _stripDiacritics(query.trim());
    return items.where((item) {
      if (category != 'Tất cả' && item.category != category) return false;
      if (normQuery.isEmpty) return true;
      return _stripDiacritics(item.name).contains(normQuery) ||
          _stripDiacritics(item.category).contains(normQuery);
    }).toList();
  }
}
