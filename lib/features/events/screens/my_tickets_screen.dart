import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:plaza/core/theme/app_theme.dart';
import '../providers/event_provider.dart';
import '../widgets/ticket_pass_card.dart';

class MyTicketsScreen extends ConsumerWidget {
  const MyTicketsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plaza = context.plaza;
    final ticketsAsync = ref.watch(userTicketsProvider);

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        backgroundColor: plaza.bg,
        appBar: AppBar(
          backgroundColor: plaza.bg,
          elevation: 0,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
            onPressed: () => context.canPop() ? context.pop() : context.go('/events'),
          ),
          title: const Text(
            'My Digital Tickets 🎟️',
            style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18),
          ),
          bottom: TabBar(
            indicatorColor: plaza.accent,
            labelColor: plaza.accent,
            unselectedLabelColor: plaza.textSecondary,
            tabs: const [
              Tab(text: 'Upcoming Passes'),
              Tab(text: 'Past / Used'),
            ],
          ),
        ),
        body: ticketsAsync.when(
          data: (tickets) {
            if (tickets.isEmpty) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(32),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.confirmation_number_outlined,
                        size: 64,
                        color: plaza.textSecondary,
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        'No tickets yet',
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'RSVP or purchase event passes to see them in your digital wallet.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: plaza.textSecondary, fontSize: 14),
                      ),
                      const SizedBox(height: 20),
                      ElevatedButton.icon(
                        onPressed: () {
                          HapticFeedback.lightImpact();
                          context.push('/events');
                        },
                        icon: const Icon(Icons.search_rounded),
                        label: const Text('Explore Campus Events'),
                      ),
                    ],
                  ),
                ),
              );
            }

            final now = DateTime.now();
            final upcoming = tickets
                .where((t) => t.status == 'valid' && t.eventDate.isAfter(now.subtract(const Duration(hours: 12))))
                .toList();
            final past = tickets
                .where((t) => t.status != 'valid' || t.eventDate.isBefore(now.subtract(const Duration(hours: 12))))
                .toList();

            return TabBarView(
              children: [
                // 1. Upcoming Passes
                upcoming.isEmpty
                    ? Center(
                        child: Text(
                          'No upcoming active tickets',
                          style: TextStyle(color: plaza.textSecondary),
                        ),
                      )
                    : ListView.builder(
                        physics: const BouncingScrollPhysics(),
                        padding: const EdgeInsets.all(16),
                        itemCount: upcoming.length,
                        itemBuilder: (context, index) {
                          return TicketPassCard(ticket: upcoming[index]);
                        },
                      ),

                // 2. Past / Used Passes
                past.isEmpty
                    ? Center(
                        child: Text(
                          'No past tickets',
                          style: TextStyle(color: plaza.textSecondary),
                        ),
                      )
                    : ListView.builder(
                        physics: const BouncingScrollPhysics(),
                        padding: const EdgeInsets.all(16),
                        itemCount: past.length,
                        itemBuilder: (context, index) {
                          return TicketPassCard(ticket: past[index]);
                        },
                      ),
              ],
            );
          },
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (err, _) => Center(
            child: Text('Error loading tickets: $err'),
          ),
        ),
      ),
    );
  }
}
