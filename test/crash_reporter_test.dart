// Crash reports must never carry who a couple are or what they wrote
// (audit F-12). These pin the scrubbing every report goes through.

import 'package:days_together/core/errors/crash_reporter.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('scrubReportText', () {
    test('removes email addresses', () {
      expect(
        scrubReportText('No user sam.rivera+test@example.co.uk found'),
        'No user <email> found',
      );
    });

    test('removes JWTs and bearer tokens', () {
      const jwt = 'eyJhbGciOiJIUzI1NiJ9.eyJzdWIiOiIxMjMifQ.abc_DEF-123';
      expect(scrubReportText('token $jwt expired'), 'token <jwt> expired');
      expect(
        scrubReportText('Authorization: Bearer sk_live_0123'),
        'Authorization: Bearer <token>',
      );
    });

    test('removes every URL query value (signed Storage URLs)', () {
      expect(
        scrubReportText(
          'GET https://x.supabase.co/storage/v1/object/sign/timeline/a.jpg'
          '?token=abc.def&download=1 failed',
        ),
        'GET https://x.supabase.co/storage/v1/object/sign/timeline/a.jpg'
        '?token=<redacted>&download=<redacted> failed',
      );
    });

    test('removes ids and long token-like strings', () {
      expect(
        scrubReportText(
          'couples/3f2b8c1e-9a4d-4e6f-8b7a-1c2d3e4f5a6b/timeline/x.jpg',
        ),
        'couples/<id>/timeline/x.jpg',
      );
      expect(
        scrubReportText('key ${'a1B2' * 10} rejected'),
        'key <token> rejected',
      );
    });

    test('leaves ordinary error text readable', () {
      const text =
          'PostgrestException(message: permission denied for table '
          'love_notes, code: 42501)';
      expect(scrubReportText(text), text);
    });
  });

  group('ScrubbedError', () {
    test('keeps the original type, with scrubbed text', () {
      final e = ScrubbedError.from(
        StateError('Session for sam@example.com is gone'),
      );
      expect(e.type, 'StateError');
      expect(
        e.toString(),
        'StateError: Bad state: Session for <email> is gone',
      );
    });

    test(
      "drops the input a FormatException quotes (it could be a message)",
      () {
        final e = ScrubbedError.from(
          const FormatException('Unexpected character', 'i miss you so much'),
        );
        expect(e.type, 'FormatException');
        expect(e.message, 'Unexpected character');
        expect(e.toString(), isNot(contains('miss you')));
      },
    );

    test('cuts very long messages', () {
      final e = ScrubbedError.from(Exception('x ' * 1000));
      expect(
        e.message.length,
        lessThanOrEqualTo(ScrubbedError.maxMessageLength + 1),
      );
      expect(e.message, endsWith('…'));
    });
  });

  test('outside a release build nothing is sent', () async {
    await CrashReporter.instance.recordError(
      StateError('boom'),
      StackTrace.current,
      reason: 'test',
    );
    expect(CrashReporter.instance.isActive, isFalse);
  });
}
