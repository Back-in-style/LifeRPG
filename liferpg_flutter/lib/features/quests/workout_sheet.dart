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
  _Row([WorkoutEntry? e])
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

  WorkoutEntry toEntry() => WorkoutEntry(
        exercise: name.text.trim(),
        kg: double.tryParse(kg.text.trim().replaceAll(',', '.')),
        reps: int.tryParse(reps.text.trim()) ?? 0,
        sets: int.tryParse(sets.text.trim()) ?? 0,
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
    for (final w in widget.quest.workout) _Row(w),
    if (widget.quest.workout.isEmpty) _Row(),
  ];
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
        ..addAll(prev.workout.map(_Row.new));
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
                      names: last.keys.toList(),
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
                      onPressed: () => setState(() => _rows.add(_Row())),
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
    required this.last,
    required this.onChanged,
    required this.onDelete,
  });

  final int index;
  final _Row row;
  final List<String> names;
  final Map<String, WorkoutEntry> last;
  final VoidCallback onChanged;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final prev = last[row.name.text.trim()];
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
                    decoration: deco('운동 (예: 랫풀다운)'),
                  ),
                ),
              ),
              IconButton(
                tooltip: '이 운동 지우기',
                onPressed: onDelete,
                icon: const Icon(Icons.close, size: 20),
              ),
            ]),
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
