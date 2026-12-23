import 'dart:async';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:plaza/core/data/models/post_check.dart';
import 'package:plaza/core/services/fault_reporter.dart';
import 'package:plaza/core/widgets/person_menu.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

void main() {
  test('only real faults are reported, not bad internet or a refusal', () {
    expect(FaultReporter.worthSending(StateError('Bad state: no element')), isTrue);
    expect(FaultReporter.worthSending(TypeError()), isTrue);
    for (final e in [const SocketException('Failed host lookup'), TimeoutException('x'), const PostgrestException(message: 'no'), const HttpException('x'), const HandshakeException('x')]) {
      expect(FaultReporter.worthSending(e), isFalse, reason: '$e');
    }
  });

  test('a refusal to contact someone uses the server\'s words, anything else ours', () {
    expect(contactProblem(const PostgrestException(message: 'You can\'t contact this person.', hint: 'blocked'), 'x'), 'You can\'t contact this person.');
    expect(contactProblem(const PostgrestException(message: 'null value in column', hint: null), 'x'), 'x');
  });

  test('when an unanswered post hides', () {
    final now = DateTime(2026, 12, 24, 12);
    PostCheck p({DateTime? at, bool hidden = false}) => PostCheck(section: 'market', id: '1', title: 'Fan', hidesAt: at, hidden: hidden);
    expect(p().note(now), isNull); // hiding is switched off
    expect(p(at: now.add(const Duration(days: 9, hours: 3))).note(now), 'Hides in 9 days');
    expect(p(at: now.add(const Duration(hours: 30))).note(now), 'Hides tomorrow');
    expect(p(at: now.subtract(const Duration(hours: 3))).note(now), 'Hides soon');
    expect(p(hidden: true).note(now), 'Hidden from everyone');
  });
}
