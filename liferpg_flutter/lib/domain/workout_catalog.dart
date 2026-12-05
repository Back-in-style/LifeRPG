/// 운동 세부창의 부위별 빠른 입력 목록.
///
/// 목록에 없는 운동도 직접 적을 수 있다. 직접 적은 운동은 기록에 남은 부위로
/// 다음부터 그 부위 목록 뒤에 붙는다 (`exercisesFor`).
library;

import 'models/quest.dart';

abstract final class WorkoutCatalog {
  /// 부위 (표시 순서).
  static const List<String> parts = ['하체', '등', '가슴', '어깨', '팔'];

  static const Map<String, List<String>> exercises = {
    '하체': ['스쿼트', '레그프레스머신', '불가리안 스플릿 스쿼트', '헥스쿼트 머신', '레그컬', '데드리프트'],
    '등': ['풀업', 'T바로우', '바벨로우', '랫풀다운', '시티드로우', '원암덤벨로우'],
    '가슴': ['벤치프레스', '푸쉬업', '펙덱플라이머신', '딥스', '인클라인 프레스 머신', '덤벨 프레스'],
    '어깨': ['사이드레터럴레이즈', '숄더프레스머신', '덤벨 숄더프레스', '리버스 펙덱플라이', '밀리터리 프레스'],
    '팔': ['바벨컬', '프리쳐컬', '덤벨 오버헤드 트라이셉스 익스텐션', '해머컬'],
  };

  /// 퀘스트 제목에서 부위 짐작 (`등 운동` → 등, `하체 데이` → 하체). 없으면 null.
  static String? partFromTitle(String title) {
    const aliases = {
      '하체': '하체',
      '다리': '하체',
      '등': '등',
      '가슴': '가슴',
      '어깨': '어깨',
      '팔': '팔',
      '이두': '팔',
      '삼두': '팔',
    };
    for (final token in title.split(RegExp(r'[\s·,/()]+'))) {
      for (final a in aliases.entries) {
        if (token == a.key || token == '${a.key}운동' || token == '${a.key}날') {
          return a.value;
        }
      }
    }
    return null;
  }

  /// 운동 이름이 속한 부위 (목록 기준). 목록에 없으면 null.
  static String? partOf(String exercise) {
    for (final e in exercises.entries) {
      if (e.value.contains(exercise)) return e.key;
    }
    return null;
  }

  /// [part] 부위 빠른 입력 목록: 기본 목록 + 기록에서 그 부위로 직접 적은 운동(최근 것 먼저).
  static List<String> exercisesFor(String part, List<Quest> history) {
    final base = exercises[part] ?? const <String>[];
    final custom = <String>[];
    for (final q in history.reversed) {
      for (final w in q.workout) {
        if (w.part == part &&
            !base.contains(w.exercise) &&
            !custom.contains(w.exercise)) {
          custom.add(w.exercise);
        }
      }
    }
    return [...base, ...custom];
  }
}
