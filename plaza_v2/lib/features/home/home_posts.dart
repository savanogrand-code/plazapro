import 'package:intl/intl.dart';
import '../../core/data/models/models.dart';
import '../../core/data/models/social.dart';
import '../../core/utils/format.dart';
import '../../core/widgets/listing_card.dart' show priceLine;
import '../create/post_style.dart';
import '../food/food_data.dart';
import '../services/service_data.dart';

/// Any post, the way Home shows it.
class HomePost {
  const HomePost({
    required this.kind, required this.id, required this.path, required this.title, required this.price, required this.about, //
    required this.source, this.photo, this.boosted = false, this.verified = false, this.day,
  });

  HomePost.listing(Listing l)
      : this(
          kind: l.kind == ListingKind.housing ? PostKind.place : PostKind.item,
          id: l.id, path: '/${l.kind == ListingKind.housing ? 'housing' : 'market'}/${l.id}', title: l.title, price: priceLine(l), //
          about: l.place ?? '', photo: l.cover, boosted: l.isFeatured, verified: l.isVerified, source: l,
        );
  HomePost.event(CampusEvent e)
      : this(
          kind: PostKind.event, id: e.id, path: '/events/${e.id}', title: e.title, //
          price: e.soldOut ? 'Full' : e.isFree ? 'Free' : 'From ${naira(e.regularPrice)}',
          about: [DateFormat('EEE d MMM').format(e.eventDate.toLocal()), if ((e.timeString ?? '').isNotEmpty) e.timeString!, e.venue].join(' · '),
          photo: e.bannerUrl, boosted: e.boosted, verified: e.organizerVerified, day: e.eventDate.toLocal(), source: e,
        );
  HomePost.roommate(RoommatePost p)
      : this(
          kind: PostKind.roommate, id: p.id, path: '/roommates/${p.id}', title: p.hasRoom ? 'Room to share' : 'Roommate needed', //
          price: p.budgetMax > 0 ? 'Up to ${naira(p.budgetMax)}' : 'Ask me',
          about: [if ((p.preferredLocation ?? '').isNotEmpty) p.preferredLocation!, if ((p.department ?? '').isNotEmpty) p.department!].join(' · '),
          photo: p.photos.firstOrNull, boosted: p.boosted, verified: p.isVerified, source: p,
        );
  HomePost.service(Service s)
      : this(
          kind: PostKind.service, id: s.id, path: '/services/${s.id}', title: s.title, price: s.price > 0 ? 'From ${naira(s.price)}' : 'Ask for a price', //
          about: [s.kind, if (s.place.isNotEmpty) s.place].join(' · '), photo: s.photos.firstOrNull, boosted: s.boosted, verified: s.verified, source: s,
        );
  HomePost.kitchen(Kitchen k)
      : this(
          kind: PostKind.food, id: k.id, path: '/food/${k.id}', title: k.name, price: k.open ? 'Open now' : 'Closed', //
          about: [if (k.food.isNotEmpty) k.food, if (k.place.isNotEmpty) k.place].join(' · '), photo: k.photo, boosted: k.boosted, source: k,
        );

  final PostKind kind;
  final String id, path, title, price, about;
  final String? photo;
  final bool boosted, verified;
  final DateTime? day;

  /// The post itself, so its page opens at once.
  final Object source;

  bool get hasPhoto => (photo ?? '').isNotEmpty;
}

const stageMost = 10, stageLeast = 5;

/// What stands on the stage at the top of Home. Boosted posts of every kind come first and take turns at the very front:
/// each hour the next one leads. Only when there are few of those do others fill up: coming events, then new posts with a photo.
List<HomePost> stage(List<List<HomePost>> kinds, DateTime now) {
  // One of each kind, then the second of each kind …, so no kind crowds out the others
  List<HomePost> mix(Iterable<Iterable<HomePost>> from) {
    final rows = [for (final f in from) f.toList()];
    return [for (var i = 0; rows.any((r) => i < r.length); i++) for (final r in rows) if (i < r.length) r[i]];
  }

  final paid = mix(kinds.map((k) => k.where((p) => p.boosted)));
  final turn = paid.isEmpty ? 0 : now.millisecondsSinceEpoch ~/ Duration.millisecondsPerHour % paid.length;
  final up = [...paid.skip(turn), ...paid.take(turn)].take(stageMost).toList();
  if (up.length >= stageLeast) return up;
  final others = kinds.map((k) => k.where((p) => !p.boosted && p.hasPhoto));
  final events = [for (final k in others) ...k.where((p) => p.kind == PostKind.event).take(2)];
  return [...up, ...events, ...mix(others.map((k) => k.where((p) => p.kind != PostKind.event)))].take(stageLeast).toList();
}
