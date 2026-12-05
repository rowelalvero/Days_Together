// Accessibility rules, enforced as a ratchet in the style of
// architecture_test.dart: each rule is added only once lib/ satisfies it, so
// it guards against regression rather than describing an aspiration.
//
// Rule A1 -- every IconButton has a tooltip. An IconButton's tooltip is also
// its screen-reader label; without one TalkBack/VoiceOver announce only
// "button". (The UI audit found 57 of 74 unlabeled.)
//
// Rule A2 -- text styles use the contrast-safe tokens. Inside a TextStyle
// or AppTypography call, `textColor.withValues(alpha: <0.7)` (0.6 is
// 4.4:1 on Keepsake Paper, 0.3 under 2.5:1 everywhere), a bare
// `accentColor`, and the raw semantic/red tones (the error red is 3.6:1 on
// Keepsake Paper) all measured below 4.5:1; `secondaryTextColor`,
// `accentTextColor`, `errorTextColor` and `readableText(...)` are computed
// to meet it, and `disabledTextColor` marks intentionally faint disabled
// text. On Wrapped's fixed night background, white text stays at 0.6
// opacity or above. Icons, borders and fills keep the raw colors -- they
// aren't text.
//
// Rule A3 -- every custom tap handler is accounted for in semantics. A
// GestureDetector/InkWell/InkResponse with onTap must sit inside Semantics,
// MergeSemantics, ExcludeSemantics or a Tooltip (or be a SemanticTap), or
// opt out explicitly with `excludeFromSemantics: true` when it is a
// pointer-only handler (tap-to-deselect, tap absorbers). Otherwise a screen
// reader meets an unlabeled "double tap to activate". (The audit found 60
// such handlers against 21 Semantics widgets.)
//
// Rule A4 -- endless animations respect reduced motion. A bare
// `AnimationController.repeat(` loops forever regardless of the OS
// "Reduce Motion" / "Remove animations" setting; loops go through
// `repeatUnlessReducedMotion` (lib/shared/widgets/reduced_motion.dart).
//
// Rule A5 -- accent text never sits on a stronger accent tint than it was
// tuned for. `accentTextColor` is computed to reach 4.5:1 on fills of the
// accent up to `LoveStoryTheme.maxAccentTint`; a chip, badge or callout
// filled more strongly (BoxDecoration/Container `color:
// accentColor.withValues(alpha: > max)`) with accentTextColor text inside
// drops below it (Keepsake Paper's rose was 3.5:1 on a 0.2 tint). Borders
// are exempt -- they don't sit under the text.

import 'dart:io';

import 'package:days_together/app/theme/theme_manager.dart';
import 'package:flutter_test/flutter_test.dart';

List<File> _dartFilesUnder(String relativeDir) => Directory(relativeDir)
    .listSync(recursive: true)
    .whereType<File>()
    .where((f) => f.path.endsWith('.dart'))
    .toList();

/// The source of each `IconButton(...)` / `IconButton.filled(...)` etc.
/// constructor call in [source], up to its matching close paren.
Iterable<({int line, String body})> _iconButtonCalls(String source) sync* {
  // `\b` keeps helper names like `_buildIconButton(` and the static
  // `IconButton.styleFrom(` out; only constructors take the named variants.
  final opener = RegExp(r'\bIconButton(\.(filled|filledTonal|outlined))?\(');
  for (final m in opener.allMatches(source)) {
    if (m.start > 0 && RegExp(r'[\w.]').hasMatch(source[m.start - 1])) {
      continue;
    }
    var depth = 0;
    var i = m.end - 1;
    for (; i < source.length; i++) {
      final c = source[i];
      if (c == '(') depth++;
      if (c == ')' && --depth == 0) break;
    }
    yield (
      line: '\n'.allMatches(source.substring(0, m.start)).length + 1,
      body: source.substring(m.start, i + 1),
    );
  }
}

/// The text just before the innermost unclosed `(` preceding [pos] -- i.e.
/// the call whose argument list [pos] sits in.
String _enclosingCallee(String source, int pos) {
  var depth = 0;
  for (var i = pos - 1; i >= 0; i--) {
    final c = source[i];
    if (c == ')') depth++;
    if (c == '(') {
      if (depth == 0) return source.substring(i < 60 ? 0 : i - 60, i);
      depth--;
    }
  }
  return '';
}

/// Names of up to [levels] enclosing calls around [pos], innermost first.
List<String> _enclosingCalls(String source, int pos, {int levels = 4}) {
  final names = <String>[];
  var at = pos;
  for (var level = 0; level < levels; level++) {
    final head = _enclosingCallee(source, at);
    final name = RegExp(r'([\w.]+)\s*$').firstMatch(head)?.group(1);
    if (name == null) break;
    names.add(name);
    // Continue from the start of that call's name.
    at = source.lastIndexOf(name, at - 1);
    if (at <= 0) break;
  }
  return names;
}

/// Index of the `(` that opens the call enclosing [pos], or -1.
int _enclosingOpenParen(String source, int pos) {
  var depth = 0;
  for (var i = pos - 1; i >= 0; i--) {
    final c = source[i];
    if (c == ')') depth++;
    if (c == '(') {
      if (depth == 0) return i;
      depth--;
    }
  }
  return -1;
}

/// The argument text of the call whose `(` is at [open], up to its `)`.
String _callArgs(String source, int open) {
  var depth = 0;
  for (var i = open; i < source.length; i++) {
    final c = source[i];
    if (c == '(') depth++;
    if (c == ')' && --depth == 0) return source.substring(open + 1, i);
  }
  return source.substring(open + 1);
}

void main() {
  test('A6 -- buttons on a solid accent use onAccentColor, not white', () {
    // White is unreadable on the light accents (Violet Dusk's lavender,
    // E2E 2026-12-05); LoveStoryTheme.onAccentColor picks the readable ink
    // for every preset and custom accent.
    final solidAccent = RegExp(
      r'backgroundColor:\s*[\w.!?]*\.accentColor\b(?!\s*\.withValues)',
    );
    final whiteInk = RegExp(r'foregroundColor:\s*Colors\.white\b(?!\d)');
    var buttons = 0;
    final violations = <String>[];
    for (final file in _dartFilesUnder('lib')) {
      final path = file.path.replaceAll('\\', '/');
      final source = file.readAsStringSync();
      for (final m in RegExp(r'\bstyleFrom\(').allMatches(source)) {
        final args = _callArgs(source, m.end - 1);
        if (!solidAccent.hasMatch(args)) continue;
        buttons++;
        if (whiteInk.hasMatch(args)) {
          final line = '\n'.allMatches(source.substring(0, m.start)).length + 1;
          violations.add('$path:$line');
        }
      }
    }

    // A floor so the scan can't pass on nothing.
    expect(buttons, greaterThan(15));
    expect(
      violations,
      isEmpty,
      reason:
          'foregroundColor: Colors.white on an accentColor background -- '
          'use theme.onAccentColor: $violations',
    );
  });

  test('A5 -- accent text stays off accent tints stronger than it is '
      'tuned for', () {
    // Every numeric alpha in the call, so `alpha: on ? 0.2 : 0.1` counts
    // its strongest branch.
    final tint = RegExp(r'\baccentColor\.withValues\(\s*alpha:([^)]*)\)');
    final fills = RegExp(
      r'\b(BoxDecoration|Container|AnimatedContainer|ColoredBox|Ink)\s*\($',
    );
    const max = LoveStoryTheme.maxAccentTint;
    var tints = 0;
    final violations = <String>[];
    for (final file in _dartFilesUnder('lib')) {
      final path = file.path.replaceAll('\\', '/');
      final source = file.readAsStringSync();
      for (final m in tint.allMatches(source)) {
        final alphas = RegExp(
          r'\d*\.\d+|\b[01]\b',
        ).allMatches(m.group(1)!).map((a) => double.parse(a.group(0)!));
        if (alphas.isEmpty) continue;
        // Only a fill's own `color:` -- not a border, shadow or gradient.
        final open = _enclosingOpenParen(source, m.start);
        if (open < 0) continue;
        final callee = source.substring(open < 60 ? 0 : open - 60, open + 1);
        if (!fills.hasMatch(callee)) continue;
        final before = source.substring(open + 1, m.start);
        // `color: theme.` / `color: widget.theme.` -- the receiver precedes
        // the matched `accentColor`.
        if (!RegExp(r'(^|[,(\s])color:\s*[\w.!?]*$').hasMatch(before)) {
          continue;
        }
        tints++;
        final strongest = alphas.reduce((a, b) => a > b ? a : b);
        if (strongest <= max + 1e-9) continue;
        // The widget that paints the fill: the BoxDecoration's owner
        // (via `decoration:`), or the Container/ColoredBox itself.
        final owner = callee.contains('BoxDecoration')
            ? _enclosingOpenParen(source, open)
            : open;
        if (owner < 0) continue;
        if (_callArgs(source, owner).contains('accentTextColor')) {
          final line = '\n'.allMatches(source.substring(0, m.start)).length + 1;
          violations.add('$path:$line alpha $strongest');
        }
      }
    }

    // A floor so the scan can't pass on nothing; 18 after the dashboard's
    // accent tag pills were removed (2026-12).
    expect(tints, greaterThan(12));
    expect(
      violations,
      isEmpty,
      reason:
          'accentTextColor text on an accent fill above '
          'LoveStoryTheme.maxAccentTint ($max) -- lighten the fill to $max '
          'or below, or put onAccentColor text on a solid accent: '
          '$violations',
    );
  });

  test('A4 -- no endless animation bypasses reduced motion', () {
    var loops = 0;
    final violations = <String>[];
    for (final file in _dartFilesUnder('lib')) {
      final path = file.path.replaceAll('\\', '/');
      final source = file.readAsStringSync();
      loops += 'repeatUnlessReducedMotion('.allMatches(source).length;
      if (path.endsWith('reduced_motion.dart')) continue;
      for (final m in RegExp(r'\.repeat\(').allMatches(source)) {
        final line = '\n'.allMatches(source.substring(0, m.start)).length + 1;
        violations.add('$path:$line');
      }
    }

    // A floor so the scan can't pass on nothing; 4 after the Love Tap
    // button's breathing border was removed (2026-12).
    expect(loops, greaterThanOrEqualTo(3));
    expect(
      violations,
      isEmpty,
      reason:
          'AnimationController.repeat() ignores the OS reduced-motion '
          'setting -- call repeatUnlessReducedMotion(context) from '
          'didChangeDependencies instead: $violations',
    );
  });

  test('A3 -- every custom tap handler is labeled or opted out', () {
    // PressableOpacity is a tap-only GestureDetector with press feedback
    // (shared/widgets/pressable_opacity.dart): its call sites are tap
    // handlers like any other and must be labeled the same way.
    final opener = RegExp(
      r'\b(GestureDetector|InkWell|InkResponse|PressableOpacity)\(',
    );
    final labeling = RegExp(
      r'^(Semantics|MergeSemantics|ExcludeSemantics|Tooltip|SemanticTap)$',
    );
    var handlers = 0;
    final violations = <String>[];
    for (final file in _dartFilesUnder('lib')) {
      final path = file.path.replaceAll('\\', '/');
      // The two shared wrappers' own internal detectors forward to callers.
      if (path.endsWith('semantic_tap.dart') ||
          path.endsWith('pressable_opacity.dart')) {
        continue;
      }
      final source = file.readAsStringSync();
      for (final m in opener.allMatches(source)) {
        var depth = 0;
        var end = m.end - 1;
        for (; end < source.length; end++) {
          if (source[end] == '(') depth++;
          if (source[end] == ')' && --depth == 0) break;
        }
        final body = source.substring(m.start, end + 1);
        if (!RegExp(r'\bon(Tap|LongPress|DoubleTap)\s*:').hasMatch(body)) {
          continue; // drag/pan-only gesture surfaces aren't controls
        }
        handlers++;
        if (body.contains('excludeFromSemantics: true')) continue;
        // Skip `child:`/`builder:` hops; the wrapper may be a few calls up.
        final calls = _enclosingCalls(source, m.start);
        if (calls.any(labeling.hasMatch)) continue;
        final line = '\n'.allMatches(source.substring(0, m.start)).length + 1;
        violations.add('$path:$line ${m.group(1)}');
      }
    }

    expect(handlers, greaterThan(60));
    expect(
      violations,
      isEmpty,
      reason:
          'Custom tap handler with no semantics. Use an IconButton/'
          'TextButton, wrap it (SemanticTap for icon-only, MergeSemantics + '
          'Semantics(button: true) when it has visible text), or set '
          'excludeFromSemantics: true if it is pointer-only: $violations',
    );
  });

  test('A2 -- text styles use secondaryTextColor / accentTextColor', () {
    final textCall = RegExp(r'(\bTextStyle|\bAppTypography\.\w+)\s*$');
    // Anywhere directly in a text style's arguments -- `color: x` and both
    // branches of `color: cond ? x : y` (a ternary adds no parens, so its
    // innermost enclosing call is still the text style).
    final dimText = RegExp(
      r'[\w.]*\btextColor\.withValues\(\s*alpha:\s*0?\.[0-6]\d*\s*,?\s*\)',
    );
    final bareAccent = RegExp(r'[\w.]*\baccentColor(?![\w.(])');
    final rawStatus = RegExp(
      r'[\w.]*\bsemantic\.(error|success|warning|info)(?![\w(])'
      r'|\bLoveStorySemantic\.errorDefault\b'
      r'|\bColors\.red(Accent)?\b',
    );
    // Wrapped draws on its own fixed night (0xFF0B0D14 and the lighter
    // featured/share backdrops), not the theme: white text there needs 0.6
    // (5.9:1 on the lightest), where 0.4 is 3.3-3.8:1.
    final dimWhite = RegExp(
      r'\bColors\.white\.withValues\(\s*alpha:\s*0?\.[0-5]\d*\s*,?\s*\)'
      r'|\bColors\.white[1-5]\d\b'
      r'|\bColor\(0x[0-8][0-9A-Fa-f][Ff]{6}\)',
    );
    var textStyles = 0;
    final violations = <String>[];
    for (final file in _dartFilesUnder('lib')) {
      final path = file.path.replaceAll('\\', '/');
      if (path.endsWith('theme_manager.dart')) continue;
      final source = file.readAsStringSync();
      textStyles += RegExp(r'\bAppTypography\.\w+\(').allMatches(source).length;
      for (final m in [
        ...dimText.allMatches(source),
        ...bareAccent.allMatches(source),
        ...rawStatus.allMatches(source),
        if (path.contains('/features/wrapped/')) ...dimWhite.allMatches(source),
      ]) {
        if (textCall.hasMatch(_enclosingCallee(source, m.start))) {
          final line = '\n'.allMatches(source.substring(0, m.start)).length + 1;
          violations.add('$path:$line ${m.group(0)}');
        }
      }
    }

    expect(textStyles, greaterThan(500));
    expect(
      violations,
      isEmpty,
      reason:
          'Text colored with a low-contrast theme color -- use '
          'theme.secondaryTextColor, accentTextColor, errorTextColor, '
          'readableText(...) or (disabled only) disabledTextColor: '
          '$violations',
    );
  });

  test('A1 -- every IconButton under lib/ has a tooltip', () {
    var total = 0;
    final violations = <String>[];
    for (final file in _dartFilesUnder('lib')) {
      for (final call in _iconButtonCalls(file.readAsStringSync())) {
        total++;
        if (!RegExp(r'\btooltip:').hasMatch(call.body)) {
          violations.add('${file.path.replaceAll('\\', '/')}:${call.line}');
        }
      }
    }

    // Guard against a vacuous pass (e.g. the scan matching nothing).
    expect(total, greaterThan(50));
    expect(
      violations,
      isEmpty,
      reason:
          'IconButton without a tooltip -- it doubles as the screen-reader '
          'label, so add one describing the action: $violations',
    );
  });
}
