import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import '../../core/photos/photos.dart';
import '../../core/theme/tokens.dart';
import '../../core/widgets/ui.dart';
import 'post_style.dart';

/// The first photo on the form, for the sign. Null until there is one.
Widget? coverOf(PhotoSet set) {
  final p = set.items.firstOrNull;
  if (p?.bytes != null) return Image.memory(p!.bytes!, fit: BoxFit.cover, cacheWidth: 400, gaplessPlayback: true);
  return p?.url == null ? null : NetImage(p!.url);
}

const _paper = Color(0xFFFFFDF8);
const _faint = Color(0xFF766D62);
const _shadow = [BoxShadow(color: Color(0x33000000), offset: Offset(0, 3), blurRadius: 0)];
const _w = 330.0; // signs are drawn at this width, then scaled to the screen

Widget _photo(Widget? photo, IconData icon, PostKind k, double w, double h, {double radius = 8}) => ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: SizedBox(
        width: w,
        height: h,
        child: photo ?? ColoredBox(color: Color.alphaBlend(k.pop.withValues(alpha: .4), _paper), child: Icon(icon, size: math.min(w, h) * .42, color: k.deep)),
      ),
    );

Widget _words(String text, String empty, {double size = 15, int lines = 2, bool sign = false}) => Text(
      text.trim().isEmpty ? empty : text.trim(),
      maxLines: lines,
      overflow: TextOverflow.ellipsis,
      style: sign
          ? signFont(size, color: text.trim().isEmpty ? _faint : PColors.ink)
          : TextStyle(fontSize: size, height: 1.25, fontWeight: FontWeight.w600, color: text.trim().isEmpty ? _faint : PColors.ink),
    );

Widget _oneLine(Widget child) => SizedBox(width: double.infinity, child: FittedBox(alignment: Alignment.centerLeft, fit: BoxFit.scaleDown, child: child));

/// Signs repeat what's in the form, so screen readers skip them, and system text size doesn't break them.
class _Sign extends StatelessWidget {
  const _Sign({required this.child, this.tilt = 0});
  final Widget child;
  final double tilt; // degrees
  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: MediaQuery.withNoTextScaling(
          child: AnimatedRotation(turns: tilt / 360, duration: motion(context, 260), curve: Curves.easeOut, child: SizedBox(width: _w, child: child)),
        ),
      );
}

/// Items: a price tag on a string. It swings a little when the price changes.
class PriceTag extends StatelessWidget {
  const PriceTag({super.key, this.photo, this.title = '', this.price, this.note = '', this.bigNote});
  final Widget? photo;
  final String title, note;
  final String? bigNote;
  final String? price; // null leaves the price off

  @override
  Widget build(BuildContext context) => _Sign(
        tilt: (price ?? '').length.isEven ? -2 : 1.2,
        child: CustomPaint(
          painter: const _TagPainter(),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(52, 14, 14, 16),
            child: Row(children: [
              _photo(photo, Icons.sell_rounded, PostKind.item, 96, 108),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  _words(title, 'What are you selling?', size: 14.5),
                  const SizedBox(height: 6),
                  if (price != null) _oneLine(Text('₦${price!.isEmpty ? ' ?' : price}', style: signFont(33))),
                  if (bigNote != null) _oneLine(Text(bigNote!, style: signFont(33))),
                  if (note.isNotEmpty) Text(note, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: _faint)),
                ]),
              ),
            ]),
          ),
        ),
      );
}

class _TagPainter extends CustomPainter {
  const _TagPainter();
  @override
  void paint(Canvas canvas, Size s) {
    final hole = Offset(27, s.height / 2);
    final tag = Path.combine(
      PathOperation.difference,
      Path()
        ..moveTo(36, 0)
        ..lineTo(s.width - 12, 0)
        ..quadraticBezierTo(s.width, 0, s.width, 12)
        ..lineTo(s.width, s.height - 12)
        ..quadraticBezierTo(s.width, s.height, s.width - 12, s.height)
        ..lineTo(36, s.height)
        ..lineTo(4, s.height / 2 + 26)
        ..quadraticBezierTo(0, s.height / 2 + 22, 0, s.height / 2 + 16)
        ..lineTo(0, s.height / 2 - 16)
        ..quadraticBezierTo(0, s.height / 2 - 22, 4, s.height / 2 - 26)
        ..close(),
      Path()..addOval(Rect.fromCircle(center: hole, radius: 8)),
    );
    canvas.drawPath(tag.shift(const Offset(0, 4)), Paint()..color = const Color(0x33000000));
    canvas.drawPath(tag, Paint()..color = _paper);
    canvas.drawCircle(hole, 11, Paint()..color = const Color(0xFFD64B2F)..style = PaintingStyle.stroke..strokeWidth = 5);
    canvas.drawPath(
      Path()
        ..moveTo(hole.dx, hole.dy)
        ..cubicTo(6, hole.dy - 30, -30, hole.dy + 14, -70, hole.dy - 34),
      Paint()..color = PColors.ink..style = PaintingStyle.stroke..strokeWidth = 2.6..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_TagPainter old) => false;
}

/// Lodges: the painted TO LET board.
class ToLetBoard extends StatelessWidget {
  const ToLetBoard({super.key, this.photo, this.title = '', this.price, this.period = '', this.place = '', this.says = 'TO LET'});
  final Widget? photo;
  final String title, period, place, says;
  final String? price;

  @override
  Widget build(BuildContext context) => _Sign(
        child: Stack(children: [
          for (final x in [48.0, _w - 60])
            Positioned(left: x, top: 20, bottom: 0, width: 12, child: const ColoredBox(color: Color(0xFF6B4A2B))),
          Container(
            margin: const EdgeInsets.only(bottom: 22),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: _paper, borderRadius: BorderRadius.circular(6), border: Border.all(color: PostKind.place.deep, width: 5), boxShadow: _shadow),
            child: Row(children: [
              _photo(photo, Icons.home_rounded, PostKind.place, 102, 112, radius: 3),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  _oneLine(Text(says, style: signFont(36, color: const Color(0xFFC62B1A), height: 1))),
                  const SizedBox(height: 4),
                  _words(title, 'Self-contain? A room?', size: 13.5, lines: 1),
                  const SizedBox(height: 4),
                  if (price != null) _oneLine(Text(price!.isEmpty ? '₦ ?' : period.startsWith('for') ? '₦$price $period' : '₦$price / $period', style: signFont(20))),
                  _words(place, 'Where is it?', size: 12.5, lines: 1),
                ]),
              ),
            ]),
          ),
        ]),
      );
}

/// Roommates: a note pinned to the notice board, with strips to tear off.
class RoomNote extends StatelessWidget {
  const RoomNote({super.key, this.photo, required this.hasRoom, this.price, this.place = '', this.about = ''});
  final Widget? photo;
  final bool hasRoom;
  final String place, about;
  final String? price;

  @override
  Widget build(BuildContext context) => _Sign(
        tilt: hasRoom ? 1.2 : -1.4,
        child: Stack(clipBehavior: Clip.none, alignment: Alignment.topCenter, children: [
          Column(children: [
            Container(
              color: _paper,
              padding: const EdgeInsets.fromLTRB(16, 22, 16, 12),
              child: Row(children: [
                if (hasRoom) ...[_photo(photo, Icons.bed_rounded, PostKind.roommate, 84, 84, radius: 4), const SizedBox(width: 14)],
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    _oneLine(Text(hasRoom ? 'ROOM TO SHARE' : 'ROOMMATE NEEDED', style: signFont(25))),
                    const SizedBox(height: 4),
                    _words(place, hasRoom ? 'Where is the room?' : 'Anywhere near campus', size: 14, lines: 1),
                    const SizedBox(height: 2),
                    _words(about, 'Say a little about you', size: 13, lines: hasRoom ? 1 : 2),
                  ]),
                ),
              ]),
            ),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              for (var i = 0; i < 7; i++)
                if (i == 5)
                  const Spacer() // someone already took this one
                else
                  Expanded(
                    child: Container(
                      height: 62,
                      margin: EdgeInsets.only(left: i == 0 ? 0 : 1.5),
                      padding: const EdgeInsets.all(5),
                      color: _paper,
                      child: RotatedBox(quarterTurns: 1, child: FittedBox(fit: BoxFit.scaleDown, child: Text(price == null ? 'Chat me' : price!.isEmpty ? '₦ ?' : '₦$price', style: signFont(15)))),
                    ),
                  ),
            ]),
          ]),
          Positioned(
            top: -7,
            child: Container(
              width: 20,
              height: 20,
              decoration: const BoxDecoration(color: Color(0xFFC62B1A), shape: BoxShape.circle, boxShadow: _shadow),
              child: const Align(alignment: Alignment(-.4, -.5), child: SizedBox.square(dimension: 6, child: DecoratedBox(decoration: BoxDecoration(color: Colors.white70, shape: BoxShape.circle)))),
            ),
          ),
        ]),
      );
}

/// Events: a ticket with a stub.
class TicketSign extends StatelessWidget {
  const TicketSign({super.key, this.photo, this.title = '', this.when = '', this.venue = '', this.price = ''});
  final Widget? photo;
  final String title, when, venue, price;

  @override
  Widget build(BuildContext context) => _Sign(
        tilt: -1.6,
        child: DecoratedBox(
          decoration: const BoxDecoration(),
          child: PhysicalShape(
            clipper: const _TicketShape(),
            color: _paper,
            elevation: 0,
            clipBehavior: Clip.antiAlias,
            child: SizedBox(
              height: 140,
              child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                _photo(photo, Icons.celebration_rounded, PostKind.event, 92, 140, radius: 0),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 12, 10, 12),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
                      _words(title, "What's happening?", size: 19, sign: true),
                      const SizedBox(height: 6),
                      _words(when, 'Pick a day', size: 12.5, lines: 1),
                      _words(venue, 'Pick a venue', size: 12.5, lines: 1),
                    ]),
                  ),
                ),
                const VerticalDivider(width: 1, thickness: 0),
                SizedBox(
                  width: 58,
                  child: ColoredBox(
                    color: PostKind.event.deep,
                    child: Padding(
                      padding: const EdgeInsets.all(10),
                      child: RotatedBox(quarterTurns: 3, child: FittedBox(fit: BoxFit.scaleDown, child: Text(price, style: signFont(28, color: Colors.white)))),
                    ),
                  ),
                ),
              ]),
            ),
          ),
        ),
      );
}

class _TicketShape extends CustomClipper<Path> {
  const _TicketShape();
  @override
  Path getClip(Size s) {
    final x = s.width - 58;
    final cut = Path();
    for (final y in [0.0, s.height]) {
      cut.addOval(Rect.fromCircle(center: Offset(x, y), radius: 9));
    }
    for (var y = 16.0; y < s.height - 12; y += 10) {
      cut.addOval(Rect.fromCircle(center: Offset(x, y), radius: 2));
    }
    return Path.combine(PathOperation.difference, Path()..addRRect(RRect.fromRectAndRadius(Offset.zero & s, const Radius.circular(12))), cut);
  }

  @override
  bool shouldReclip(_TicketShape old) => false;
}

/// Services: a business card.
class ServiceCard extends StatelessWidget {
  const ServiceCard({super.key, this.photo, this.title = '', this.price = '', this.where = ''});
  final Widget? photo;
  final String title, price, where;

  @override
  Widget build(BuildContext context) => _Sign(
        tilt: 1.4,
        child: DecoratedBox(
          decoration: const BoxDecoration(color: _paper, borderRadius: BorderRadius.all(Radius.circular(10)), boxShadow: _shadow),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  _words(title, 'What do you do?', size: 21, sign: true),
                  const SizedBox(height: 8),
                  Container(width: 44, height: 4, color: PostKind.service.deep),
                  const SizedBox(height: 8),
                  _words(price.isEmpty ? '' : 'From ₦$price', 'From ₦ ?', size: 15, lines: 1),
                  _words(where, 'Where do you work?', size: 12.5, lines: 1),
                ]),
              ),
              const SizedBox(width: 12),
              _photo(photo, Icons.handyman_rounded, PostKind.service, 104, 112),
            ]),
          ),
        ),
      );
}

/// Kitchens: the menu board outside.
class MenuBoard extends StatelessWidget {
  const MenuBoard({super.key, this.photo, this.name = '', this.food = '', this.place = ''});
  final Widget? photo;
  final String name, food, place;

  @override
  Widget build(BuildContext context) {
    Widget chalk(String text, String empty, double size) => Text(
          text.trim().isEmpty ? empty : text.trim(),
          maxLines: size > 18 ? 2 : 1,
          overflow: TextOverflow.ellipsis,
          style: size > 18 ? signFont(size, color: Colors.white) : TextStyle(fontSize: size, height: 1.35, fontWeight: FontWeight.w600, color: const Color(0xFFE9E3D6)),
        );
    return _Sign(
      tilt: -1.2,
      child: DecoratedBox(
        decoration: BoxDecoration(color: const Color(0xFF26342D), border: Border.all(color: const Color(0xFF8A5A2B), width: 8), borderRadius: BorderRadius.circular(8), boxShadow: _shadow),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(children: [
            _photo(photo, Icons.ramen_dining_rounded, PostKind.food, 92, 100),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                chalk(name, 'Your kitchen', 22),
                const SizedBox(height: 6),
                chalk(food, 'What do you cook?', 13.5),
                chalk(place, 'Where are you?', 13.5),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

/// Study papers: the first page, a little crooked on the desk.
class PaperSheet extends StatelessWidget {
  const PaperSheet({super.key, this.code = '', this.title = '', this.year = ''});
  final String code, title, year;

  @override
  Widget build(BuildContext context) => _Sign(
        tilt: 1.6,
        child: DecoratedBox(
          decoration: const BoxDecoration(color: _paper, boxShadow: _shadow),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(22, 18, 22, 18),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(child: _words(code, 'CSC 201', size: 27, lines: 1, sign: true)),
                Text(year, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: _faint)),
              ]),
              const SizedBox(height: 2),
              _words(title, 'Course title', size: 14, lines: 1),
              const SizedBox(height: 12),
              for (final (n, w) in const [(1, .92), (2, .74), (3, .84)])
                Padding(
                  padding: const EdgeInsets.only(top: 7),
                  child: Row(children: [
                    SizedBox(width: 20, child: Text('$n.', style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: _faint))),
                    Expanded(child: FractionallySizedBox(alignment: Alignment.centerLeft, widthFactor: w, child: const SizedBox(height: 6, child: ColoredBox(color: Color(0xFFDDD5C6))))),
                  ]),
                ),
            ]),
          ),
        ),
      );
}

/// Wanted: the poster on the wall, for what someone is looking for.
class WantedPoster extends StatelessWidget {
  const WantedPoster({super.key, this.what = '', this.price = '', this.place = ''});
  final String what, price, place;

  @override
  Widget build(BuildContext context) => _Sign(
        tilt: what.length.isEven ? -1.4 : 1.2,
        child: Stack(clipBehavior: Clip.none, children: [
          Container(
            decoration: const BoxDecoration(color: _paper, boxShadow: _shadow),
            padding: const EdgeInsets.all(8),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
              decoration: BoxDecoration(border: Border.all(color: PostKind.wanted.deep, width: 3)),
              child: Column(children: [
                FittedBox(child: Text('WANTED', style: signFont(54, color: PostKind.wanted.deep, height: 1).copyWith(letterSpacing: 3))),
                const SizedBox(height: 8),
                Text(what.trim().isEmpty ? 'What do you need?' : what.trim(),
                    maxLines: 2, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: signFont(23, color: what.trim().isEmpty ? _faint : PColors.ink)),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
                  color: PostKind.wanted.pop,
                  child: FittedBox(fit: BoxFit.scaleDown, child: Text(price.isEmpty ? 'Name your price' : 'Pays up to ₦$price', style: signFont(18))),
                ),
                if (place.trim().isNotEmpty) Padding(padding: const EdgeInsets.only(top: 7), child: Text(place.trim(), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: _faint))),
              ]),
            ),
          ),
          for (final left in [true, false])
            Positioned(
              top: 5,
              left: left ? 5 : null,
              right: left ? null : 5,
              child: Container(width: 11, height: 11, decoration: const BoxDecoration(color: Color(0xFF5B5148), shape: BoxShape.circle, boxShadow: _shadow)),
            ),
        ]),
      );
}

/// A whole room for sale: its things stick out of a packed box.
class MovingBox extends StatelessWidget {
  const MovingBox({super.key, this.photos = const [], this.day = '', this.count = 0, this.price = ''});
  final List<Widget> photos;
  final String day, price;
  final int count;

  static const _spots = [(x: 16.0, y: 20.0, tilt: -9.0), (x: 92.0, y: 2.0, tilt: -2.0), (x: 166.0, y: 6.0, tilt: 5.0), (x: 236.0, y: 26.0, tilt: 11.0)];
  static const _icons = [Icons.bed_rounded, Icons.wind_power_rounded, Icons.kitchen_rounded, Icons.menu_book_rounded];

  @override
  Widget build(BuildContext context) => _Sign(
        child: SizedBox(
          height: 222,
          child: Stack(children: [
            for (final (i, s) in _spots.indexed)
              Positioned(
                left: s.x,
                top: s.y,
                // Each new thing comes up out of the box
                child: TweenAnimationBuilder<double>(
                  key: ValueKey(i < photos.length),
                  tween: Tween(begin: 1, end: 0),
                  duration: motion(context, 420 + 70 * i),
                  curve: Curves.easeOutBack,
                  builder: (_, v, child) => Transform.translate(offset: Offset(0, 74 * v), child: Transform.rotate(angle: s.tilt * (1 - v) * math.pi / 180, child: child)),
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(5, 5, 5, 12),
                    decoration: const BoxDecoration(color: _paper, borderRadius: BorderRadius.all(Radius.circular(5)), boxShadow: _shadow),
                    child: _photo(photos.elementAtOrNull(i), _icons[i], PostKind.moving, 70, 84, radius: 3),
                  ),
                ),
              ),
            const Positioned.fill(top: 96, child: CustomPaint(painter: _BoxPainter())),
            Positioned(
              left: 24,
              right: 24,
              top: 122,
              child: Column(children: [
                FittedBox(fit: BoxFit.scaleDown, child: Text('MOVING OUT', style: signFont(33, color: const Color(0xFF5A3413), height: 1))),
                const SizedBox(height: 7),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text([if (count > 0) '$count ${count == 1 ? 'thing' : 'things'}', if (price.isNotEmpty) '₦$price'].join('  ·  ').padRight(1), style: signFont(18, color: const Color(0xFF5A3413))),
                ),
                const SizedBox(height: 4),
                Text(day.isEmpty ? 'Pick it up on…' : 'Pickup $day', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: Color(0xFF5A3413))),
              ]),
            ),
          ]),
        ),
      );
}

class _BoxPainter extends CustomPainter {
  const _BoxPainter();
  @override
  void paint(Canvas canvas, Size s) {
    final body = RRect.fromLTRBAndCorners(12, 8, s.width - 12, s.height - 4, bottomLeft: const Radius.circular(8), bottomRight: const Radius.circular(8));
    canvas.drawRRect(body.shift(const Offset(0, 4)), Paint()..color = const Color(0x33000000));
    canvas.drawRRect(body, Paint()..color = const Color(0xFFD9A868));
    final flap = Paint()..color = const Color(0xFFC08D4C);
    for (final left in [true, false]) {
      double x(double v) => left ? v : s.width - v;
      canvas.drawPath(
        Path()
          ..moveTo(x(12), 8)
          ..lineTo(x(0), 26)
          ..lineTo(x(70), 26)
          ..lineTo(x(88), 8)
          ..close(),
        flap,
      );
    }
    canvas.drawRect(Rect.fromLTWH(12, 8, s.width - 24, 5), flap);
    canvas.drawRect(Rect.fromLTWH(s.width / 2 - 17, 8, 34, 14), Paint()..color = const Color(0x66FFF3D6)); // the tape
  }

  @override
  bool shouldRepaint(_BoxPainter old) => false;
}
