import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/providers.dart';
import '../../core/theme/theme.dart';
import '../../core/theme/tokens.dart';
import '../../core/widgets/listing_card.dart';
import '../../core/widgets/ui.dart';
import '../chat/chat_screens.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(myProfileProvider);
    final mine = ref.watch(myListingsProvider);
    final savedCount = ref.watch(favoritesProvider).value?.length;
    final chatCount = ref.watch(conversationsProvider).value?.length;

    return Scaffold(
      appBar: AppBar(actions: [
        IconButton(tooltip: 'Settings', icon: const Icon(Icons.settings_outlined), onPressed: () => context.push('/settings')),
      ]),
      body: me.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => ErrorState(onRetry: () => ref.invalidate(myProfileProvider)),
        data: (p) => RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(myProfileProvider);
            ref.invalidate(myListingsProvider);
          },
          child: CustomScrollView(slivers: [
            SliverToBoxAdapter(
              child: Column(children: [
                Avatar(url: p?.avatarUrl, initials: p?.initials ?? '·', size: 92),
                const SizedBox(height: 14),
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Flexible(child: Text(p?.displayName ?? 'Your profile', style: context.text.headlineLarge, textAlign: TextAlign.center)),
                  if (p?.isVerified ?? false) ...[
                    const SizedBox(width: 8),
                    Icon(Icons.verified_rounded, color: context.plaza.verified),
                  ],
                ]),
                const SizedBox(height: 4),
                Text(
                  [p?.department, if (p?.level != null) '${p!.level} Level'].whereType<String>().join(' · ').ifEmpty('FULAFIA community'),
                  style: context.text.bodyMedium?.copyWith(color: context.plaza.muted),
                ),
                if (!(p?.isVerified ?? false)) ...[
                  const SizedBox(height: 14),
                  Tag(
                    p?.verificationStatus == 'pending' ? 'Verification in review' : 'Not verified yet',
                    tone: p?.verificationStatus == 'pending' ? BadgeTone.accent : BadgeTone.neutral,
                    icon: Icons.badge_outlined,
                  ),
                ],
                const SizedBox(height: 22),
                Padding(
                  padding: PSpace.page,
                  child: Card(
                    child: IntrinsicHeight(
                      child: Row(children: [
                        _Stat(mine.value?.length, 'Listings'),
                        VerticalDivider(color: context.plaza.line),
                        _Stat(savedCount, 'Saved', onTap: () => context.push('/saved')),
                        VerticalDivider(color: context.plaza.line),
                        _Stat(chatCount, 'Chats', onTap: () => context.go('/chats')),
                      ]),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                  child: SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: () => context.push('/profile/edit'),
                      icon: const Icon(Icons.edit_outlined, size: 18),
                      label: const Text('Edit profile'),
                    ),
                  ),
                ),
              ]),
            ),
            const SliverToBoxAdapter(child: SectionHeader('Your listings')),
            ...mine.when(
              loading: () => [const ListingGrid(items: [], loading: true)],
              error: (_, _) => [SliverToBoxAdapter(child: ErrorState(onRetry: () => ref.invalidate(myListingsProvider)))],
              data: (items) => items.isEmpty
                  ? [
                      const SliverToBoxAdapter(
                        child: EmptyState(icon: Icons.add_home_outlined, title: 'No listings yet', message: 'Tap + to list a lodge or sell an item.'),
                      ),
                    ]
                  : [ListingGrid(items: items)],
            ),
          ]),
        ),
      ),
    );
  }
}

extension on String {
  String ifEmpty(String other) => isEmpty ? other : this;
}

class _Stat extends StatelessWidget {
  const _Stat(this.value, this.label, {this.onTap});
  final int? value;
  final String label;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => Expanded(
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Column(children: [
              Text(value?.toString() ?? '–', style: context.text.headlineMedium),
              Text(label, style: context.text.bodySmall),
            ]),
          ),
        ),
      );
}

class EditProfileScreen extends ConsumerStatefulWidget {
  const EditProfileScreen({super.key});
  @override
  ConsumerState<EditProfileScreen> createState() => _EditProfileState();
}

class _EditProfileState extends ConsumerState<EditProfileScreen> {
  late final _p = ref.read(myProfileProvider).value;
  late final _name = TextEditingController(text: _p?.fullName);
  late final _bio = TextEditingController(text: _p?.bio);
  late final _dept = TextEditingController(text: _p?.department);
  late final _phone = TextEditingController(text: _p?.phoneNumber);
  late String? _level = _p?.level;
  bool _busy = false;

  Future<void> _save() async {
    setState(() => _busy = true);
    try {
      await ref.read(repoProvider).updateProfile({
        'full_name': _name.text.trim(),
        'bio': _bio.text.trim(),
        'department': _dept.text.trim(),
        'phone_number': _phone.text.trim(),
        'level': _level,
      });
      ref.invalidate(myProfileProvider);
      if (mounted) context.pop();
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Couldn't save changes")));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Edit profile'), actions: [
          TextButton(onPressed: _busy ? null : _save, child: const Text('Save')),
          const SizedBox(width: 8),
        ]),
        body: ListView(padding: const EdgeInsets.all(20), children: [
          _field('Full name', _name),
          _field('Department', _dept),
          Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: DropdownButtonFormField<String>(
              initialValue: _level,
              decoration: const InputDecoration(labelText: 'Level'),
              items: [for (final l in ['100', '200', '300', '400', '500', '600']) DropdownMenuItem(value: l, child: Text('$l Level'))],
              onChanged: (v) => setState(() => _level = v),
            ),
          ),
          _field('Phone', _phone, type: TextInputType.phone),
          _field('Bio', _bio, lines: 4),
        ]),
      );

  Widget _field(String label, TextEditingController c, {int lines = 1, TextInputType? type}) => Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: TextField(controller: c, maxLines: lines, keyboardType: type, decoration: InputDecoration(labelText: label)),
      );
}

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = ref.watch(themeModeProvider);
    Widget group(String title, List<Widget> tiles) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(padding: const EdgeInsets.fromLTRB(20, 24, 20, 8), child: Text(title, style: context.text.labelSmall)),
          Padding(
            padding: PSpace.page,
            child: Card(
              child: Column(children: [
                for (var i = 0; i < tiles.length; i++) ...[if (i > 0) const Divider(indent: 56), tiles[i]],
              ]),
            ),
          ),
        ]);

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(children: [
        group('APPEARANCE', [
          Padding(
            padding: const EdgeInsets.all(12),
            child: SegmentedButton<ThemeModeSetting>(
              segments: const [
                ButtonSegment(value: ThemeModeSetting.system, label: Text('System'), icon: Icon(Icons.brightness_auto_outlined)),
                ButtonSegment(value: ThemeModeSetting.light, label: Text('Light'), icon: Icon(Icons.light_mode_outlined)),
                ButtonSegment(value: ThemeModeSetting.dark, label: Text('Dark'), icon: Icon(Icons.dark_mode_outlined)),
              ],
              selected: {mode},
              onSelectionChanged: (s) => ref.read(themeModeProvider.notifier).set(s.first),
            ),
          ),
        ]),
        group('ACCOUNT', [
          ListTile(leading: const Icon(Icons.person_outline), title: const Text('Edit profile'), trailing: const Icon(Icons.chevron_right), onTap: () => context.push('/profile/edit')),
          ListTile(leading: const Icon(Icons.favorite_border), title: const Text('Saved'), trailing: const Icon(Icons.chevron_right), onTap: () => context.push('/saved')),
        ]),
        group('ABOUT', [
          const ListTile(leading: Icon(Icons.info_outline), title: Text('Plaza for FULAFIA'), subtitle: Text('BT-LINKS CYBER VENTURES · BN 8626419')),
        ]),
        Padding(
          padding: const EdgeInsets.all(20),
          child: OutlinedButton(
            style: OutlinedButton.styleFrom(foregroundColor: context.colors.error),
            onPressed: () async {
              await ref.read(supabaseProvider).auth.signOut();
              if (context.mounted) context.go('/welcome');
            },
            child: const Text('Sign out'),
          ),
        ),
      ]),
    );
  }
}
