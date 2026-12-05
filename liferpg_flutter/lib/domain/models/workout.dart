import '../format.dart';
import 'json_helpers.dart';

/// 운동 기록 한 줄: 어떤 운동을 몇 kg으로 몇 회 몇 세트.
///
/// [kg]이 없으면 맨몸 운동 (턱걸이·푸시업 등).
class WorkoutEntry {
  const WorkoutEntry({
    required this.exercise,
    this.kg,
    required this.reps,
    required this.sets,
    this.part,
  });

  final String exercise;

  /// 운동 부위 (`WorkoutCatalog.parts`, 없을 수 있음).
  final String? part;
  final double? kg;
  final int reps;
  final int sets;

  /// 총 볼륨 (kg × 회 × 세트). 맨몸이면 0.
  double get volume => (kg ?? 0) * reps * sets;

  /// `랫풀다운 50kg × 12회 × 4세트`
  String get summary {
    final w = kg == null ? '' : ' ${formatG(kg!)}kg';
    return '$exercise$w × $reps회 × $sets세트';
  }

  Map<String, Object?> toJson() => {
        'exercise': exercise,
        if (kg != null) 'kg': kg,
        'reps': reps,
        'sets': sets,
        if (part != null) 'part': part,
      };

  static WorkoutEntry? fromJson(Object? v) {
    final j = jMap(v);
    final name = jString(j['exercise']).trim();
    if (name.isEmpty) return null;
    return WorkoutEntry(
      exercise: name,
      kg: jDoubleOrNull(j['kg']),
      reps: jInt(j['reps']),
      sets: jInt(j['sets']),
      part: jStringOrNull(j['part']),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is WorkoutEntry && deepEquals(other.toJson(), toJson());

  @override
  int get hashCode => deepHash(toJson());

  @override
  String toString() => 'WorkoutEntry($summary)';
}
