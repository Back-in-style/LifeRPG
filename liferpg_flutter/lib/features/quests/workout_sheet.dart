import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:liferpg/domain/domain.dart';

import '../../app/providers.dart';
import '../../app/theme.dart';
import '../common/async_view.dart';

/// 운동 퀘스트 세부창 — 어떤 운동을 몇 kg으로 몇 회 몇 세트 했는지 입력.
Future<void> showWorkoutSheet(BuildContext context, Quest quest) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => WorkoutSheet(quest: quest),
    );

/// 지난 운동 기록에서 종목 이름 → 가장 최근 기록 (지금 퀘스트 제외).
Map<String, WorkoutEntry> lastByExercise(List<Quest> quests, int exceptId) {
  final m = <String, WorkoutEntry>{};
  for (final q in quests) {
    if (q.id == exceptId) continue;
    for (final w in q.workout) {
      m[w.exercise] = w; // 뒤(최근)가 덮어쓴다
    }
  }
  return m;
}

/// 불러올 지난 기록: 같은 제목의 가장 최근 퀘스트, 없으면 null.
Quest? previousSameTitle(List<Quest> quests, Quest q) {
  for (final x in quests.reversed) {
    if (x.id != q.id && x.title == q.title && x.workout.isNotEmpty) return x;
  }
  return null;
}

class _Row {
  _Row(this.part, [WorkoutEntry? e])
      : name = TextEditingController(text: e?.exercise ?? ''),
        kg = TextEditingController(text: e?.kg == null ? '' : formatG(e!.kg!)),
        reps = TextEditingController(
            text: e == null || e.reps == 0 ? '' : '${e.reps}'),
        sets = TextEditingController(
            text: e == null || e.sets == 0 ? '' : '${e.sets}');

  final TextEditingController name;
  final TextEditingController kg;
  final TextEditingController reps;
  final TextEditingController sets;
  final FocusNode nameFocus = FocusNode();

  /// 부위 ([WorkoutCatalog.parts]).
  String part;

  /// 빠른 입력: 운동 이름을 넣고, 숫자 칸이 비어 있으면 지난번 기록으로 채운다.
  void pick(String exercise, WorkoutEntry? last) {
    name.text = exercise;
    if (last == null) return;
    if (kg.text.isEmpty && last.kg != null) kg.text = formatG(last.kg!);
    if (reps.text.isEmpty && last.reps > 0) reps.text = '${last.reps}';
    if (sets.text.isEmpty && last.sets > 0) sets.text = '${last.sets}';
  }

  WorkoutEntry toEntry() => WorkoutEntry(
        exercise: name.text.trim(),
        kg: double.tryParse(kg.text.trim().replaceAll(',', '.')),
        reps: int.tryParse(reps.text.trim()) ?? 0,
        sets: int.tryParse(sets.text.trim()) ?? 0,
        part: part,
      );

  void dispose() {
    name.dispose();
    kg.dispose();
    reps.dispose();
    sets.dispose();
    nameFocus.dispose();
  }
}

class WorkoutSheet extends ConsumerStatefulWidget {
  const WorkoutSheet({super.key, required this.quest});

  final Quest quest;

  @override
  ConsumerState<WorkoutSheet> createState() => _WorkoutSheetState();
}

class _WorkoutSheetState extends ConsumerState<WorkoutSheet> {
  late final List<_Row> _rows = [
    for (final w in widget.quest.workout) _newRow(w),
    if (widget.quest.workout.isEmpty) _newRow(),
  ];

  /// 새 줄의 부위: 기록에 있던 부위 → 운동 이름 → 바로 윗줄 → 퀘스트 제목 → 첫 부위.
  _Row _newRow([WorkoutEntry? e, String? above]) {
    final part = e?.part ??
        (e == null ? null : WorkoutCatalog.partOf(e.exercise)) ??
        above ??
        WorkoutCatalog.partFromTitle(widget.quest.title) ??
        WorkoutCatalog.parts.first;
    final r = _Row(part, e);
    // 입력칸에 들어가고 나갈 때 빠른 입력 버튼을 보이고 숨긴다.
    r.nameFocus.addListener(() {
      if (mounted) setState(() {});
    });
    return r;
  }

  bool _saving = false;

  @override
  void dispose() {
    for (final r in _rows) {
      r.dispose();
    }
    super.dispose();
  }

  void _load(Quest prev) {
    setState(() {
      for (final r in _rows) {
        r.dispose();
      }
      _rows
        ..clear()
        ..addAll([for (final w in prev.workout) _newRow(w)]);
    });
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    final entries = [
      for (final r in _rows)
        if (r.name.text.trim().isNotEmpty) r.toEntry(),
    ];
    final res = await ref
        .read(gameControllerProvider.notifier)
        .setWorkout(widget.quest.id, entries);
    if (!mounted) return;
    setState(() => _saving = false);
    if (res.error != null) {
      showSnack(context, res.error!);
      return;
    }
    Navigator.pop(context);
    showSnack(context, '운동 기록을 저장했어요');
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final quests = ref.watch(gameControllerProvider).value?.quests ?? const [];
    final last = lastByExercise(quests, widget.quest.id);
    final prev = previousSameTitle(quests, widget.quest);
    final volume =
        _rows.map((r) => r.toEntry().volume).fold(0.0, (a, b) => a + b);

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.85,
        minChildSize: 0.4,
        maxChildSize: 0.95,
        builder: (context, scroll) => Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 12, 4),
              child: Row(children: [
                const Icon(Icons.fitness_center, size: 20),
                const SizedBox(width: 8),
                Expanded(child: Text(widget.quest.title, style: t.titleMedium)),
                if (prev != null)
                  TextButton.icon(
                    key: const Key('workout_load_prev'),
                    onPressed: () => _load(prev),
                    icon: const Icon(Icons.history, size: 18),
                    label: Text('지난 기록 (${prev.createdDate.substring(5)})'),
                  ),
              ]),
            ),
            Expanded(
              child: ListView(
                controller: scroll,
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                children: [
                  for (var i = 0; i < _rows.length; i++)
                    _RowEditor(
                      key: ObjectKey(_rows[i]),
                      index: i,
                      row: _rows[i],
                      names: {
                        for (final l in WorkoutCatalog.exercises.values) ...l,
                        ...last.keys,
                      }.toList(),
                      quick: WorkoutCatalog.exercisesFor(_rows[i].part, quests),
                      last: last,
                      onChanged: () => setState(() {}),
                      onDelete: () => setState(() {
                        _rows.removeAt(i).dispose();
                      }),
                    ),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      key: const Key('workout_add_row'),
                      onPressed: () => setState(() =>
                          _rows.add(_newRow(null, _rows.lastOrNull?.part))),
                      icon: const Icon(Icons.add),
                      label: const Text('운동 추가'),
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 16, 12),
              child: Row(children: [
                if (volume > 0)
                  Text('총 볼륨 ${formatG(roundTo(volume, 1))}kg',
                      style: t.bodySmall),
                const Spacer(),
                FilledButton(
                  key: const Key('workout_save'),
                  onPressed: _saving ? null : _save,
                  child: const Text('저장'),
                ),
              ]),
            ),
          ],
        ),
      ),
    );
  }
}

class _RowEditor extends StatelessWidget {
  const _RowEditor({
    super.key,
    required this.index,
    required this.row,
    required this.names,
    required this.quick,
    required this.last,
    required this.onChanged,
    required this.onDelete,
  });

  final int index;
  final _Row row;
  final List<String> names;

  /// 지금 부위의 빠른 입력 목록.
  final List<String> quick;
  final Map<String, WorkoutEntry> last;
  final VoidCallback onChanged;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final name = row.name.text.trim();
    final prev = last[name];
    final scheme = Theme.of(context).colorScheme;
    // 빠른 입력 버튼: 이름이 비었거나 입력칸에 있을 때만 (고른 뒤엔 접는다).
    final showQuick = name.isEmpty || row.nameFocus.hasFocus;
    InputDecoration deco(String label, [String? suffix]) => InputDecoration(
          labelText: label,
          suffixText: suffix,
          isDense: true,
          border: const OutlineInputBorder(),
        );
    Widget num(TextEditingController c, String label, String suffix, String key,
            {bool decimal = false}) =>
        Expanded(
          child: TextField(
            key: Key('workout_${key}_$index'),
            controller: c,
            onChanged: (_) => onChanged(),
            keyboardType: TextInputType.numberWithOptions(decimal: decimal),
            inputFormatters: [
              FilteringTextInputFormatter.allow(
                  RegExp(decimal ? r'[0-9.,]' : r'[0-9]')),
            ],
            textAlign: TextAlign.end,
            decoration: deco(label, suffix),
          ),
        );

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 12, 4, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              SizedBox(
                width: 84,
                child: DropdownButtonFormField<String>(
                  key: Key('workout_part_$index'),
                  initialValue: row.part,
                  isDense: true,
                  isExpanded: true,
                  decoration: deco('부위'),
                  items: [
                    for (final p in WorkoutCatalog.parts)
                      DropdownMenuItem(value: p, child: Text(p)),
                  ],
                  onChanged: (p) {
                    if (p == null) return;
                    row.part = p;
                    onChanged();
                  },
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Autocomplete<String>(
                  textEditingController: row.name,
                  focusNode: row.nameFocus,
                  optionsBuilder: (v) {
                    final q = v.text.trim();
                    if (q.isEmpty) return const [];
                    return names.where((n) => n.contains(q) && n != q);
                  },
                  onSelected: (_) => onChanged(),
                  fieldViewBuilder: (context, c, focus, onSubmit) => TextField(
                    key: Key('workout_name_$index'),
                    controller: c,
                    focusNode: focus,
                    onChanged: (_) => onChanged(),
                    decoration: deco('운동 (직접 입력 가능)'),
                  ),
                ),
              ),
              IconButton(
                tooltip: '이 운동 지우기',
                onPressed: onDelete,
                icon: const Icon(Icons.close, size: 20),
              ),
            ]),
            if (showQuick && quick.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8, right: 8),
                child: Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final ex in quick)
                      ActionChip(
                        key: Key('workout_quick_${index}_$ex'),
                        label: Text(ex),
                        visualDensity: VisualDensity.compact,
                        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        backgroundColor:
                            ex == name ? scheme.secondaryContainer : null,
                        onPressed: () {
                          row.pick(ex, last[ex]);
                          row.nameFocus.unfocus();
                          onChanged();
                        },
                      ),
                  ],
                ),
              ),
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Row(children: [
                num(row.kg, '무게', 'kg', 'kg', decimal: true),
                const SizedBox(width: 8),
                num(row.reps, '횟수', '회', 'reps'),
                const SizedBox(width: 8),
                num(row.sets, '세트', '세트', 'sets'),
              ]),
            ),
            if (prev != null)
              Padding(
                padding: const EdgeInsets.only(top: 6, left: 2),
                child: Text('지난번: ${prev.summary}',
                    style: t.bodySmall?.copyWith(
                        color: SgcyPalette.of(context).reward,
                        fontStyle: FontStyle.italic)),
              ),
          ],
        ),
      ),
    );
  }
}
