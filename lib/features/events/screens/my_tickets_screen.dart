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

    return Scaffold(
      backgroundColor: plaza.bg,
      appBar: AppBar(
        backgroundColor: plaza.bg,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          onPressed: () => context.pop(),
        ),
        title: const Text(
          'My Digital Tickets 🎟️',
          style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18),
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

          return ListView.builder(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.all(16),
            itemCount: tickets.length,
            itemBuilder: (context, index) {
              return TicketPassCard(ticket: tickets[index]);
            },
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(
          child: Text('Error loading tickets: $err'),
        ),
      ),
    );
  }
}
