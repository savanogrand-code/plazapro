import '../../core/feed.dart';
import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/campus.dart';
import '../../core/providers.dart';
import '../../core/router/web_links.dart';
import '../../core/theme/theme.dart';
import '../../core/theme/tokens.dart';
import '../../core/utils/share.dart';
import '../../core/widgets/report.dart';
import '../../core/widgets/ui.dart';
import '../create/post_style.dart';
import 'exam_text.dart';
import 'offline.dart' as offline;
import 'study_data.dart';

/// Small raised and lowered signs such as ⁻ and ₂, which many fonts lack.
const _maths = ['PlazaMaths'];

class StudyScreen extends ConsumerStatefulWidget {
  const StudyScreen({super.key});
  @override
  ConsumerState<StudyScreen> createState() => _StudyState();
}

class _StudyState extends ConsumerState<StudyScreen> {
  String? _type, _level;
  String _text = '';
  Timer? _wait;

  @override
  void dispose() {
    _wait?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final q = (type: _type, level: _level, text: _text);
    final papers = ref.watch(papersProvider(q));
    final waiting = ref.watch(myWaitingPapersProvider).value ?? const [];
    final plain = _type == null && _level == null && _text.isEmpty;
    return Scaffold(
      appBar: AppBar(
        title: Text('Study', style: context.text.headlineMedium),
        actions: [
          if (offline.canSaveOffline) TextButton.icon(onPressed: () => context.push('/study/saved'), icon: const Icon(Icons.download_done_rounded), label: const Text('On this phone')),
          const SizedBox(width: 8),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(shape: const StadiumBorder(), onPressed: () => context.push('/study/new'), icon: const Icon(Icons.add_a_photo_outlined), label: const Text('Add a paper')),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(myWaitingPapersProvider);
          final _ = await ref.refresh(papersProvider(q).future);
        },
        child: MoreOnScroll(onMore: () => ref.read(papersProvider(q).notifier).more(), child: CustomScrollView(slivers: [
          SliverToBoxAdapter(
            child: SearchField(
              hint: 'Course code or title',
              onChanged: (v) {
                _wait?.cancel();
                _wait = Timer(const Duration(milliseconds: 350), () => setState(() => _text = v));
              },
            ),
          ),
          const SliverToBoxAdapter(child: SizedBox(height: 12)),
          SliverToBoxAdapter(child: PillRow(options: const {null: 'All', ...paperTypes}, selected: _type, onSelect: (v) => setState(() => _type = v))),
          const SliverToBoxAdapter(child: SizedBox(height: 8)),
          SliverToBoxAdapter(child: PillRow(options: {null: 'Every level', for (final l in paperLevels) l: l.replaceAll(' Level', 'L')}, selected: _level, onSelect: (v) => setState(() => _level = v))),
          const SliverToBoxAdapter(child: SizedBox(height: 16)),
          if (plain && waiting.isNotEmpty)
            SliverPadding(
              padding: PSpace.page,
              sliver: SliverList.list(children: [
                for (final p in waiting)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.hourglass_top_rounded, color: context.plaza.accentText),
                    title: Text('${p.code} ${p.title}', maxLines: 1, overflow: TextOverflow.ellipsis),
                    subtitle: const Text('Sent by you. An admin is checking it.'),
                    onTap: () => context.push('/study/${p.id}'),
                  ),
                const SizedBox(height: 8),
              ]),
            ),
          ...papers.when(
            loading: () => [
              SliverPadding(
                padding: PSpace.page,
                sliver: SliverList.separated(itemCount: 6, separatorBuilder: (_, _) => const SizedBox(height: 10), itemBuilder: (_, _) => const Skeleton(height: 88, radius: PRadius.lg)),
              ),
            ],
            error: (_, _) => [SliverFillRemaining(hasScrollBody: false, child: ErrorState(onRetry: () => ref.invalidate(papersProvider(q))))],
            data: (f) => f.items.isEmpty && !f.more
                ? [
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: EmptyState(
                        icon: Icons.menu_book_outlined,
                        title: plain ? 'No papers yet' : 'Nothing found',
                        message: plain ? 'Have a past question? Snap it and share it with everyone.' : 'Try the course code, like CSC 201.',
                      ),
                    ),
                  ]
                : [
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
                      sliver: SliverList.separated(itemCount: f.items.length, separatorBuilder: (_, _) => const SizedBox(height: 10), itemBuilder: (_, i) => PaperRow(f.items[i])),
                    ),
                    FeedEnd(f, onRetry: () => ref.read(papersProvider(q).notifier).more(again: true)),
                  ],
          ),
        ])),
      ),
    );
  }
}

class PaperRow extends StatelessWidget {
  const PaperRow(this.p, {super.key});
  final StudyPaper p;
  @override
  Widget build(BuildContext context) => Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => context.push('/study/${p.id}'),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(children: [
              Container(
                width: 76,
                constraints: const BoxConstraints(minHeight: 64),
                alignment: Alignment.center,
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(color: PostKind.paper.pop, borderRadius: PRadius.all(PRadius.sm)),
                child: FittedBox(fit: BoxFit.scaleDown, child: Text(p.code.replaceFirst(' ', '\n'), textAlign: TextAlign.center, style: signFont(20))),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(p.title, style: context.text.titleMedium, maxLines: 2, overflow: TextOverflow.ellipsis),
                  const SizedBox(height: 4),
                  Text([paperTypes[p.type]!, p.when].where((s) => s.isNotEmpty).join(' · '), style: context.text.bodySmall),
                ]),
              ),
            ]),
          ),
        ),
      );
}

class SavedPapersScreen extends ConsumerWidget {
  const SavedPapersScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
        appBar: AppBar(title: const Text('On this phone')),
        body: ref.watch(savedPapersProvider).when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (_, _) => ErrorState(onRetry: () => ref.invalidate(savedPapersProvider)),
              data: (list) => list.isEmpty
                  ? const EmptyState(icon: Icons.download_outlined, title: 'Nothing saved yet', message: 'Open a paper and tap Save. You can then read it without data.')
                  : ListView.separated(padding: const EdgeInsets.all(16), itemCount: list.length, separatorBuilder: (_, _) => const SizedBox(height: 10), itemBuilder: (_, i) => PaperRow(list[i])),
            ),
      );
}

class PaperScreen extends ConsumerStatefulWidget {
  const PaperScreen({super.key, required this.id});
  final String id;
  @override
  ConsumerState<PaperScreen> createState() => _PaperState();
}

class _PaperState extends ConsumerState<PaperScreen> {
  bool? _pdf; // null until the person chooses
  bool _busy = false, _helped = false;

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((p) {
      if (mounted) setState(() => _helped = p.getBool('helped_${widget.id}') ?? false);
    });
  }

  void _say(String s) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s)));

  Future<void> _save(StudyPaper p, bool saved) async {
    setState(() => _busy = true);
    try {
      if (saved) {
        await offline.removePaper(p.id);
      } else {
        await offline.savePaper(p.row, p.hasFile ? await ref.read(pdfProvider(p.id).future) : null);
        unawaited(ref.read(studyProvider).count('downloads', p.id));
      }
      ref.invalidate(savedPapersProvider);
      if (mounted) _say(saved ? 'Removed from this phone' : 'Saved. You can read it without data.');
    } catch (_) {
      if (mounted) _say("Couldn't save it. Check your connection and your phone's storage.");
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _thank(StudyPaper p) async {
    setState(() => _helped = true);
    await (await SharedPreferences.getInstance()).setBool('helped_${p.id}', true);
    unawaited(ref.read(studyProvider).count('upvotes', p.id));
  }

  void _ask(StudyPaper p, [String question = '']) {
    if (ref.read(currentUserIdProvider) == null) return unawaited(context.push(withReturn('/sign-in', '/study/${p.id}')));
    showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        constraints: const BoxConstraints(maxWidth: 720),
        builder: (_) => AskSheet(paper: p, question: question),
      );
  }

  @override
  Widget build(BuildContext context) => ref.watch(paperProvider(widget.id)).when(
        loading: () => Scaffold(appBar: AppBar(), body: const Center(child: CircularProgressIndicator())),
        error: (_, _) => Scaffold(appBar: AppBar(), body: ErrorState(onRetry: () => ref.invalidate(paperProvider(widget.id)))),
        data: (p) {
          if (p == null) return Scaffold(appBar: AppBar(), body: const EmptyState(icon: Icons.search_off_rounded, title: 'Paper not found', message: 'It may have been removed.'));
          final saved = (ref.watch(savedPapersProvider).value ?? const []).any((s) => s.id == p.id);
          final pdf = p.words.isEmpty || (_pdf ?? false);
          return Scaffold(
            appBar: AppBar(title: Text(p.code), actions: [
              if (offline.canSaveOffline)
                IconButton(
                  tooltip: saved ? 'Remove from this phone' : 'Save to this phone',
                  onPressed: _busy ? null : () => _save(p, saved),
                  icon: _busy ? const SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2)) : Icon(saved ? Icons.download_done_rounded : Icons.download_rounded),
                ),
              if (p.verified)
                Builder(builder: (c) => IconButton(tooltip: 'Share', icon: const Icon(Icons.ios_share_rounded), onPressed: () => sharePlaza(c, path: '/study/${p.id}', text: '${p.code} ${p.title} on Plaza'))),
              if (p.verified) ReportButton(kind: 'study', id: p.id, ownerId: p.uploaderId),
            ]),
            floatingActionButton: FloatingActionButton.extended(shape: const StadiumBorder(), onPressed: () => _ask(p), icon: const Icon(Icons.lightbulb_outline_rounded), label: const Text('Ask for help')),
            body: Column(children: [
              if (p.words.isNotEmpty && p.hasFile)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                  child: SizedBox(
                    width: 260,
                    child: SegmentedButton<bool>(
                      expandedInsets: EdgeInsets.zero,
                      segments: const [ButtonSegment(value: false, label: Text('Questions')), ButtonSegment(value: true, label: Text('Paper'))],
                      selected: {pdf},
                      showSelectedIcon: false,
                      onSelectionChanged: (v) => setState(() => _pdf = v.first),
                    ),
                  ),
                ),
              Expanded(child: pdf ? _PdfPage(p) : _questions(p)),
            ]),
          );
        },
      );

  Widget _questions(StudyPaper p) => ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 110), children: [
        Text(p.title, style: context.text.displaySmall),
        const SizedBox(height: 4),
        Text([p.level, p.when].where((s) => s.isNotEmpty).join(' · '), style: context.text.bodyMedium?.copyWith(color: context.plaza.muted)),
        if (!p.verified) const Padding(padding: EdgeInsets.only(top: 10), child: Align(alignment: Alignment.centerLeft, child: Tag('Waiting for an admin', icon: Icons.hourglass_top_rounded))),
        const SizedBox(height: 18),
        for (final q in splitQuestions(p.words))
          Padding(
            padding: const EdgeInsets.only(bottom: 18),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SelectableText(q, style: context.text.bodyLarge?.copyWith(height: 1.55, fontFamilyFallback: _maths)),
              Row(children: [
                if (questionNumber(q).isNotEmpty) TextButton(onPressed: () => _ask(p, q), style: TextButton.styleFrom(padding: EdgeInsets.zero), child: const Text('Explain this')),
                if (drawingMark.hasMatch(q) && p.hasFile) ...[
                  const SizedBox(width: 18),
                  TextButton(onPressed: () => setState(() => _pdf = true), style: TextButton.styleFrom(padding: EdgeInsets.zero), child: const Text('See the drawing')),
                ],
              ]),
            ]),
          ),
        if (p.verified)
          Align(
            alignment: Alignment.centerLeft,
            child: OutlinedButton.icon(
              onPressed: _helped ? null : () => _thank(p),
              icon: Icon(_helped ? Icons.favorite_rounded : Icons.favorite_border_rounded),
              label: Text(_helped ? 'Thanks for telling us' : p.helped == 0 ? 'This helped me' : 'This helped me · ${p.helped}'),
            ),
          ),
      ]);
}

class _PdfPage extends ConsumerWidget {
  const _PdfPage(this.p);
  final StudyPaper p;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!p.hasFile) return const EmptyState(icon: Icons.insert_drive_file_outlined, title: "This paper's file is missing", message: 'Tell us and we will look for it.');
    return ref.watch(pdfProvider(p.id)).when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, _) => ErrorState(onRetry: () => ref.invalidate(pdfProvider(p.id))),
          data: (bytes) => PdfViewer.data(
            bytes,
            sourceName: p.id,
            params: PdfViewerParams(
              backgroundColor: context.plaza.sunken,
              errorBannerBuilder: (_, _, _, _) => const EmptyState(icon: Icons.insert_drive_file_outlined, title: "This file can't be opened"),
            ),
          ),
        );
  }
}

/// Asks the study helper about one question.
class AskSheet extends ConsumerStatefulWidget {
  const AskSheet({super.key, required this.paper, this.question = ''});
  final StudyPaper paper;
  final String question;
  @override
  ConsumerState<AskSheet> createState() => _AskState();
}

class _AskState extends ConsumerState<AskSheet> {
  late final _q = TextEditingController(text: widget.question);
  String _mode = 'step-by-step';
  String? _answer, _error;
  bool _busy = false;

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  Future<void> _ask() async {
    FocusScope.of(context).unfocus();
    setState(() => (_busy = true, _answer = null, _error = null));
    try {
      _answer = await ref.read(studyProvider).explain(widget.paper, _q.text.trim(), _mode, ref.read(campusProvider).id);
    } catch (_) {
      _error = "Couldn't get an answer. Check your connection and try again.";
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(20, 0, 20, 24), children: [
          Text('Ask for help', style: context.text.headlineSmall),
          const SizedBox(height: 12),
          TextField(controller: _q, minLines: 2, maxLines: 6, onChanged: (_) => setState(() {}), style: const TextStyle(fontFamilyFallback: _maths), decoration: const InputDecoration(labelText: 'Question or topic', alignLabelWithHint: true)),
          const SizedBox(height: 12),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final (id, label) in const [('step-by-step', 'Step by step'), ('marking-tips', 'What earns marks'), ('summary', 'In short')])
              ChoiceChip(label: Text(label), selected: _mode == id, onSelected: _busy ? null : (_) => setState(() => _mode = id)),
          ]),
          const SizedBox(height: 14),
          FilledButton(onPressed: _busy || _q.text.trim().isEmpty ? null : _ask, child: Text(_busy ? 'Thinking…' : _answer == null ? 'Explain it' : 'Ask again')),
          if (_error != null) Padding(padding: const EdgeInsets.only(top: 14), child: Text(_error!, style: TextStyle(color: context.colors.error))),
          if (_answer != null) ...[
            const SizedBox(height: 18),
            SelectableText.rich(TextSpan(style: context.text.bodyLarge?.copyWith(height: 1.55, fontFamilyFallback: _maths), children: readableAnswer(_answer!))),
            const SizedBox(height: 14),
            Text('Written by AI, so it can be wrong. Check it with your notes.', style: context.text.bodySmall),
          ],
        ]),
      );
}

/// The helper writes headings, bullets and bold words with signs. Shows those as they are meant.
List<TextSpan> readableAnswer(String text) {
  final out = <TextSpan>[];
  for (var line in text.trim().split('\n')) {
    final head = RegExp(r'^\s*#{1,6}\s+').hasMatch(line);
    line = line.replaceFirst(RegExp(r'^\s*#{1,6}\s+'), '').replaceFirst(RegExp(r'^\s*>\s?'), '').replaceFirstMapped(RegExp(r'^(\s*)[-*]\s+'), (m) => '${m[1]}•  ').replaceAll('`', '');
    if (RegExp(r'^\s*([-*_]\s*){3,}$').hasMatch(line)) line = '';
    final parts = line.split('**');
    for (final (i, part) in parts.indexed) {
      if (part.isNotEmpty) out.add(TextSpan(text: part, style: head || i.isOdd && i < parts.length - 1 ? const TextStyle(fontWeight: FontWeight.w700) : null));
    }
    out.add(const TextSpan(text: '\n'));
  }
  return out;
}
