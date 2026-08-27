import 'package:flutter/material.dart';
import 'package:plaza/core/config/campus_config.dart';

class MeetupProposalSheet extends StatelessWidget {
  const MeetupProposalSheet({super.key});

  static Future<String?> show(BuildContext context) {
    return showDialog<String>(
      context: context,
      builder: (context) => const MeetupProposalSheet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SimpleDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: const Text('Propose Campus Meetup Location', style: TextStyle(fontWeight: FontWeight.bold)),
      children: CampusConfig.defaultMeetupSpots.map((spot) {
        return SimpleDialogOption(
          onPressed: () => Navigator.pop(context, spot),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Text('📍 $spot', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
          ),
        );
      }).toList(),
    );
  }
}
