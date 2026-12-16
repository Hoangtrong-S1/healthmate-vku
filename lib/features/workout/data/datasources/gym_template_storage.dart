import 'dart:convert';

import 'package:healthmate_vku/features/workout/domain/entities/workout_entities.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Persists user-created custom Gym Split Templates in SharedPreferences.
class GymTemplateStorage {
  const GymTemplateStorage(this._prefs);

  static const _key = 'healthmate_custom_gym_templates_v1';
  final SharedPreferences _prefs;

  List<GymTemplate> loadCustomTemplates() {
    final raw = _prefs.getString(_key);
    if (raw == null || raw.isEmpty) return const [];
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .whereType<Map<String, dynamic>>()
          .map(GymTemplate.fromJson)
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<void> saveTemplate(GymTemplate template) async {
    final existing = loadCustomTemplates().where((t) => t.id != template.id);
    final updated = [template, ...existing];
    await _prefs.setString(
      _key,
      jsonEncode(updated.map((t) => t.toJson()).toList()),
    );
  }

  Future<void> deleteTemplate(String id) async {
    final updated = loadCustomTemplates().where((t) => t.id != id).toList();
    await _prefs.setString(
      _key,
      jsonEncode(updated.map((t) => t.toJson()).toList()),
    );
  }
}
