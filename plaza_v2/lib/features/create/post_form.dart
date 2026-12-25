import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/photos/photos.dart';
import '../../core/video/tour.dart';
export '../../core/utils/naira_input.dart';

/// What to tell someone when their post didn't go through. The database explains its own refusals.
String postProblem(Object e) {
  if (e is PhotoProblem) return e.message;
  if (e is PostgrestException) {
    final h = e.hint ?? '';
    if (h.startsWith('post_') || h.startsWith('section_') || h.startsWith('need_') || const {'campus_not_open', 'fee_not_set', 'sign_in', 'pay_to_post'}.contains(h)) return e.message;
    return "Plaza couldn't save this. Your text and photos are still here, so try again in a moment.";
  }
  return "Couldn't publish. Check your connection and try again. Your text and photos are still here.";
}

/// Checks the form and moves to the first field that needs attention.
bool checkForm(GlobalKey<FormState> form) {
  final wrong = form.currentState!.validateGranularly();
  if (wrong.isEmpty) return true;
  // Fields come back in no fixed order, so go to the highest one.
  double top(FormFieldState<Object?> f) => (f.context.findRenderObject()! as RenderBox).localToGlobal(Offset.zero).dy;
  final first = wrong.reduce((a, b) => top(a) <= top(b) ? a : b);
  Scrollable.ensureVisible(first.context, alignment: .2, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
  return false;
}

/// Asks before leaving a form with something in it.
class LeaveGuard extends StatelessWidget {
  const LeaveGuard({super.key, required this.changed, required this.busy, this.editing = false, required this.child});
  final bool Function() changed;
  final bool busy, editing;
  final Widget child;

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: false,
        onPopInvokedWithResult: (popped, _) async {
          if (popped || busy) return;
          final nav = Navigator.of(context);
          final leave = !changed() ||
              (await showDialog<bool>(
                    context: context,
                    builder: (c) => AlertDialog(
                      title: Text(editing ? 'Leave without saving?' : 'Leave without publishing?'),
                      content: Text(editing ? 'Your changes will be lost.' : 'What you added here will be lost.'),
                      actions: [
                        TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Leave')),
                        FilledButton(onPressed: () => Navigator.pop(c, false), child: const Text('Keep editing')),
                      ],
                    ),
                  ) ??
                  false);
          if (leave && context.mounted) nav.pop();
        },
        child: child,
      );
}

/// The button at the bottom of every form.
class PublishBar extends StatelessWidget {
  const PublishBar({super.key, required this.label, required this.photos, this.tour, required this.busy, required this.onPressed});
  final String label;
  final PhotoSet photos;
  final TourVideo? tour;
  final bool busy;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
          child: ListenableBuilder(
            listenable: Listenable.merge([photos, tour]),
            builder: (context, _) => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (busy && !photos.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(end: photos.saved / photos.items.length),
                    duration: const Duration(milliseconds: 300),
                    builder: (_, v, _) => LinearProgressIndicator(value: v, minHeight: 8, borderRadius: BorderRadius.circular(8), semanticsLabel: 'Photos uploaded'),
                  ),
                ),
              FilledButton(
                onPressed: busy || photos.preparing ? null : onPressed,
                child: Text(
                  !busy
                      ? (photos.preparing ? 'Getting photos ready…' : label)
                      : photos.saved < photos.items.length
                      ? 'Uploading photo ${photos.saved + 1} of ${photos.items.length}…'
                      : tour?.progress != null
                      ? 'Uploading the video…'
                      : 'Saving…',
                ),
              ),
            ]),
          ),
        ),
      );
}
