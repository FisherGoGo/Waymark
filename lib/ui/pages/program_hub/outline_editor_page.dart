import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/importers.dart';
import '../../../providers/outline.dart';
import '../../widgets/files.dart';
import '../../../models/learning_models.dart';
import '../../../providers/waymark_providers.dart';
import '../../theme/waymark_theme.dart';
import '../../widgets/status_badge.dart';

class OutlineEditorPage extends ConsumerStatefulWidget {
  const OutlineEditorPage({super.key, this.initialProgram});

  final Program? initialProgram;

  @override
  ConsumerState<OutlineEditorPage> createState() => _OutlineEditorPageState();
}

class _OutlineEditorPageState extends ConsumerState<OutlineEditorPage> {
  late TextEditingController _nameController;
  late TextEditingController _subtitleController;
  late TextEditingController _descController;
  late int _colorValue;
  late String _programId;
  late bool _isBuiltIn;
  late List<Stage> _stages;
  int _seed = 0;

  @override
  void initState() {
    super.initState();
    final base = widget.initialProgram;
    _programId = base?.id ?? 'prog-${DateTime.now().millisecondsSinceEpoch}';
    _isBuiltIn = base?.isBuiltIn ?? false;
    _colorValue = base?.colorValue ?? 0xFF2563EB;
    _nameController = TextEditingController(text: base?.name ?? '新学习大项目');
    _subtitleController = TextEditingController(text: base?.subtitle ?? '');
    _descController = TextEditingController(text: base?.description ?? '');
    _stages = base != null
        ? [...base.stages]
        : [
            Stage(
              id: _nextId('stage'),
              order: 1,
              name: '阶段 01',
              focus: '打通核心基础',
              result: '完成阶段交付作业',
            ),
          ];
  }

  @override
  void dispose() {
    _nameController.dispose();
    _subtitleController.dispose();
    _descController.dispose();
    super.dispose();
  }

  String _nextId(String prefix) {
    _seed++;
    return '$prefix-${DateTime.now().microsecondsSinceEpoch}-$_seed';
  }

  Program _buildProgram() {
    final reordered = [
      for (int i = 0; i < _stages.length; i++)
        _stages[i].copyWith(order: i + 1),
    ];
    return Program(
      id: _programId,
      name: _nameController.text.trim().isEmpty
          ? '未命名大项目'
          : _nameController.text.trim(),
      subtitle: _subtitleController.text.trim(),
      description: _descController.text.trim(),
      colorValue: _colorValue,
      isBuiltIn: _isBuiltIn,
      stages: reordered,
    );
  }

  @override
  Widget build(BuildContext context) {
    final wm = context.wm;
    const colors = [
      0xFF2563EB,
      0xFF4F46E5,
      0xFF0F7651,
      0xFF6D28D9,
      0xFF0E7490,
      0xFFB45309,
    ];

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.initialProgram == null ? '新建四级大纲' : '编辑四级大纲'),
        actions: [
          IconButton(
            tooltip: '另存为 JSON',
            icon: const Icon(Icons.save_alt),
            onPressed: () => saveDocument(
              context,
              'waymark-outline.json',
              JsonArchiveCodec.encodeProgram(_buildProgram()),
            ),
          ),
          IconButton(
            tooltip: '复制 JSON',
            onPressed: () async {
              final json = JsonArchiveCodec.encodeProgram(_buildProgram());
              await Clipboard.setData(ClipboardData(text: json));
              if (!context.mounted) return;
              ScaffoldMessenger.of(
                context,
              ).showSnackBar(const SnackBar(content: Text('已复制大项目 JSON 到剪贴板')));
            },
            icon: const Icon(Icons.code_rounded, size: 17),
          ),
          const SizedBox(width: 8),
          FilledButton.icon(
            onPressed: () async {
              final built = _buildProgram();
              final cycle = prerequisiteCycle(built);
              if (cycle.isNotEmpty) {
                await showDialog<void>(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    scrollable: true,
                    title: const Text('前置关系存在循环'),
                    content: Text(cycle.join(' → ')),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(ctx),
                        child: const Text('继续编辑'),
                      ),
                    ],
                  ),
                );
                return;
              }
              final old = widget.initialProgram;
              if (old != null) {
                final removed = old.allItems
                    .where((i) => built.findItem(i.id) == null)
                    .length;
                final steps = old.allItems
                    .expand(
                      (i) => i.subTasks.where(
                        (s) =>
                            !(built
                                    .findItem(i.id)
                                    ?.item
                                    .subTasks
                                    .any((n) => n.id == s.id) ??
                                false),
                      ),
                    )
                    .length;
                final store = ref.read(waymarkControllerProvider).store;
                final after = reviseOutline(store, built, activate: true);
                final detached =
                    store.tasks.where((t) => t.source != null).length -
                    after.tasks.where((t) => t.source != null).length;
                if (removed + steps + detached > 0) {
                  final ok = await showDialog<bool>(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      title: const Text('确认修改大纲？'),
                      content: Text(
                        '将移除 $removed 个学习项和 $steps 个小节。其中 $detached 条关联任务将保留为独立任务，失效的前置关系会移除。可从修改前的完整备份中找回笔记。',
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(ctx),
                          child: const Text('继续编辑'),
                        ),
                        FilledButton(
                          onPressed: () => Navigator.pop(ctx, true),
                          child: const Text('保存修改'),
                        ),
                      ],
                    ),
                  );
                  if (ok != true || !context.mounted) return;
                }
              }
              ref
                  .read(waymarkControllerProvider.notifier)
                  .addOrUpdateProgram(built, activate: true);
              Navigator.of(context).pop();
            },
            icon: const Icon(Icons.save_rounded, size: 17),
            label: const Text('保存并启用'),
          ),
          const SizedBox(width: 12),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 40),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 960),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  WaymarkCard(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '第 1 级 · 大项目信息',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 15,
                            color: wm.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 12,
                          runSpacing: 12,
                          children: [
                            SizedBox(
                              width: 280,
                              child: TextField(
                                controller: _nameController,
                                decoration: const InputDecoration(
                                  labelText: '大项目名称',
                                ),
                              ),
                            ),
                            SizedBox(
                              width: 360,
                              child: TextField(
                                controller: _subtitleController,
                                decoration: const InputDecoration(
                                  labelText: '副标题 / 定位',
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _descController,
                          maxLines: 2,
                          decoration: const InputDecoration(labelText: '大项目简介'),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Text(
                              '封面主题色：',
                              style: TextStyle(
                                fontSize: 12.5,
                                color: wm.textMuted,
                              ),
                            ),
                            for (final c in colors)
                              GestureDetector(
                                onTap: () => setState(() => _colorValue = c),
                                child: Container(
                                  width: 22,
                                  height: 22,
                                  margin: const EdgeInsets.only(right: 8),
                                  decoration: BoxDecoration(
                                    color: Color(c),
                                    shape: BoxShape.circle,
                                    border: _colorValue == c
                                        ? Border.all(
                                            color: wm.textPrimary,
                                            width: 2.5,
                                          )
                                        : null,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '第 2 级 · 阶段列表（${_stages.length} 个阶段）',
                          style: TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w700,
                            color: wm.textPrimary,
                          ),
                        ),
                      ),
                      FilledButton.tonalIcon(
                        onPressed: _addStageDialog,
                        icon: const Icon(Icons.add_rounded, size: 17),
                        label: const Text('新增阶段'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  for (int sIdx = 0; sIdx < _stages.length; sIdx++) ...[
                    _StageEditorCard(
                      stage: _stages[sIdx],
                      canMoveUp: sIdx > 0,
                      canMoveDown: sIdx < _stages.length - 1,
                      onMoveUp: () {
                        setState(() {
                          final tmp = _stages[sIdx - 1];
                          _stages[sIdx - 1] = _stages[sIdx];
                          _stages[sIdx] = tmp;
                        });
                      },
                      onMoveDown: () {
                        setState(() {
                          final tmp = _stages[sIdx + 1];
                          _stages[sIdx + 1] = _stages[sIdx];
                          _stages[sIdx] = tmp;
                        });
                      },
                      onEditStage: () => _editStageDialog(sIdx),
                      onDeleteStage: () {
                        if (_stages.length <= 1) return;
                        setState(() => _stages.removeAt(sIdx));
                      },
                      onAddCourse: () => _addOrEditCourse(sIdx, null),
                      onAddProject: () => _addOrEditProject(sIdx, null),
                      onEditItem: (iIdx) {
                        final item = _stages[sIdx].items[iIdx];
                        if (item is CourseItem) {
                          _addOrEditCourse(sIdx, iIdx);
                        } else if (item is ProjectItem) {
                          _addOrEditProject(sIdx, iIdx);
                        }
                      },
                      onDeleteItem: (iIdx) {
                        setState(() {
                          final nextItems = [..._stages[sIdx].items]
                            ..removeAt(iIdx);
                          _stages[sIdx] = _stages[sIdx].copyWith(
                            items: nextItems,
                          );
                        });
                      },
                      onMoveItem: (iIdx, delta) {
                        final target = iIdx + delta;
                        final list = [..._stages[sIdx].items];
                        if (target < 0 || target >= list.length) return;
                        setState(() {
                          final item = list.removeAt(iIdx);
                          list.insert(target, item);
                          _stages[sIdx] = _stages[sIdx].copyWith(items: list);
                        });
                      },
                      onManageSubTasks: (iIdx) =>
                          _manageSubTasksDialog(sIdx, iIdx),
                    ),
                    const SizedBox(height: 12),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _addStageDialog() async {
    await _editStageDialog(null);
  }

  Future<void> _editStageDialog(int? index) async {
    final existing = index != null ? _stages[index] : null;
    final nameCtrl = TextEditingController(
      text: existing?.name ?? '阶段 ${_stages.length + 1}',
    );
    final focusCtrl = TextEditingController(text: existing?.focus ?? '');
    final resultCtrl = TextEditingController(text: existing?.result ?? '');
    bool isDeep = existing?.isDeepDive ?? false;

    await showDialog<void>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(existing == null ? '新增阶段' : '编辑阶段'),
          content: SizedBox(
            width: 440,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(labelText: '阶段名称'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: focusCtrl,
                  decoration: const InputDecoration(labelText: '阶段重点'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: resultCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(labelText: '阶段产出'),
                ),
                const SizedBox(height: 8),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('标记为后期深挖 / 选修阶段'),
                  value: isDeep,
                  onChanged: (v) => setDialogState(() => isDeep = v),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('取消'),
            ),
            FilledButton(
              onPressed: () {
                if (nameCtrl.text.trim().isEmpty) return;
                setState(() {
                  if (index != null) {
                    _stages[index] = _stages[index].copyWith(
                      name: nameCtrl.text.trim(),
                      focus: focusCtrl.text.trim(),
                      result: resultCtrl.text.trim(),
                      isDeepDive: isDeep,
                    );
                  } else {
                    _stages.add(
                      Stage(
                        id: _nextId('stage'),
                        order: _stages.length + 1,
                        name: nameCtrl.text.trim(),
                        focus: focusCtrl.text.trim(),
                        result: resultCtrl.text.trim(),
                        isDeepDive: isDeep,
                      ),
                    );
                  }
                });
                Navigator.of(context).pop();
              },
              child: const Text('确认'),
            ),
          ],
        ),
      ),
    );
    nameCtrl.dispose();
    focusCtrl.dispose();
    resultCtrl.dispose();
  }

  Future<void> _addOrEditCourse(int stageIdx, int? itemIdx) async {
    final existing = itemIdx != null
        ? _stages[stageIdx].items[itemIdx] as CourseItem
        : null;
    final parents = {...?existing?.prerequisites};
    final titleCtrl = TextEditingController(text: existing?.title ?? '');
    final instCtrl = TextEditingController(text: existing?.institution ?? '');
    final urlCtrl = TextEditingController(text: existing?.url ?? '');
    final coreCtrl = TextEditingController(text: existing?.core ?? '');
    final deferCtrl = TextEditingController(text: existing?.defer ?? '');
    final practiceCtrl = TextEditingController(text: existing?.practice ?? '');
    bool isOptional = existing?.isOptional ?? false;

    await showDialog<void>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(existing == null ? '添加同级课程' : '编辑课程'),
          content: SizedBox(
            width: 480,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: titleCtrl,
                    decoration: const InputDecoration(labelText: '课程名称'),
                  ),
                  const SizedBox(height: 10),
                  _Prerequisites(
                    stages: _stages,
                    exclude: existing?.id,
                    selected: parents,
                  ),
                  TextField(
                    controller: instCtrl,
                    decoration: const InputDecoration(labelText: '机构 / 来源'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: urlCtrl,
                    decoration: const InputDecoration(labelText: '官方材料 URL'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: coreCtrl,
                    maxLines: 2,
                    decoration: const InputDecoration(labelText: '核心必学'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: deferCtrl,
                    decoration: const InputDecoration(labelText: '暂缓内容（Defer）'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: practiceCtrl,
                    maxLines: 2,
                    decoration: const InputDecoration(labelText: '学完练手'),
                  ),
                  const SizedBox(height: 6),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('选学课程（不计入主线必学分母）'),
                    value: isOptional,
                    onChanged: (v) => setDialogState(() => isOptional = v),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('取消'),
            ),
            FilledButton(
              onPressed: () {
                if (titleCtrl.text.trim().isEmpty) return;
                final updated =
                    (existing ?? CourseItem(id: _nextId('course'), title: ''))
                        .copyWith(
                          title: titleCtrl.text.trim(),
                          institution: instCtrl.text.trim(),
                          url: urlCtrl.text.trim(),
                          core: coreCtrl.text.trim(),
                          defer: deferCtrl.text.trim(),
                          practice: practiceCtrl.text.trim(),
                          isOptional: isOptional,
                          isDeepDive: _stages[stageIdx].isDeepDive,
                          prerequisites: parents.toList(),
                          lectures: existing?.lectures ?? const [],
                        );
                setState(() {
                  final list = [..._stages[stageIdx].items];
                  if (itemIdx != null) {
                    list[itemIdx] = updated;
                  } else {
                    list.add(updated);
                  }
                  _stages[stageIdx] = _stages[stageIdx].copyWith(items: list);
                });
                Navigator.of(context).pop();
              },
              child: const Text('保存'),
            ),
          ],
        ),
      ),
    );
    titleCtrl.dispose();
    instCtrl.dispose();
    urlCtrl.dispose();
    coreCtrl.dispose();
    deferCtrl.dispose();
    practiceCtrl.dispose();
  }

  Future<void> _addOrEditProject(int stageIdx, int? itemIdx) async {
    final existing = itemIdx != null
        ? _stages[stageIdx].items[itemIdx] as ProjectItem
        : null;
    final parents = {...?existing?.prerequisites};
    final titleCtrl = TextEditingController(text: existing?.title ?? '');
    final goalCtrl = TextEditingController(text: existing?.goal ?? '');
    final stackCtrl = TextEditingController(
      text: existing?.stack.join(', ') ?? '',
    );
    final layoutCtrl = TextEditingController(text: existing?.layout ?? '');
    final acceptCtrl = TextEditingController(text: existing?.acceptance ?? '');
    bool isOptional = existing?.isOptional ?? false;

    await showDialog<void>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(existing == null ? '添加同级项目作业' : '编辑项目作业'),
          content: SizedBox(
            width: 480,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: titleCtrl,
                    decoration: const InputDecoration(labelText: '项目作业名称'),
                  ),
                  const SizedBox(height: 10),
                  _Prerequisites(
                    stages: _stages,
                    exclude: existing?.id,
                    selected: parents,
                  ),
                  TextField(
                    controller: goalCtrl,
                    maxLines: 2,
                    decoration: const InputDecoration(labelText: '实战目标'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: stackCtrl,
                    decoration: const InputDecoration(labelText: '技术栈（逗号分隔）'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: layoutCtrl,
                    maxLines: 3,
                    decoration: const InputDecoration(labelText: '建议目录结构'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: acceptCtrl,
                    maxLines: 2,
                    decoration: const InputDecoration(labelText: '总体验收标准'),
                  ),
                  const SizedBox(height: 6),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('选做作业（不计入主线必学分母）'),
                    value: isOptional,
                    onChanged: (v) => setDialogState(() => isOptional = v),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('取消'),
            ),
            FilledButton(
              onPressed: () {
                if (titleCtrl.text.trim().isEmpty) return;
                final stack = stackCtrl.text
                    .split(RegExp(r'[,，]'))
                    .map((s) => s.trim())
                    .where((s) => s.isNotEmpty)
                    .toList();
                final updated =
                    (existing ?? ProjectItem(id: _nextId('proj'), title: ''))
                        .copyWith(
                          title: titleCtrl.text.trim(),
                          goal: goalCtrl.text.trim(),
                          stack: stack,
                          layout: layoutCtrl.text.trim(),
                          acceptance: acceptCtrl.text.trim(),
                          isOptional: isOptional,
                          isDeepDive: _stages[stageIdx].isDeepDive,
                          prerequisites: parents.toList(),
                          steps: existing?.steps ?? const [],
                        );
                setState(() {
                  final list = [..._stages[stageIdx].items];
                  if (itemIdx != null) {
                    list[itemIdx] = updated;
                  } else {
                    list.add(updated);
                  }
                  _stages[stageIdx] = _stages[stageIdx].copyWith(items: list);
                });
                Navigator.of(context).pop();
              },
              child: const Text('保存'),
            ),
          ],
        ),
      ),
    );
    titleCtrl.dispose();
    goalCtrl.dispose();
    stackCtrl.dispose();
    layoutCtrl.dispose();
    acceptCtrl.dispose();
  }

  Future<void> _manageSubTasksDialog(int stageIdx, int itemIdx) async {
    final item = _stages[stageIdx].items[itemIdx];
    final isProject = item is ProjectItem;
    var subTasks = [...item.subTasks];
    final titleCtrl = TextEditingController();
    final detailCtrl = TextEditingController();
    final acceptCtrl = TextEditingController();

    await showDialog<void>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text('第 4 级 · ${item.title} 分步清单'),
          content: SizedBox(
            width: 540,
            height: 460,
            child: Column(
              children: [
                Expanded(
                  child: subTasks.isEmpty
                      ? const Center(child: Text('暂无分步，在下方添加。'))
                      : ReorderableListView.builder(
                          itemCount: subTasks.length,
                          onReorderItem: (oldIndex, newIndex) {
                            setDialogState(() {
                              final moved = subTasks.removeAt(oldIndex);
                              subTasks.insert(newIndex, moved);
                            });
                          },
                          itemBuilder: (context, i) {
                            final sub = subTasks[i];
                            final subtitle = switch (sub) {
                              LectureTask(:final focus) => focus,
                              ProjectStep(:final action, :final acceptance) =>
                                '$action（验收：$acceptance）',
                            };
                            return ListTile(
                              key: ValueKey(sub.id),
                              dense: true,
                              leading: Text('${i + 1}'),
                              title: Text(sub.title),
                              subtitle: Text(
                                subtitle,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                              trailing: IconButton(
                                icon: const Icon(
                                  Icons.delete_outline_rounded,
                                  size: 18,
                                ),
                                onPressed: () =>
                                    setDialogState(() => subTasks.removeAt(i)),
                              ),
                            );
                          },
                        ),
                ),
                const Divider(),
                TextField(
                  controller: titleCtrl,
                  decoration: InputDecoration(
                    labelText: isProject ? '新增步骤标题' : '新增课节标题',
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: detailCtrl,
                  decoration: InputDecoration(
                    labelText: isProject ? '具体动作' : '学习重点',
                  ),
                ),
                if (isProject) ...[
                  const SizedBox(height: 8),
                  TextField(
                    controller: acceptCtrl,
                    decoration: const InputDecoration(labelText: '验收标准'),
                  ),
                ],
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerRight,
                  child: FilledButton.tonalIcon(
                    onPressed: () {
                      if (titleCtrl.text.trim().isEmpty) return;
                      setDialogState(() {
                        if (isProject) {
                          subTasks.add(
                            ProjectStep(
                              id: _nextId('step'),
                              title: titleCtrl.text.trim(),
                              action: detailCtrl.text.trim(),
                              acceptance: acceptCtrl.text.trim(),
                            ),
                          );
                        } else {
                          subTasks.add(
                            LectureTask(
                              id: _nextId('lec'),
                              title: titleCtrl.text.trim(),
                              focus: detailCtrl.text.trim(),
                            ),
                          );
                        }
                        titleCtrl.clear();
                        detailCtrl.clear();
                        acceptCtrl.clear();
                      });
                    },
                    icon: const Icon(Icons.add_rounded, size: 16),
                    label: Text(isProject ? '添加步骤' : '添加小节'),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('取消'),
            ),
            FilledButton(
              onPressed: () {
                setState(() {
                  final list = [..._stages[stageIdx].items];
                  if (item is CourseItem) {
                    list[itemIdx] = item.copyWith(
                      lectures: subTasks.whereType<LectureTask>().toList(),
                    );
                  } else if (item is ProjectItem) {
                    list[itemIdx] = item.copyWith(
                      steps: subTasks.whereType<ProjectStep>().toList(),
                    );
                  }
                  _stages[stageIdx] = _stages[stageIdx].copyWith(items: list);
                });
                Navigator.of(context).pop();
              },
              child: const Text('应用清单'),
            ),
          ],
        ),
      ),
    );
    titleCtrl.dispose();
    detailCtrl.dispose();
    acceptCtrl.dispose();
  }
}

class _StageEditorCard extends StatelessWidget {
  const _StageEditorCard({
    required this.stage,
    required this.canMoveUp,
    required this.canMoveDown,
    required this.onMoveUp,
    required this.onMoveDown,
    required this.onEditStage,
    required this.onDeleteStage,
    required this.onAddCourse,
    required this.onAddProject,
    required this.onEditItem,
    required this.onDeleteItem,
    required this.onMoveItem,
    required this.onManageSubTasks,
  });

  final Stage stage;
  final bool canMoveUp;
  final bool canMoveDown;
  final VoidCallback onMoveUp;
  final VoidCallback onMoveDown;
  final VoidCallback onEditStage;
  final VoidCallback onDeleteStage;
  final VoidCallback onAddCourse;
  final VoidCallback onAddProject;
  final void Function(int itemIdx) onEditItem;
  final void Function(int itemIdx) onDeleteItem;
  final void Function(int itemIdx, int delta) onMoveItem;
  final void Function(int itemIdx) onManageSubTasks;

  @override
  Widget build(BuildContext context) {
    final wm = context.wm;
    return WaymarkCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              WaymarkPill(
                label: stage.codeLabel,
                foreground: wm.accent,
                background: wm.accentBg,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  stage.name,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: wm.textPrimary,
                  ),
                ),
              ),
              if (MediaQuery.sizeOf(context).width < 600)
                PopupMenuButton<VoidCallback>(
                  tooltip: '阶段操作',
                  onSelected: (action) => action(),
                  itemBuilder: (_) => [
                    if (canMoveUp)
                      PopupMenuItem(value: onMoveUp, child: const Text('上移阶段')),
                    if (canMoveDown)
                      PopupMenuItem(
                        value: onMoveDown,
                        child: const Text('下移阶段'),
                      ),
                    PopupMenuItem(
                      value: onEditStage,
                      child: const Text('编辑阶段'),
                    ),
                    PopupMenuItem(
                      value: onDeleteStage,
                      child: const Text('删除阶段'),
                    ),
                  ],
                )
              else ...[
                IconButton(
                  tooltip: '上移阶段',
                  onPressed: canMoveUp ? onMoveUp : null,
                  icon: const Icon(Icons.arrow_upward_rounded, size: 18),
                ),
                IconButton(
                  tooltip: '下移阶段',
                  onPressed: canMoveDown ? onMoveDown : null,
                  icon: const Icon(Icons.arrow_downward_rounded, size: 18),
                ),
                IconButton(
                  tooltip: '编辑阶段',
                  onPressed: onEditStage,
                  icon: const Icon(Icons.edit_outlined, size: 18),
                ),
                IconButton(
                  tooltip: '删除阶段',
                  onPressed: onDeleteStage,
                  icon: Icon(
                    Icons.delete_outline_rounded,
                    size: 18,
                    color: wm.danger,
                  ),
                ),
              ],
            ],
          ),
          if (stage.result.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              '阶段产出：${stage.result}',
              style: TextStyle(fontSize: 12.5, color: wm.textMuted),
            ),
          ],
          const SizedBox(height: 12),
          for (int i = 0; i < stage.items.length; i++) ...[
            Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: wm.surfaceAlt,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: wm.border),
              ),
              child: Row(
                children: [
                  ItemKindBadge(kind: stage.items[i].itemKind),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          stage.items[i].title,
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 13.5,
                            color: wm.textPrimary,
                          ),
                        ),
                        Text(
                          '${stage.items[i].subTasks.length} 条分步'
                          '${stage.items[i].isOptional ? ' · 选学/选做' : ''}',
                          style: TextStyle(fontSize: 11.5, color: wm.textQuiet),
                        ),
                      ],
                    ),
                  ),
                  if (MediaQuery.sizeOf(context).width < 600) ...[
                    IconButton(
                      tooltip: '编辑',
                      onPressed: () => onEditItem(i),
                      icon: const Icon(Icons.edit_outlined),
                    ),
                    PopupMenuButton<VoidCallback>(
                      tooltip: '学习项操作',
                      onSelected: (action) => action(),
                      itemBuilder: (_) => [
                        PopupMenuItem(
                          value: () => onManageSubTasks(i),
                          child: const Text('分步清单'),
                        ),
                        if (i > 0)
                          PopupMenuItem(
                            value: () => onMoveItem(i, -1),
                            child: const Text('上移'),
                          ),
                        if (i < stage.items.length - 1)
                          PopupMenuItem(
                            value: () => onMoveItem(i, 1),
                            child: const Text('下移'),
                          ),
                        PopupMenuItem(
                          value: () => onDeleteItem(i),
                          child: const Text('删除'),
                        ),
                      ],
                    ),
                  ] else ...[
                    TextButton(
                      onPressed: () => onManageSubTasks(i),
                      child: const Text('分步清单'),
                    ),
                    IconButton(
                      tooltip: '上移',
                      onPressed: i > 0 ? () => onMoveItem(i, -1) : null,
                      icon: const Icon(
                        Icons.keyboard_arrow_up_rounded,
                        size: 18,
                      ),
                    ),
                    IconButton(
                      tooltip: '下移',
                      onPressed: i < stage.items.length - 1
                          ? () => onMoveItem(i, 1)
                          : null,
                      icon: const Icon(
                        Icons.keyboard_arrow_down_rounded,
                        size: 18,
                      ),
                    ),
                    IconButton(
                      tooltip: '编辑',
                      onPressed: () => onEditItem(i),
                      icon: const Icon(Icons.edit_outlined, size: 17),
                    ),
                    IconButton(
                      tooltip: '删除',
                      onPressed: () => onDeleteItem(i),
                      icon: Icon(
                        Icons.close_rounded,
                        size: 17,
                        color: wm.danger,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: onAddCourse,
                icon: const Icon(Icons.menu_book_rounded, size: 16),
                label: const Text('添加同级课程'),
              ),
              OutlinedButton.icon(
                onPressed: onAddProject,
                icon: const Icon(Icons.science_rounded, size: 16),
                label: const Text('添加同级项目作业'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Prerequisites extends StatefulWidget {
  const _Prerequisites({
    required this.stages,
    required this.exclude,
    required this.selected,
  });
  final List<Stage> stages;
  final String? exclude;
  final Set<String> selected;
  @override
  State<_Prerequisites> createState() => _PrerequisitesState();
}

class _PrerequisitesState extends State<_Prerequisites> {
  String query = '';
  @override
  Widget build(BuildContext context) {
    final entries = [
      for (final stage in widget.stages)
        for (final item in stage.items)
          if (item.id != widget.exclude &&
              item.title.toLowerCase().contains(query))
            (stage, item),
    ];
    return ExpansionTile(
      tilePadding: EdgeInsets.zero,
      title: Text('前置学习项 · ${widget.selected.length}'),
      children: [
        TextField(
          decoration: const InputDecoration(hintText: '按名称搜索前置项'),
          onChanged: (v) => setState(() => query = v.trim().toLowerCase()),
        ),
        SizedBox(
          height: 190,
          child: ListView.builder(
            primary: false,
            itemCount: entries.length,
            itemBuilder: (_, i) {
              final (stage, item) = entries[i];
              return CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(item.title),
                subtitle: Text(stage.name),
                value: widget.selected.contains(item.id),
                onChanged: (v) => setState(() {
                  if (v == true) {
                    widget.selected.add(item.id);
                  } else {
                    widget.selected.remove(item.id);
                  }
                }),
              );
            },
          ),
        ),
      ],
    );
  }
}
