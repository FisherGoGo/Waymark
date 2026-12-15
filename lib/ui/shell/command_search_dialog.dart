import '../pages/study/study_page.dart';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/learning_models.dart';
import '../../providers/waymark_providers.dart';
import '../theme/waymark_theme.dart';
import '../widgets/status_badge.dart';

Future<void> showCommandSearch(BuildContext context) {
  final isMobile = MediaQuery.sizeOf(context).width < 600;
  if (isMobile) {
    return Navigator.of(context).push(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => const _CommandSearchScaffold(fullscreen: true),
      ),
    );
  }
  return showDialog<void>(
    context: context,
    builder: (_) => Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640, maxHeight: 540),
        child: const _CommandSearchScaffold(fullscreen: false),
      ),
    ),
  );
}

class _CommandSearchScaffold extends ConsumerStatefulWidget {
  const _CommandSearchScaffold({required this.fullscreen});

  final bool fullscreen;

  @override
  ConsumerState<_CommandSearchScaffold> createState() =>
      _CommandSearchScaffoldState();
}

class _CommandSearchScaffoldState
    extends ConsumerState<_CommandSearchScaffold> {
  final _controller = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _selectHit(SearchHit hit) {
    final store = ref.read(waymarkControllerProvider).store;
    final program = store.programs.firstWhere((p) => p.id == hit.programId);
    if (program.id != store.activeProgram.id) {
      ref.read(waymarkControllerProvider.notifier).switchProgram(program.id);
    }
    Navigator.of(context).pop();
    if (hit.subTaskId != null) {
      openStudy(context, ref, program, hit.itemId!, hit.subTaskId);
    } else {
      ref
          .read(uiNavigationProvider.notifier)
          .jumpToRoadmap(stageId: hit.stageId, expandItemId: hit.itemId);
    }
  }

  @override
  Widget build(BuildContext context) {
    final wm = context.wm;
    final store = ref.watch(waymarkControllerProvider).store;
    final program = store.activeProgram;
    final programs = [
      if (!program.isArchived) program,
      ...store.programs.where((p) => !p.isArchived && p.id != program.id),
    ];
    final hits = [
      for (final p in programs)
        ...searchProgramEntries(p, _query, store.progressFor(p.id)),
    ];

    final body = Column(
      mainAxisSize: widget.fullscreen ? MainAxisSize.max : MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 12, 12),
          child: Row(
            children: [
              Icon(Icons.search_rounded, color: wm.accent),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  controller: _controller,
                  autofocus: true,
                  textInputAction: TextInputAction.search,
                  onSubmitted: (_) {
                    if (hits.isNotEmpty) _selectHit(hits.first);
                  },
                  decoration: InputDecoration(
                    hintText: '搜索各项目的课程、小节与资料…',
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    filled: false,
                    contentPadding: EdgeInsets.zero,
                  ),
                  onChanged: (v) => setState(() => _query = v),
                ),
              ),
              if (_query.isNotEmpty)
                IconButton(
                  tooltip: '清空',
                  onPressed: () {
                    _controller.clear();
                    setState(() => _query = '');
                  },
                  icon: const Icon(Icons.clear_rounded, size: 18),
                ),
              if (!widget.fullscreen)
                IconButton(
                  tooltip: '关闭',
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close_rounded),
                ),
            ],
          ),
        ),
        Divider(height: 1, color: wm.border),
        Expanded(
          child: _query.trim().isEmpty
              ? _SearchEmptyHints(
                  program: program,
                  go: (tab) {
                    Navigator.pop(context);
                    ref.read(uiNavigationProvider.notifier).setTab(tab);
                  },
                  onQuickFill: (kw) {
                    _controller.text = kw;
                    setState(() => _query = kw);
                  },
                )
              : hits.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      '没有找到与「$_query」匹配的内容',
                      style: TextStyle(color: wm.textMuted),
                    ),
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.all(10),
                  itemCount: hits.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 4),
                  itemBuilder: (context, index) {
                    final hit = hits[index];
                    final (icon, badgeLabel, fg, bg) = switch (hit.kind) {
                      'stage' => (
                        Icons.flag_rounded,
                        '阶段',
                        wm.accent,
                        wm.accentBg,
                      ),
                      'project' => (
                        Icons.science_rounded,
                        '项目作业',
                        wm.violet,
                        wm.violetBg,
                      ),
                      'subtask' => (
                        Icons.checklist_rounded,
                        '分步',
                        wm.success,
                        wm.successBg,
                      ),
                      _ => (
                        Icons.menu_book_rounded,
                        '课程',
                        wm.accent,
                        wm.accentBg,
                      ),
                    };
                    return ListTile(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                      leading: Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: bg,
                          borderRadius: BorderRadius.circular(9),
                        ),
                        child: Icon(icon, size: 18, color: fg),
                      ),
                      title: Text(
                        hit.title,
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 14,
                          color: wm.textPrimary,
                        ),
                      ),
                      subtitle: Text(
                        '${programs.firstWhere((p) => p.id == hit.programId).name}  /  ${hit.subtitle}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12, color: wm.textMuted),
                      ),
                      trailing: WaymarkPill(
                        label: badgeLabel,
                        foreground: fg,
                        background: bg,
                      ),
                      onTap: () => _selectHit(hit),
                    );
                  },
                ),
        ),
      ],
    );

    if (widget.fullscreen) {
      return Scaffold(
        appBar: AppBar(title: const Text('全局搜索')),
        body: body,
      );
    }
    return body;
  }
}

class _SearchEmptyHints extends StatelessWidget {
  const _SearchEmptyHints({
    required this.go,
    required this.program,
    required this.onQuickFill,
  });

  final ValueChanged<AppRouteTab> go;
  final Program program;
  final ValueChanged<String> onQuickFill;

  @override
  Widget build(BuildContext context) {
    final wm = context.wm;
    final suggestions = <String>{};
    if (!program.isArchived) {
      for (final item in program.allItems) {
        final title = item.title.trim();
        if (title.isNotEmpty) suggestions.add(title);
        if (suggestions.length == 6) break;
      }
    }
    return Padding(
      padding: const EdgeInsets.all(22),
      child: ListView(
        children: [
          Text(
            '快速前往 · ${program.name}',
            style: TextStyle(
              fontWeight: FontWeight.w600,
              color: wm.textPrimary,
            ),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final tab in AppRouteTab.values)
                ActionChip(label: Text(tab.label), onPressed: () => go(tab)),
            ],
          ),
          const Divider(height: 34),
          Text(
            '支持搜索所有未归档项目的课程、小节、验收标准与资料链接。',
            style: TextStyle(fontSize: 13, color: wm.textMuted),
          ),
          if (suggestions.isNotEmpty) ...[
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final title in suggestions)
                  ActionChip(
                    label: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    onPressed: () => onQuickFill(title),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
