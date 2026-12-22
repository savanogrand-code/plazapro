import 'dart:typed_data';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import '../../core/data/models/models.dart';
import '../../core/providers.dart';
import '../../core/theme/theme.dart';
import '../../core/theme/tokens.dart';
import '../../core/widgets/ui.dart';

enum _Track { student, resident, host }

class _Doc {
  _Doc(this.key, this.column, this.title, this.hint, this.icon, {this.camera = false});
  final String key, column, title, hint;
  final IconData icon;
  final bool camera;
}

final _docs = {
  _Track.student: [
    _Doc('student_id', 'student_id_url', 'Student ID card', 'Front of your school ID, all text readable', Icons.badge_outlined),
    _Doc('selfie', 'selfie_with_id_url', 'Selfie holding your ID', 'Your face and the ID together, good light', Icons.face_retouching_natural_outlined, camera: true),
  ],
  _Track.resident: [
    _Doc('nin', 'nin_url', 'NIN slip or national ID', 'Your name and NIN must be visible', Icons.credit_card_outlined),
    _Doc('selfie', 'selfie_with_id_url', 'Selfie holding your ID', 'Your face and the ID together, good light', Icons.face_retouching_natural_outlined, camera: true),
  ],
  _Track.host: [
    _Doc('nin', 'nin_url', 'NIN slip or national ID', 'Your name and NIN must be visible', Icons.credit_card_outlined),
    _Doc('property_doc', 'property_doc_url', 'Proof of property', 'Receipt, C of O, or letter of authority from the owner', Icons.description_outlined),
  ],
};

class VerificationScreen extends ConsumerStatefulWidget {
  const VerificationScreen({super.key});
  @override
  ConsumerState<VerificationScreen> createState() => _VerificationState();
}

class _VerificationState extends ConsumerState<VerificationScreen> {
  _Track? _track;
  final _files = <String, ({String name, Uint8List bytes})>{};
  final _matric = TextEditingController();
  bool _busy = false, _resubmitting = false;
  String? _progress;

  @override
  void initState() {
    super.initState();
    final role = ref.read(myProfileProvider).value?.role;
    if (role == 'landlord') _track = _Track.host;
  }

  @override
  void dispose() {
    _matric.dispose();
    super.dispose();
  }

  Future<void> _pick(_Doc d) async {
    final source = d.camera
        ? await showModalBottomSheet<ImageSource>(
            context: context,
            builder: (c) => SafeArea(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                ListTile(leading: const Icon(Icons.photo_camera_outlined), title: const Text('Take a photo'), onTap: () => Navigator.pop(c, ImageSource.camera)),
                ListTile(leading: const Icon(Icons.photo_library_outlined), title: const Text('Choose from gallery'), onTap: () => Navigator.pop(c, ImageSource.gallery)),
              ]),
            ),
          )
        : ImageSource.gallery;
    if (source == null) return;
    final f = await ImagePicker().pickImage(source: source, imageQuality: 85, maxWidth: 2000);
    if (f == null) return;
    final bytes = await f.readAsBytes();
    setState(() => _files[d.key] = (name: f.name, bytes: bytes));
  }

  bool get _complete {
    if (_track == null) return false;
    final docsOk = _docs[_track]!.every((d) => _files.containsKey(d.key));
    return docsOk && (_track != _Track.student || _matric.text.trim().length >= 6);
  }

  Future<void> _submit() async {
    if (!_complete) return;
    setState(() => _busy = true);
    final repo = ref.read(repoProvider);
    try {
      final fields = <String, String>{};
      final docs = _docs[_track]!;
      for (var i = 0; i < docs.length; i++) {
        final d = docs[i];
        setState(() => _progress = 'Uploading ${i + 1} of ${docs.length}…');
        final f = _files[d.key]!;
        fields[d.column] = await repo.uploadKycDocument(d.key, f.name, f.bytes);
      }
      if (_track == _Track.student) fields['matric_number'] = _matric.text.trim().toUpperCase();
      setState(() => _progress = 'Submitting…');
      await repo.submitKyc(fields);
      ref.invalidate(myKycProvider);
      ref.invalidate(myProfileProvider);
      setState(() {
        _resubmitting = false;
        _files.clear();
      });
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Submission failed. Your photos are kept. Try again.")));
      }
    } finally {
      if (mounted) setState(() => (_busy = false, _progress = null));
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(verificationStateProvider);
    final kyc = ref.watch(myKycProvider);
    final profile = ref.watch(myProfileProvider).value;

    Widget body;
    if (kyc.isLoading && !kyc.hasValue) {
      body = const Center(child: CircularProgressIndicator());
    } else if (state == VerificationState.verified) {
      body = const _StatusView(
        tone: BadgeTone.verified,
        icon: Icons.verified_rounded,
        title: "You're verified",
        message: 'Your green badge now shows on your profile, your listings and your chats.',
      );
    } else if (state == VerificationState.pending && !_resubmitting) {
      final at = kyc.value?.submittedAt;
      body = _StatusView(
        tone: BadgeTone.accent,
        icon: Icons.hourglass_top_rounded,
        title: 'Under review',
        message: 'Our team usually reviews documents within 24–48 hours. We\'ll notify you when it\'s done.'
            '${at != null ? '\n\nSubmitted ${at.toLocal().day}/${at.toLocal().month}/${at.toLocal().year}.' : ''}',
      );
    } else if (state == VerificationState.rejected && !_resubmitting) {
      final reason = kyc.value?.rejectionReason ?? profile?.rejectionReason;
      body = _StatusView(
        tone: BadgeTone.neutral,
        icon: Icons.error_outline_rounded,
        title: 'Not approved yet',
        message: reason ?? 'Your documents could not be verified. Check that photos are clear and details match your profile.',
        action: 'Submit again',
        onAction: () => setState(() => _resubmitting = true),
      );
    } else {
      body = _form(context);
    }

    return Scaffold(appBar: AppBar(title: const Text('Verification')), body: body);
  }

  Widget _form(BuildContext context) {
    return ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 40), children: [
      Text('Get your green badge', style: context.text.headlineLarge),
      const SizedBox(height: 8),
      Text(
        'Verified members get more replies, and verified hosts rank higher in housing search. Your documents are stored privately. Only the review team can see them.',
        style: context.text.bodyLarge?.copyWith(color: context.plaza.muted),
      ),
      const SizedBox(height: 24),
      Text('I am a…', style: context.text.titleMedium),
      const SizedBox(height: 10),
      IntrinsicHeight(child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Expanded(child: _TrackCard(icon: Icons.school_outlined, title: 'Student', sub: 'School ID', selected: _track == _Track.student, onTap: () => setState(() => _track = _Track.student))),
        const SizedBox(width: 10),
        Expanded(child: _TrackCard(icon: Icons.person_outline_rounded, title: 'Resident', sub: 'Not a student', selected: _track == _Track.resident, onTap: () => setState(() => _track = _Track.resident))),
        const SizedBox(width: 10),
        Expanded(child: _TrackCard(icon: Icons.home_work_outlined, title: 'Host', sub: 'Rents out rooms', selected: _track == _Track.host, onTap: () => setState(() => _track = _Track.host))),
      ])),
      if (_track != null) ...[
        const SizedBox(height: 28),
        Text('Documents', style: context.text.titleMedium),
        const SizedBox(height: 10),
        for (final d in _docs[_track]!) ...[
          _DocTile(doc: d, file: _files[d.key]?.bytes, onTap: _busy ? null : () => _pick(d), onClear: () => setState(() => _files.remove(d.key))),
          const SizedBox(height: 12),
        ],
        if (_track == _Track.student) ...[
          const SizedBox(height: 4),
          TextField(
            controller: _matric,
            textCapitalization: TextCapitalization.characters,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(labelText: 'Matric number', hintText: 'As written on your ID'),
          ),
        ],
        const SizedBox(height: 24),
        FilledButton(
          onPressed: _complete && !_busy ? _submit : null,
          child: _busy
              ? Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2.2, color: Colors.white)),
                  const SizedBox(width: 12),
                  Text(_progress ?? ''),
                ])
              : const Text('Submit for review'),
        ),
        const SizedBox(height: 12),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(Icons.lock_outline_rounded, size: 16, color: context.plaza.muted),
          const SizedBox(width: 6),
          Expanded(child: Text('Fake or edited documents lead to a permanent ban.', style: context.text.bodySmall)),
        ]),
      ],
    ]);
  }
}

class _TrackCard extends StatelessWidget {
  const _TrackCard({required this.icon, required this.title, required this.sub, required this.selected, required this.onTap});
  final IconData icon;
  final String title, sub;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        selected: selected,
        button: true,
        child: AnimatedContainer(
          duration: PMotion.fast,
          decoration: BoxDecoration(
            color: selected ? context.plaza.accentSoft : context.colors.surface,
            borderRadius: PRadius.all(PRadius.lg),
            border: Border.all(color: selected ? context.colors.primary : context.plaza.line, width: selected ? 1.6 : 1),
          ),
          child: InkWell(
            borderRadius: PRadius.all(PRadius.lg),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Icon(icon, color: context.plaza.accentText),
                const SizedBox(height: 12),
                Text(title, style: context.text.titleMedium),
                Text(sub, style: context.text.bodySmall),
              ]),
            ),
          ),
        ),
      );
}

class _DocTile extends StatelessWidget {
  const _DocTile({required this.doc, required this.file, required this.onTap, required this.onClear});
  final _Doc doc;
  final Uint8List? file;
  final VoidCallback? onTap, onClear;

  @override
  Widget build(BuildContext context) {
    final done = file != null;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(children: [
            ClipRRect(
              borderRadius: PRadius.all(PRadius.sm),
              child: SizedBox(
                width: 64,
                height: 64,
                child: done
                    ? Image.memory(file!, fit: BoxFit.cover)
                    : ColoredBox(color: context.plaza.sunken, child: Icon(doc.icon, color: context.plaza.muted)),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(doc.title, style: context.text.titleMedium),
                const SizedBox(height: 2),
                Text(done ? 'Added. Tap to replace.' : doc.hint, style: context.text.bodySmall),
              ]),
            ),
            if (done)
              IconButton(tooltip: 'Remove', onPressed: onClear, icon: Icon(Icons.check_circle_rounded, color: context.plaza.verified))
            else
              Icon(Icons.add_circle_outline_rounded, color: context.plaza.accentText),
          ]),
        ),
      ),
    );
  }
}

class _StatusView extends StatelessWidget {
  const _StatusView({required this.tone, required this.icon, required this.title, required this.message, this.action, this.onAction});
  final BadgeTone tone;
  final IconData icon;
  final String title, message;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (tone) {
      BadgeTone.verified => (context.plaza.verifiedSoft, context.plaza.verified),
      BadgeTone.accent => (context.plaza.accentSoft, context.plaza.accentText),
      _ => (context.plaza.sunken, context.colors.onSurface),
    };
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(width: 88, height: 88, decoration: BoxDecoration(color: bg, shape: BoxShape.circle), child: Icon(icon, size: 42, color: fg)),
          const SizedBox(height: 20),
          Text(title, style: context.text.headlineLarge, textAlign: TextAlign.center),
          const SizedBox(height: 10),
          Text(message, style: context.text.bodyLarge?.copyWith(color: context.plaza.muted), textAlign: TextAlign.center),
          const SizedBox(height: 28),
          if (action != null)
            FilledButton(onPressed: onAction, child: Text(action!))
          else
            OutlinedButton(onPressed: () => context.pop(), child: const Text('Done')),
        ]),
      ),
    );
  }
}
