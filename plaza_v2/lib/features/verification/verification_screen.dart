import 'dart:typed_data';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/photos/photo_field.dart';
import '../../core/photos/photos.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;
import '../../core/data/models/models.dart';
import '../../core/providers.dart';
import '../../core/theme/theme.dart';
import '../../core/theme/tokens.dart';
import '../../core/widgets/ui.dart';
import '../../core/motion/plaza_line.dart';

enum _Track { student, resident, host }

class _Doc {
  _Doc(this.key, this.column, this.title, this.hint, this.icon);
  final String key, column, title, hint;
  final IconData icon;
}

final _docs = {
  _Track.student: [
    _Doc('student_id', 'student_id_url', 'Student ID card', 'Front of your school ID, all text readable', Icons.badge_outlined),
    _Doc('selfie', 'selfie_with_id_url', 'Selfie holding your ID', 'Your face and the ID together, good light', Icons.face_retouching_natural_outlined),
  ],
  _Track.resident: [
    _Doc('nin', 'nin_url', 'NIN slip or national ID', 'Your name and NIN must be visible', Icons.credit_card_outlined),
    _Doc('selfie', 'selfie_with_id_url', 'Selfie holding your ID', 'Your face and the ID together, good light', Icons.face_retouching_natural_outlined),
  ],
  _Track.host: [
    _Doc('nin', 'nin_url', 'NIN slip or national ID', 'Your name and NIN must be visible', Icons.credit_card_outlined),
    _Doc('selfie', 'selfie_with_id_url', 'Selfie holding your ID', 'Your face and the ID together, good light', Icons.face_retouching_natural_outlined),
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
  final _files = <String, Uint8List>{};
  final _matric = TextEditingController();
  bool _busy = false, _resubmitting = false, _agreed = false, _toHost = false;
  String? _progress;

  @override
  void initState() {
    super.initState();
    final role = ref.read(myProfileProvider).value?.role;
    if (role == 'landlord') _track = _Track.host;
    // A decision may have come in since these were last read
    Future.microtask(() {
      if (!mounted) return;
      ref.invalidate(myKycProvider);
      ref.invalidate(myProfileProvider);
    });
  }

  @override
  void dispose() {
    _matric.dispose();
    super.dispose();
  }

  Future<void> _pick(_Doc d) async {
    try {
      final f = (await pickPhotos(context, room: 1)).firstOrNull;
      if (f == null) return;
      final bytes = await preparePhoto(f, maxSide: 2000);
      if (mounted) setState(() => _files[d.key] = bytes);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e is PhotoProblem ? e.message : "Couldn't open that photo. Try again.")));
    }
  }

  bool get _complete {
    if (_track == null || !_agreed) return false;
    final docsOk = _docs[_track]!.every((d) => _files.containsKey(d.key));
    return docsOk && (_track != _Track.student || _matric.text.trim().length >= 4);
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
        fields[d.column] = await repo.uploadKycDocument(d.key, _files[d.key]!);
      }
      if (_track == _Track.student) fields['matric_number'] = _matric.text.trim().toUpperCase();
      setState(() => _progress = 'Submitting…');
      await repo.submitKyc(fields);
      ref.invalidate(myKycProvider);
      ref.invalidate(myProfileProvider);
      setState(() {
        _resubmitting = _toHost = false;
        _files.clear();
      });
    } on PostgrestException catch (e) {
      // The database says what's wrong in plain words when it's something they can fix
      final known = e.hint?.startsWith('kyc_') ?? false;
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(known ? e.message : "Couldn't send your documents. Your photos are kept. Try again.")));
      }
      if (known) {
        ref.invalidate(myKycProvider);
        ref.invalidate(myProfileProvider);
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Couldn't send your documents. Your photos are kept. Try again.")));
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
      body = const PlazaLoader();
    } else if (state == VerificationState.verified) {
      final k = kyc.value;
      if (_toHost) {
        body = _form(context);
      } else if (k?.status == 'pending') {
        body = const _StatusView(
          tone: BadgeTone.accent,
          icon: Icons.hourglass_top_rounded,
          title: 'Checking your host documents',
          message: 'Our team usually takes 24–48 hours. We’ll tell you when it’s done. You keep your verified badge meanwhile.',
        );
      } else if (k?.isHost ?? false) {
        body = const _StatusView(
          tone: BadgeTone.verified,
          icon: Icons.verified_rounded,
          title: "You're a verified host",
          message: 'Your green badge shows on your profile, in your chats and on your lodges.',
        );
      } else {
        final refused = k?.hostRefused ?? false;
        body = _StatusView(
          tone: BadgeTone.verified,
          icon: Icons.verified_rounded,
          title: "You're verified",
          message: refused
              ? 'You keep your green badge. We couldn’t approve you as a host yet: ${k?.rejectionReason ?? 'please check your documents.'}'
              : 'Your green badge shows on your profile and in your chats.\n\nWant to list a place to rent? Apply as a host. You keep your badge while we check.',
          action: refused ? 'Apply as a host again' : 'Become a host',
          onAction: () => setState(() => (_toHost = true, _track = _Track.host)),
        );
      }
    } else if (state == VerificationState.pending && !_resubmitting) {
      final at = kyc.value?.submittedAt;
      body = _StatusView(
        tone: BadgeTone.accent,
        icon: Icons.hourglass_top_rounded,
        title: 'Under review',
        message: 'Our team usually reviews documents within 24–48 hours. We\'ll notify you when it\'s done. Until then, you can\'t change your name or your photos.'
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

    return Scaffold(appBar: PlazaBar(title: const Text('Verification')), body: body);
  }

  Widget _form(BuildContext context) {
    return ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 40), children: [
      Text(_toHost ? 'Become a host' : 'Get your green badge', style: context.text.headlineLarge),
      const SizedBox(height: 8),
      Text(
        _toHost ? 'We check your ID and that the place is yours to rent out. Your badge stays while we do.' : 'It shows people that Plaza checked your ID. You can still use Plaza without it.',
        style: context.text.bodyLarge?.copyWith(color: context.plaza.muted),
      ),
      const SizedBox(height: 24),
      if (!_toHost) Text('I am a…', style: context.text.titleMedium),
      const SizedBox(height: 10),
      if (!_toHost) IntrinsicHeight(child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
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
          _DocTile(doc: d, file: _files[d.key], onTap: _busy ? null : () => _pick(d), onClear: _busy ? null : () => setState(() => _files.remove(d.key))),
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
        Text('Before you send', style: context.text.titleMedium),
        const SizedBox(height: 8),
        for (final (icon, rule) in [
          (Icons.person_outline_rounded, 'Use your own ID. The name must match your Plaza profile.'),
          (Icons.lock_outline_rounded, 'Your photos are private. Only Plaza admins can open them, to check who you are.'),
          (Icons.delete_outline_rounded, 'Once we have decided, you can ask us to delete them: compliance@plazapro.shop'),
          (Icons.block_rounded, 'Fake or edited documents can get your account suspended.'),
        ])
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(icon, size: 18, color: context.plaza.muted),
              const SizedBox(width: 10),
              Expanded(child: Text(rule, style: context.text.bodyMedium)),
            ]),
          ),
        CheckboxListTile(
          value: _agreed,
          onChanged: _busy ? null : (v) => setState(() => _agreed = v ?? false),
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          title: Text('These are my own documents, and Plaza may use them to check my identity.', style: context.text.bodyMedium),
        ),
        const SizedBox(height: 12),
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
              padding: const EdgeInsets.all(14),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Icon(icon, color: context.plaza.accentText),
                const SizedBox(height: 12),
                FittedBox(fit: BoxFit.scaleDown, child: Text(title, style: context.text.titleMedium)),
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
            OutlinedButton(onPressed: () => leavePage(context, '/profile'), child: const Text('Done')),
        ]),
      ),
    );
  }
}
