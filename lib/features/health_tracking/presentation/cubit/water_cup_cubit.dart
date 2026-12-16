import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Lưu mức cốc nước mặc định (ml) dùng cho nút thêm nhanh trên Dashboard.
class WaterCupCubit extends Cubit<int> {
  WaterCupCubit(this._prefs) : super(_readSaved(_prefs));

  static const List<int> options = [200, 250, 350];
  static const int defaultCupMl = 250;
  static const String prefsKey = 'healthmate_water_cup_ml';

  final SharedPreferences _prefs;

  static int _readSaved(SharedPreferences prefs) {
    final saved = prefs.getInt(prefsKey);
    return options.contains(saved) ? saved! : defaultCupMl;
  }

  Future<void> setCupSize(int ml) async {
    if (!options.contains(ml) || ml == state) return;
    emit(ml);
    await _prefs.setInt(prefsKey, ml);
  }
}
