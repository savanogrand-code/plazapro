import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/motion/moves.dart';
import '../../core/photos/photo_field.dart';
import '../../core/photos/photos.dart';
import '../../core/data/models/models.dart';
import '../../core/providers.dart';
import '../../core/campus.dart';
import '../../core/theme/theme.dart';
import '../moving/moving_data.dart' show myMovingProvider;
import '../moving/moving_widgets.dart' show LeavingCard;
import '../wanted/wanted_data.dart' show wantedReadyProvider;
import '../auth/auth_screens.dart' show saveMyCampus;
import '../campus/campus_picker.dart';
import '../../core/theme/tokens.dart';
import '../../core/widgets/listing_card.dart';
import '../../core/widgets/ui.dart';
import '../../core/services/push_service.dart';
import 'package:firebase_messaging/firebase_messaging.dart' show AuthorizationStatus;
import '../chat/chat_screens.dart';
import '../shop/whatsapp.dart';
import '../notifications/notification_screens.dart' show turnOnAlerts;
import 'account_screens.dart';
import '../../core/motion/plaza_line.dart';
export 'account_screens.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final face = ref.watch(myFaceProvider);
    final me = face == null ? ref.watch(myProfileProvider) : AsyncData<Profile?>(face);
    final mine = ref.watch(myListingsProvider);
    final savedCount = ref.watch(favoritesProvider).value?.length;
    final chatCount = ref.watch(conversationsProvider).value?.length;

    return Scaffold(
      appBar: AppBar(actions: [
        IconButton(tooltip: 'Settings', icon: const Icon(Icons.settings_outlined), onPressed: () => context.push('/settings')),
      ]),
      body: me.when(
        loading: () => const PlazaLoader(),
        error: (_, _) => ErrorState(onRetry: () => ref.invalidate(myProfileProvider)),
        data: (p) => PlazaRefresh(
          onRefresh: () async {
            ref.invalidate(myProfileProvider);
            ref.invalidate(myListingsProvider);
            ref.invalidate(postChecksProvider);
            ref.invalidate(myMovingProvider);
          },
          child: CustomScrollView(slivers: [
            SliverToBoxAdapter(
              child: Column(children: [
                Semantics(
                  button: true,
                  label: 'Change profile photo',
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: () => changeAvatar(context, ref),
                    child: Stack(children: [
                      Avatar(url: p?.avatarUrl, initials: p?.initials ?? '·', size: 92),
                      Positioned(
                        right: 0,
                        bottom: 0,
                        child: Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: context.colors.primary,
                            shape: BoxShape.circle,
                            border: Border.all(color: context.theme.scaffoldBackgroundColor, width: 3),
                          ),
                          child: Icon(Icons.photo_camera_rounded, size: 14, color: context.colors.onPrimary),
                        ),
                      ),
                    ]),
                  ),
                ),
                const SizedBox(height: 14),
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Flexible(child: Text(p?.displayName ?? 'Your profile', style: context.text.headlineLarge, textAlign: TextAlign.center)),
                  if (p?.isVerified ?? false) ...[
                    const SizedBox(width: 8),
                    Icon(Icons.verified_rounded, color: context.plaza.verified),
                  ],
                ]),
                const SizedBox(height: 4),
                Padding(padding: PSpace.page, child: Text(
                  [p?.department, if (p?.level != null) '${p!.level} Level'].whereType<String>().join(' · ').ifEmpty('Plaza member'),
                  textAlign: TextAlign.center,
                  style: context.text.bodyMedium?.copyWith(color: context.plaza.muted),
                )),
                const SizedBox(height: 14),
                const _VerificationBanner(),
                const PostCheckBanner(),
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
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                  child: StatusTile(
                    icon: Icons.storefront_rounded,
                    title: 'Plaza + your WhatsApp',
                    sub: 'Your shop link, WhatsApp button and Status pictures',
                    onTap: () => context.push('/my-shop'),
                  ),
                ),
                const LeavingCard(),
                if (ref.watch(wantedReadyProvider))
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                    child: StatusTile(
                      icon: Icons.campaign_outlined,
                      title: 'Looking for something?',
                      sub: 'What you asked for, and your alerts',
                      onTap: () => context.push('/wanted/mine'),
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
                        child: EmptyState(
                          icon: Icons.add_home_outlined,
                          title: 'No listings yet',
                          message: 'Tap + to list a lodge or sell an item.',
                        ),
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

Future<void> changeAvatar(BuildContext context, WidgetRef ref) async {
  final messenger = ScaffoldMessenger.of(context);
  void say(String s) => messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(s)));
  try {
    final f = (await pickPhotos(context, room: 1)).firstOrNull;
    if (f == null) return;
    say('Updating photo…');
    await ref.read(repoProvider).uploadAvatar(await preparePhoto(f, maxSide: 800));
    if (context.mounted) ref.invalidate(myProfileProvider);
    say('Profile photo updated');
  } on PhotoProblem catch (e) {
    say(e.message);
  } catch (_) {
    say("Couldn't update your photo. Check your connection and try again.");
  }
}

class _VerificationBanner extends ConsumerWidget {
  const _VerificationBanner();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(verificationStateProvider);
    final (label, tone, icon) = switch (s) {
      VerificationState.verified => ('Verified member', BadgeTone.verified, Icons.verified_rounded),
      VerificationState.pending => ('Verification in review', BadgeTone.accent, Icons.hourglass_top_rounded),
      VerificationState.rejected => ('Verification needs attention · Fix', BadgeTone.neutral, Icons.error_outline_rounded),
      VerificationState.unverified => ('Get verified', BadgeTone.accent, Icons.badge_outlined),
    };
    return InkWell(
      borderRadius: PRadius.all(PRadius.sm),
      onTap: () => context.push('/verification'),
      child: Tag(label, tone: tone, icon: icon),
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
              value == null ? Text('–', style: context.text.headlineMedium) : CountUp(value!, style: context.text.headlineMedium),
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
      if (mounted) leavePage(context, '/profile');
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Couldn't save changes")));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: PlazaBar(title: const Text('Edit profile'), actions: [
          TextButton(onPressed: _busy ? null : _save, child: const Text('Save')),
          const SizedBox(width: 8),
        ]),
        body: ListView(padding: const EdgeInsets.all(20), children: [
          Center(
            child: Consumer(builder: (context, ref, _) {
              final p = ref.watch(myProfileProvider).value;
              return Column(children: [
                Avatar(url: p?.avatarUrl, initials: p?.initials ?? '·', size: 88),
                TextButton(onPressed: () => changeAvatar(context, ref), child: const Text('Change photo')),
              ]);
            }),
          ),
          const SizedBox(height: 12),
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
      appBar: PlazaBar(title: const Text('Settings')),
      body: ListView(children: [
        group('APPEARANCE', [
          Padding(
            padding: const EdgeInsets.all(12),
            child: SegmentedButton<ThemeModeSetting>(
              segments: const [
                ButtonSegment(value: ThemeModeSetting.system, label: Text('System', softWrap: false, overflow: TextOverflow.fade), icon: Icon(Icons.brightness_auto_outlined)),
                ButtonSegment(value: ThemeModeSetting.light, label: Text('Light', softWrap: false, overflow: TextOverflow.fade), icon: Icon(Icons.light_mode_outlined)),
                ButtonSegment(value: ThemeModeSetting.dark, label: Text('Dark', softWrap: false, overflow: TextOverflow.fade), icon: Icon(Icons.dark_mode_outlined)),
              ],
              selected: {mode},
              onSelectionChanged: (s) => ref.read(themeModeProvider.notifier).set(s.first),
            ),
          ),
        ]),
        group('ACCOUNT', [
          ListTile(leading: const Icon(Icons.person_outline), title: const Text('Edit profile'), trailing: const Icon(Icons.chevron_right), onTap: () => context.push('/profile/edit')),
          if (ref.watch(myProfileProvider).value case final me?)
            ListTile(
              leading: const Icon(Icons.location_on_outlined),
              title: const Text('My campus'),
              subtitle: Text('${campusOf(ref, me.campusId).name}. Your new posts show here.'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () async {
                final c = await pickCampus(context, selected: campusOf(ref, me.campusId), title: 'Which campus are you at or near?');
                if (c == null || c.id == me.campusId) return;
                try {
                  await saveMyCampus(ref, c);
                  ref.invalidate(myProfileProvider);
                } catch (_) {
                  if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Couldn't change your campus. Try again.")));
                }
              },
            ),
          ListTile(leading: const Icon(Icons.verified_user_outlined), title: const Text('Verification'), trailing: const Icon(Icons.chevron_right), onTap: () => context.push('/verification')),
          ListTile(leading: const Icon(Icons.favorite_border), title: const Text('Saved'), trailing: const Icon(Icons.chevron_right), onTap: () => context.push('/saved')),
          ListTile(leading: const Icon(Icons.notifications_none_rounded), title: const Text('Notifications'), trailing: const Icon(Icons.chevron_right), onTap: () => context.push('/notifications')),
          if (PushService.supported)
            SwitchListTile(
              secondary: const Icon(Icons.phone_iphone_rounded),
              title: const Text('Push notifications'),
              subtitle: Text(switch (ref.watch(pushStatusProvider).value) {
                AuthorizationStatus.authorized || AuthorizationStatus.provisional => 'On for this device',
                AuthorizationStatus.notDetermined || null => 'Get alerts when the app is closed',
                _ => 'Your phone is blocking them. Allow notifications for Plaza in your phone settings.',
              }),
              value: switch (ref.watch(pushStatusProvider).value) {
                AuthorizationStatus.authorized || AuthorizationStatus.provisional => true,
                _ => false,
              },
              onChanged: (v) async {
                if (v) {
                  await turnOnAlerts(context, ref);
                } else {
                  await ref.read(pushServiceProvider).unregister();
                }
                if (context.mounted) ref.invalidate(pushStatusProvider);
              },
            ),
          SwitchListTile(
            secondary: const Icon(Icons.campaign_outlined),
            title: const Text('In-app alerts'),
            subtitle: const Text('Messages, roommate requests, verification'),
            value: ref.watch(myProfileProvider).value?.notificationsEnabled ?? true,
            onChanged: (v) async {
              await ref.read(notificationRepoProvider).setEnabled(v);
              ref.invalidate(myProfileProvider);
            },
          ),
        ]),
        group('PRIVACY', [
          ListTile(leading: const Icon(Icons.block_rounded), title: const Text('Blocked people'), trailing: const Icon(Icons.chevron_right), onTap: () => context.push('/settings/blocked')),
          ListTile(leading: const Icon(Icons.delete_outline_rounded), title: const Text('Delete account'), trailing: const Icon(Icons.chevron_right), onTap: () => context.push('/settings/delete')),
        ]),
        group('ABOUT', [
          const ListTile(leading: Icon(Icons.info_outline), title: Text('Plaza'), subtitle: Text('BT-LINKS CYBER VENTURES · BN 8626419')),
        ]),
        Padding(
          padding: const EdgeInsets.all(20),
          child: OutlinedButton(
            style: OutlinedButton.styleFrom(foregroundColor: context.colors.error),
            onPressed: () async {
              await ref.read(pushServiceProvider).unregister();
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
