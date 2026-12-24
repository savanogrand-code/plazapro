import 'dart:async';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/campus.dart';
import '../../core/data/models/models.dart' show isBoosted;
import '../../core/data/repositories/plaza_repository.dart';
import '../../core/photos/photo_field.dart';
import '../../core/photos/photos.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestList;
import '../../core/feed.dart';
import '../../core/providers.dart';
import '../../core/tapped.dart';
import '../../core/theme/theme.dart';
import '../../core/theme/tokens.dart';
import '../../core/utils/contact.dart';
import '../../core/utils/format.dart';
import '../../core/utils/share.dart';
import '../../core/widgets/report.dart';
import '../../core/widgets/ui.dart';
import '../create/post_form.dart';
import '../create/post_signs.dart';
import '../create/post_style.dart';
import '../payments/boost.dart';
import '../payments/checkout_sheet.dart';

const serviceCategories = {
  null: 'All',
  'barbering': 'Barbing', 'braiding': 'Hair', 'makeup': 'Makeup', 'tailoring': 'Tailoring', 'phoneRepairs': 'Repairs', //
  'graphicDesign': 'Design', 'photography': 'Photos', 'baking': 'Cakes', 'tutoring': 'Tutoring',
};
const _icons = {
  'barbering': Icons.content_cut_rounded, 'braiding': Icons.face_3_rounded, 'makeup': Icons.brush_rounded, 'tailoring': Icons.checkroom_rounded, 'phoneRepairs': Icons.build_rounded, //
  'graphicDesign': Icons.palette_rounded, 'photography': Icons.photo_camera_rounded, 'baking': Icons.cake_rounded, 'tutoring': Icons.school_rounded,
};
const deliveryTypes = {'hostel_visit': 'I come to you', 'walk_in': 'Come to my shop', 'remote': 'Online'};

typedef ServicePackage = ({String title, int price, String about});

class Service {
  Service.fromJson(Map<String, dynamic> j)
      : id = j['id'] as String,
        ownerId = j['provider_id'] as String,
        ownerName = j['provider_name'] as String? ?? 'Plaza member',
        ownerAvatar = j['provider_avatar'] as String?,
        verified = j['is_provider_verified'] == true,
        boosted = isBoosted(j),
        title = j['title'] as String? ?? 'Service',
        about = j['description'] as String? ?? '',
        category = j['category'] as String? ?? '',
        price = (j['starting_price'] as num?)?.toInt() ?? 0,
        place = j['location'] as String? ?? '',
        delivery = j['delivery_type'] as String? ?? '',
        phone = j['phone'] as String?,
        whatsapp = j['whatsapp'] as String?,
        status = j['status'] as String? ?? 'active',
        // The old app put the same stock picture on every service
        photos = [for (final p in j['portfolio_photos'] as List? ?? const []) if (p is String && !p.contains('unsplash.com')) p],
        packages = [
          for (final p in j['packages'] as List? ?? const [])
            if (p is Map && '${p['title'] ?? ''}'.trim().isNotEmpty) (title: '${p['title']}', price: (p['price'] as num?)?.toInt() ?? 0, about: '${p['description'] ?? ''}'),
        ];

  final String id, ownerId, ownerName, title, about, category, place, delivery, status;
  final String? ownerAvatar, phone, whatsapp;
  final bool verified, boosted;
  final int price;
  final List<String> photos;
  final List<ServicePackage> packages;

  String get kind => serviceCategories[category] ?? titleCase(category);
}

typedef ServiceQuery = ({String? category, String text});

final servicesProvider = AsyncNotifierProvider.autoDispose.family<FeedNotifier<Service>, Feed<Service>, ServiceQuery>((q) => FeedNotifier((ref) {
      final campus = ref.watch(campusProvider.select((c) => c.id));
      final db = ref.watch(supabaseProvider);
      final search = q.text.trim().isNotEmpty;
      return (name: search ? null : 'services.$campus.${q.category ?? 'all'}', rows: (from) {
        var find = search
            ? db.rpc<PostgrestList>('service_search', params: {'p_campus': campus, 'p_words': q.text}, get: true)
            : db.from('campus_services').select().eq('campus_id', campus).eq('status', 'active');
        if (q.category != null) find = find.eq('category', q.category!);
        return search ? find.range(from, from + feedPage - 1) : find.order('boosted_at', ascending: false).order('created_at', ascending: false).order('id').range(from, from + feedPage - 1);
      });
    }, read: Service.fromJson, id: (s) => s.id, owner: (s) => s.ownerId));

final serviceByIdProvider = FutureProvider.autoDispose.family<Service?, String>((ref, id) async {
  final r = await ref.watch(supabaseProvider).from('campus_services').select().eq('id', id).maybeSingle();
  return r == null ? null : Service.fromJson(r);
});

final myServicesProvider = FutureProvider.autoDispose<List<Service>>((ref) async {
  final me = ref.watch(currentUserIdProvider);
  if (me == null) return const [];
  final rows = await ref.watch(supabaseProvider).from('campus_services').select().eq('provider_id', me).neq('status', 'archived').order('created_at', ascending: false);
  return rows.map(Service.fromJson).toList();
});

void _refresh(WidgetRef ref) {
  ref
    ..invalidate(servicesProvider)
    ..invalidate(serviceByIdProvider)
    ..invalidate(myServicesProvider);
}

Future<bool> payForService(BuildContext context, String id, String title, int fee) async =>
    (await showCheckout(context, title: 'Post your service', subtitle: title, amount: fee, purpose: 'posting_fee', metadata: {'section': 'services', 'post_id': id}))?.ok ?? false;

String _statusText(String s) => switch (s) {
      'active' => 'Live',
      'awaiting_payment' => 'Not paid yet',
      'pending_approval' => 'Being checked',
      'paused' => 'Paused',
      'rejected' => 'Not approved',
      _ => 'Taken down',
    };

class ServicesScreen extends ConsumerStatefulWidget {
  const ServicesScreen({super.key});
  @override
  ConsumerState<ServicesScreen> createState() => _ServicesState();
}

class _ServicesState extends ConsumerState<ServicesScreen> {
  String? _category;
  String _text = '';
  Timer? _wait;

  @override
  void dispose() {
    _wait?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final q = (category: _category, text: _text);
    final feed = ref.watch(servicesProvider(q));
    final mine = ref.watch(myServicesProvider).value ?? const [];
    return Scaffold(
      appBar: AppBar(title: Text('Services', style: context.text.headlineMedium)),
      floatingActionButton: FloatingActionButton.extended(
        shape: const StadiumBorder(),
        onPressed: () => context.push('/services/new'),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Offer a service'),
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(myServicesProvider);
          final _ = await ref.refresh(servicesProvider(q).future);
        },
        child: MoreOnScroll(onMore: () => ref.read(servicesProvider(q).notifier).more(), child: CustomScrollView(slivers: [
          SliverToBoxAdapter(
            child: SearchField(
              hint: 'Search barbers, repairs, cakes…',
              onChanged: (v) {
                _wait?.cancel();
                _wait = Timer(const Duration(milliseconds: 350), () => setState(() => _text = v));
              },
            ),
          ),
          const SliverToBoxAdapter(child: SizedBox(height: 12)),
          SliverToBoxAdapter(child: PillRow(options: serviceCategories, selected: _category, onSelect: (v) => setState(() => _category = v))),
          if (mine.isNotEmpty) ...[
            const SliverToBoxAdapter(child: SectionHeader('Yours')),
            SliverPadding(
              padding: PSpace.page,
              sliver: SliverList.list(children: [
                for (final s in mine)
                  Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      onTap: () => openPost(context, '/services/${s.id}', s.id, s),
                      title: Text(s.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                      subtitle: Text(_statusText(s.status)),
                      trailing: const Icon(Icons.chevron_right_rounded),
                    ),
                  ),
              ]),
            ),
          ],
          const SliverToBoxAdapter(child: SizedBox(height: 16)),
          ...feed.when(
            loading: () => [
              SliverPadding(
                padding: PSpace.page,
                sliver: SliverList.separated(itemCount: 5, separatorBuilder: (_, _) => const SizedBox(height: 12), itemBuilder: (_, _) => const Skeleton(height: 108, radius: PRadius.lg)),
              ),
            ],
            error: (_, _) => [SliverFillRemaining(hasScrollBody: false, child: ErrorState(onRetry: () => ref.invalidate(servicesProvider(q))))],
            data: (f) => f.items.isEmpty && !f.more
                ? [
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: EmptyState(
                        icon: Icons.handyman_outlined,
                        title: _text.isEmpty && _category == null ? 'No services yet' : 'Nothing found',
                        message: _text.isEmpty && _category == null ? 'Good at something? Put it on Plaza.' : 'Try another word or category.',
                      ),
                    ),
                  ]
                : [
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
                      sliver: SliverList.separated(itemCount: f.items.length, separatorBuilder: (_, _) => const SizedBox(height: 12), itemBuilder: (_, i) => _ServiceRow(f.items[i])),
                    ),
                    FeedEnd(f, onRetry: () => ref.read(servicesProvider(q).notifier).more(again: true)),
                  ],
          ),
        ])),
      ),
    );
  }
}

class _ServiceRow extends StatelessWidget {
  const _ServiceRow(this.s);
  final Service s;
  @override
  Widget build(BuildContext context) => Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => openPost(context, '/services/${s.id}', s.id, s),
          child: Row(children: [
            SizedBox(width: 104, height: 116, child: NetImage(s.photos.firstOrNull, icon: _icons[s.category] ?? Icons.handyman_rounded)),
            const SizedBox(width: 14),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(s.title, style: context.text.titleMedium, maxLines: 2, overflow: TextOverflow.ellipsis),
                  const SizedBox(height: 4),
                  Text('From ${naira(s.price)}', style: context.text.titleSmall?.copyWith(color: context.plaza.accentText)),
                  const SizedBox(height: 4),
                  Row(children: [
                    if (s.boosted) const Padding(padding: EdgeInsets.only(right: 6), child: Tag('Featured', tone: BadgeTone.accent)),
                    Flexible(child: Text(s.ownerName, style: context.text.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis)),
                    if (s.verified) Padding(padding: const EdgeInsets.only(left: 4), child: Icon(Icons.verified_rounded, size: 14, color: context.plaza.verified)),
                  ]),
                ]),
              ),
            ),
            const SizedBox(width: 12),
          ]),
        ),
      );
}

class ServiceScreen extends ConsumerWidget {
  const ServiceScreen({super.key, required this.id});
  final String id;

  Future<void> _set(BuildContext context, WidgetRef ref, String status, String said) async {
    final say = ScaffoldMessenger.of(context);
    try {
      await ref.read(supabaseProvider).from('campus_services').update({'status': status}).eq('id', id);
      say.showSnackBar(SnackBar(content: Text(said)));
      if (status == 'archived' && context.mounted) context.pop();
    } catch (e) {
      say.showSnackBar(SnackBar(content: Text(postProblem(e))));
    }
    if (context.mounted) _refresh(ref);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) => ref.watch(serviceByIdProvider(id)).orTapped(id).when(
        loading: () => Scaffold(appBar: AppBar(), body: const Center(child: CircularProgressIndicator())),
        error: (_, _) => Scaffold(appBar: AppBar(), body: ErrorState(onRetry: () => ref.invalidate(serviceByIdProvider(id)))),
        data: (s) => s == null
            ? Scaffold(appBar: AppBar(), body: const EmptyState(icon: Icons.search_off_rounded, title: 'Service not found', message: 'It may have been removed.'))
            : _page(context, ref, s),
      );

  Widget _page(BuildContext context, WidgetRef ref, Service s) {
    final me = ref.watch(currentUserIdProvider), mine = me == s.ownerId;
    final fee = ref.watch(sectionsProvider).value?['services']?.fee ?? 0;
    final chat = intlNumber(s.whatsapp) ?? intlNumber(s.phone), call = intlNumber(s.phone) ?? intlNumber(s.whatsapp);
    final hello = 'Hello, I saw "${s.title}" on Plaza.';

    final Widget? bar;
    if (mine) {
      bar = switch (s.status) {
        'awaiting_payment' => FilledButton(
            onPressed: fee == 0
                ? null
                : () async {
                    if (await payForService(context, s.id, s.title, fee) && context.mounted) _refresh(ref);
                  },
            child: Text(fee == 0 ? 'Not live yet' : 'Pay ${naira(fee)} to post it'),
          ),
        'active' => Row(children: [
            Expanded(child: OutlinedButton(onPressed: () => _set(context, ref, 'paused', 'Paused. People can\'t see it for now.'), child: const Text('Pause it'))),
            if (BoostButton.available) ...[
              const SizedBox(width: 12),
              Expanded(child: BoostButton(section: 'services', id: s.id, title: s.title, boosted: s.boosted, filled: true, onBoosted: () => _refresh(ref))),
            ],
          ]),
        'paused' => FilledButton(onPressed: () => _set(context, ref, 'active', "It's live again."), child: const Text('Put it back up')),
        _ => OutlinedButton(onPressed: null, child: Text(_statusText(s.status))),
      };
    } else if (chat == null) {
      bar = null;
    } else {
      bar = Row(children: [
        Expanded(child: FilledButton.icon(onPressed: () => openWhatsApp(context, chat, hello), icon: const Icon(Icons.chat_rounded), label: const Text('WhatsApp'))),
        const SizedBox(width: 12),
        Expanded(child: OutlinedButton.icon(onPressed: () => callNumber(context, call!), icon: const Icon(Icons.call_rounded), label: const Text('Call'))),
      ]);
    }

    return Scaffold(
      appBar: AppBar(actions: [
        Builder(
          builder: (c) => IconButton(tooltip: 'Share', icon: const Icon(Icons.ios_share_rounded), onPressed: () => sharePlaza(c, path: '/services/${s.id}', text: '${s.title} · from ${naira(s.price)} on Plaza')),
        ),
        ReportButton(kind: 'services', id: s.id, ownerId: s.ownerId),
        if (mine)
          PopupMenuButton<String>(
            tooltip: 'Manage',
            onSelected: (v) async {
              if (v == 'edit') return unawaited(context.push('/services/${s.id}/edit'));
              final yes = await showDialog<bool>(
                context: context,
                builder: (c) => AlertDialog(
                  title: const Text('Take this down?'),
                  content: const Text("People won't see it any more."),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(c), child: const Text('Keep it')),
                    FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Take it down')),
                  ],
                ),
              );
              if (yes == true && context.mounted) await _set(context, ref, 'archived', 'Taken down');
            },
            itemBuilder: (_) => const [PopupMenuItem(value: 'edit', child: Text('Edit')), PopupMenuItem(value: 'down', child: Text('Take down'))],
          ),
      ]),
      bottomNavigationBar: bar == null ? null : SafeArea(child: Padding(padding: const EdgeInsets.fromLTRB(20, 8, 20, 12), child: bar)),
      body: ListView(padding: const EdgeInsets.only(bottom: 32), children: [
        if (s.photos.isNotEmpty)
          SizedBox(
            height: 250,
            child: PageView(children: [
              for (final (i, p) in s.photos.indexed)
                Semantics(button: true, label: 'Photo ${i + 1} of ${s.photos.length}', child: GestureDetector(onTap: () => openPhotos(context, s.photos, i), child: NetImage(p))),
            ]),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Wrap(spacing: 6, runSpacing: 6, children: [Tag(s.kind, icon: _icons[s.category]), if (deliveryTypes[s.delivery] case final d?) Tag(d, tone: BadgeTone.accent)]),
            const SizedBox(height: 10),
            Text(s.title, style: context.text.displaySmall),
            const SizedBox(height: 4),
            Text('From ${naira(s.price)}', style: context.text.titleLarge?.copyWith(color: context.plaza.accentText)),
            if (s.place.isNotEmpty) ...[
              const SizedBox(height: 10),
              Row(children: [Icon(Icons.place_outlined, size: 18, color: context.plaza.muted), const SizedBox(width: 6), Expanded(child: Text(s.place, style: context.text.bodyMedium))]),
            ],
            if (s.about.isNotEmpty) ...[const SizedBox(height: 18), Text(s.about, style: context.text.bodyLarge)],
            if (s.packages.isNotEmpty) ...[
              const SizedBox(height: 24),
              Text('Prices', style: context.text.headlineSmall),
              const SizedBox(height: 8),
              for (final p in s.packages)
                Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    title: Text(p.title, style: context.text.titleMedium),
                    subtitle: p.about.isEmpty ? null : Text(p.about),
                    trailing: Text(naira(p.price), style: context.text.titleMedium),
                    onTap: mine || chat == null ? null : () => openWhatsApp(context, chat, '$hello I want: ${p.title} (${naira(p.price)}).'),
                  ),
                ),
            ],
            const SizedBox(height: 16),
            Card(
              child: ListTile(
                onTap: () => context.push('/people/${s.ownerId}'),
                leading: Avatar(url: s.ownerAvatar, initials: s.ownerName.isEmpty ? '·' : s.ownerName[0].toUpperCase()),
                title: Row(children: [
                  Flexible(child: Text(s.ownerName, style: context.text.titleMedium, overflow: TextOverflow.ellipsis)),
                  if (s.verified) Padding(padding: const EdgeInsets.only(left: 4), child: Icon(Icons.verified_rounded, size: 16, color: context.plaza.verified)),
                ]),
                trailing: const Icon(Icons.chevron_right_rounded),
              ),
            ),
            const SizedBox(height: 14),
            Text('Agree on the price first. Pay when the work is done.', style: context.text.bodySmall),
          ]),
        ),
      ]),
    );
  }
}

/// Opens the form for a service that is already up.
class EditServiceScreen extends ConsumerWidget {
  const EditServiceScreen({super.key, required this.id});
  final String id;
  @override
  Widget build(BuildContext context, WidgetRef ref) => ref.watch(serviceByIdProvider(id)).when(
        loading: () => const Scaffold(body: Center(child: CircularProgressIndicator())),
        error: (_, _) => Scaffold(appBar: AppBar(), body: ErrorState(onRetry: () => ref.invalidate(serviceByIdProvider(id)))),
        data: (s) => s == null || s.ownerId != ref.watch(currentUserIdProvider)
            ? Scaffold(appBar: AppBar(), body: const EmptyState(icon: Icons.lock_outline_rounded, title: "You can't edit this post"))
            : ServiceForm(service: s),
      );
}

class ServiceForm extends ConsumerStatefulWidget {
  const ServiceForm({super.key, this.service});
  final Service? service;
  @override
  ConsumerState<ServiceForm> createState() => _ServiceFormState();
}

class _Package {
  _Package([ServicePackage? p]) : title = TextEditingController(text: p?.title), price = TextEditingController(text: p == null ? '' : groupThousands('${p.price}')), about = p?.about ?? '';
  final TextEditingController title, price;
  final String about;
}

class _ServiceFormState extends ConsumerState<ServiceForm> {
  final _form = GlobalKey<FormState>();
  late final _s = widget.service;
  late final _title = TextEditingController(text: _s?.title);
  late final _price = TextEditingController(text: _s == null ? '' : groupThousands('${_s.price}'));
  late final _place = TextEditingController(text: _s?.place);
  late final _about = TextEditingController(text: _s?.about);
  late final _phone = TextEditingController(text: intlNumber(_s?.whatsapp) == null ? null : '+${intlNumber(_s?.whatsapp)}');
  late final _photos = PhotoSet(max: 6, saved: _s?.photos ?? const []);
  late final _packages = [for (final p in _s?.packages ?? const <ServicePackage>[]) _Package(p)];
  late String _category = _s?.category ?? 'barbering';
  late String _delivery = deliveryTypes.containsKey(_s?.delivery) ? _s!.delivery : 'hostel_visit';
  bool _busy = false, _tried = false;

  String get _all => [_title, _price, _place, _about, _phone, for (final p in _packages) ...[p.title, p.price]].map((c) => c.text).join('|') + _category + _delivery + _photos.items.length.toString();
  late final String _start;

  @override
  void initState() {
    super.initState();
    _start = _all;
    if (_s == null) {
      // Their own number is the likely one, and they can change it
      ref.read(myProfileProvider.future).then((p) {
        final n = intlNumber(p?.phoneNumber);
        if (mounted && n != null && _phone.text.isEmpty) _phone.text = '+$n';
      }, onError: (_) {});
    }
  }

  @override
  void dispose() {
    for (final c in [_title, _price, _place, _about, _phone, for (final p in _packages) ...[p.title, p.price]]) {
      c.dispose();
    }
    _photos.dispose();
    super.dispose();
  }

  void _say(String s) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(s)));

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    setState(() => _tried = true);
    if (!checkForm(_form)) return _say('Check the fields marked in red');
    setState(() => _busy = true);
    try {
      final fee = _s != null ? 0 : (await ref.read(sectionsProvider.future))['services']?.fee ?? 0;
      final me = await ref.read(myProfileProvider.future);
      if (me == null) throw StateError('no profile');
      final repo = ref.read(repoProvider);
      final photos = await _photos.upload((b) => repo.uploadPhoto(b, folder: PhotoFolder.services));
      final number = intlNumber(_phone.text)!, price = nairaValue(_price.text);
      final data = {
        'title': _title.text.trim(),
        'description': _about.text.trim(),
        'category': _category,
        'starting_price': price,
        'packages': [
          for (final p in _packages)
            if (p.title.text.trim().isNotEmpty) {'title': p.title.text.trim(), 'price': nairaValue(p.price.text), 'description': p.about},
        ],
        'location': _place.text.trim(),
        'delivery_type': _delivery,
        'portfolio_photos': photos,
        'phone': number,
        'whatsapp': number,
      };
      final db = ref.read(supabaseProvider).from('campus_services');
      if (_s != null) {
        await db.update(data).eq('id', _s.id);
        _refresh(ref);
        if (mounted) {
          Navigator.of(context).pop();
          _say('Saved');
        }
        return;
      }
      final made = await db
          .insert({
            ...data,
            'provider_id': me.id,
            'provider_name': me.displayName,
            'provider_avatar': me.avatarUrl,
            'faculty': me.faculty,
            'department': me.department,
            'campus_id': me.campusId ?? ref.read(campusProvider).id,
            'status': fee > 0 ? 'awaiting_payment' : 'active',
          })
          .select('id,status')
          .single();
      final id = made['id'] as String, unpaid = made['status'] == 'awaiting_payment';
      if (!mounted) return;
      final paid = unpaid && await payForService(context, id, _title.text.trim(), fee);
      if (!mounted) return;
      _refresh(ref);
      context.pushReplacement('/services/$id');
      _say(unpaid && !paid
          ? "Saved, but not live. Pay for it on its page."
          : unpaid
              ? "Paid. We'll tell you as soon as it's live."
              : made['status'] == 'active'
                  ? "It's live. People can see it now."
                  : 'Sent. Our team will check it before it goes live.');
    } catch (e) {
      if (mounted) _say(postProblem(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final fee = ref.watch(sectionsProvider).value?['services']?.fee ?? 0;
    return LeaveGuard(
      busy: _busy,
      editing: _s != null,
      changed: () => _all != _start,
      child: PostScaffold(
        kind: PostKind.service,
        title: _s == null ? 'Offer a service' : 'Edit your service',
        onClose: () => context.canPop() ? Navigator.maybePop(context) : context.go('/'),
        sign: ListenableBuilder(
          listenable: Listenable.merge([_photos, _title, _price, _place]),
          builder: (_, _) => ServiceCard(photo: coverOf(_photos), title: _title.text, price: _price.text, where: _place.text),
        ),
        bar: PublishBar(label: _s == null ? 'Post it' : 'Save changes', photos: _photos, busy: _busy, onPressed: _submit),
        form: Form(
          key: _form,
          autovalidateMode: _tried ? AutovalidateMode.onUserInteraction : AutovalidateMode.disabled,
          child: AbsorbPointer(
            absorbing: _busy,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (_s == null && fee > 0)
                Padding(padding: const EdgeInsets.only(bottom: 16), child: Text('Posting costs ${naira(fee)}. You pay at the end, then it goes up.', style: context.text.titleSmall)),
              PostSection('Your work', sub: 'Photos of what you have done get the most customers.', children: [PhotoField(photos: _photos, enabled: !_busy)]),
              PostSection('What you do', children: [
                TextFormField(
                  controller: _title,
                  maxLength: 80,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(labelText: 'Title', hintText: 'Clean fades and beard trims'),
                  validator: (v) => (v ?? '').trim().length < 3 ? 'Say what you do' : null,
                ),
                Choices(label: 'Type', options: {for (final e in serviceCategories.entries) ?e.key: e.value}, icons: _icons, isOn: (k) => k == _category, onPick: (k) => setState(() => _category = k)),
                TextFormField(
                  controller: _about,
                  minLines: 3,
                  maxLines: 8,
                  maxLength: 2000,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(labelText: 'More about it (optional)', alignLabelWithHint: true),
                ),
              ]),
              PostSection('Price', children: [
                TextFormField(
                  controller: _price,
                  keyboardType: TextInputType.number,
                  inputFormatters: [NairaFormatter()],
                  decoration: const InputDecoration(labelText: 'Starts from', prefixText: '₦ '),
                  validator: (v) => nairaValue(v ?? '') > 0 ? null : 'Enter a price',
                ),
                for (final (i, p) in _packages.indexed)
                  Row(key: ObjectKey(p), crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Expanded(
                      flex: 3,
                      child: TextFormField(
                        controller: p.title,
                        inputFormatters: [LengthLimitingTextInputFormatter(60)],
                        decoration: InputDecoration(labelText: 'Item ${i + 1}', hintText: 'Low cut'),
                        validator: (v) => (v ?? '').trim().isEmpty ? 'Name it' : null,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 2,
                      child: TextFormField(
                        controller: p.price,
                        keyboardType: TextInputType.number,
                        inputFormatters: [NairaFormatter()],
                        decoration: const InputDecoration(labelText: 'Price', prefixText: '₦ '),
                        validator: (v) => nairaValue(v ?? '') > 0 ? null : 'Price?',
                      ),
                    ),
                    IconButton(tooltip: 'Remove item ${i + 1}', onPressed: () => setState(() => _packages.removeAt(i)), icon: const Icon(Icons.close_rounded)),
                  ]),
                if (_packages.length < 10)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(onPressed: () => setState(() => _packages.add(_Package())), icon: const Icon(Icons.add_rounded), label: const Text('Add to a price list')),
                  ),
              ]),
              PostSection('Where and how', children: [
                Choices(options: deliveryTypes, isOn: (k) => k == _delivery, onPick: (k) => setState(() => _delivery = k)),
                TextFormField(
                  controller: _place,
                  maxLength: 80,
                  decoration: const InputDecoration(labelText: 'Area', hintText: 'Behind the main gate'),
                  validator: (v) => (v ?? '').trim().isEmpty ? 'Where are you?' : null,
                ),
                TextFormField(
                  controller: _phone,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(labelText: 'WhatsApp number', helperText: 'Everyone who sees your service sees this number.', helperMaxLines: 3),
                  validator: checkPhone,
                ),
              ]),
            ]),
          ),
        ),
      ),
    );
  }
}
