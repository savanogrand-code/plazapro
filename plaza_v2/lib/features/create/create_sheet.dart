import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/theme.dart';
import '../../core/theme/tokens.dart';

void showCreateSheet(BuildContext context) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    builder: (sheet) {
      void go(String? route, String label) {
        Navigator.pop(sheet);
        if (route != null) {
          context.push(route);
        } else {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$label is coming in the next update')));
        }
      }

      final items = [
        (Icons.add_home_work_outlined, 'List a place', 'Lodge, room or apartment', '/create/housing'),
        (Icons.sell_outlined, 'Sell an item', 'Gadgets, books, furniture', '/create/item'),
        (Icons.people_alt_outlined, 'Find roommates', 'Share rent with someone you match', '/roommates/new'),
        (Icons.event_outlined, 'Post an event', 'Parties, talks, meetups', '/events/new'),
      ];
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Create', style: context.text.headlineMedium),
            const SizedBox(height: 16),
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 1.15,
              physics: const NeverScrollableScrollPhysics(),
              children: [
                for (final (icon, title, sub, route) in items)
                  Card(
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: () => go(route, title),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(color: context.plaza.accentSoft, shape: BoxShape.circle),
                            child: Icon(icon, color: context.plaza.accentText),
                          ),
                          const Spacer(),
                          Text(title, style: context.text.titleMedium),
                          Text(sub, style: context.text.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis),
                        ]),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            Row(children: [
              Icon(Icons.verified_user_outlined, size: 16, color: context.plaza.muted),
              const SizedBox(width: 6),
              Expanded(child: Text('Every listing is reviewed. Fake listings get accounts suspended.', style: context.text.bodySmall)),
            ]),
            const SizedBox(height: PSpace.sm),
          ]),
        ),
      );
    },
  );
}
