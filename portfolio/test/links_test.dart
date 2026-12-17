import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:portfolio/main.dart';
import 'package:portfolio/widgets/link_target.dart';

/// The link the keyboard focus is currently inside, if any.
Uri? _focusedLink() {
  final context = FocusManager.instance.primaryFocus?.context;
  if (context == null) return null;
  Uri? found;
  context.visitAncestorElements((element) {
    final widget = element.widget;
    if (widget is LinkTarget) {
      found = widget.uri;
      return false;
    }
    return true;
  });
  return found;
}

Future<void> _open(WidgetTester tester, Finder target) async {
  tester.view.physicalSize = const Size(1400, 1000);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(const MyApp());
  await tester.pump(const Duration(milliseconds: 700));
  await tester.tap(target);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 800));
}

/// Tabs through the page and returns every distinct link that got focus.
Future<List<Uri>> _tabThroughLinks(
  WidgetTester tester, {
  int presses = 120,
}) async {
  final seen = <Uri>[];
  for (var i = 0; i < presses; i++) {
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    final link = _focusedLink();
    if (link != null && !seen.contains(link)) seen.add(link);
  }
  return seen;
}

void main() {
  late List<Uri> opened;
  late Future<bool> Function(Uri) original;

  setUp(() {
    opened = [];
    original = openUrl;
    openUrl = (uri) async {
      opened.add(uri);
      return true;
    };
  });
  tearDown(() => openUrl = original);

  final contactLinks = [
    Uri(scheme: 'mailto', path: 'samrosengarten1@gmail.com'),
    Uri.parse('https://github.com/SamuelRosengarten'),
    Uri.parse('https://linkedin.com/in/samuel-rosengarten'),
  ];

  testWidgets('contact entries can be reached with Tab and opened with Enter', (
    tester,
  ) async {
    await _open(tester, find.text('Contact').first);

    final links = (await _tabThroughLinks(tester))
        .where(contactLinks.contains)
        .toList();
    expect(links, contactLinks);

    for (var i = 0; i < 120 && _focusedLink() != links.first; i++) {
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.pump();
    }
    expect(_focusedLink(), links.first);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(opened, [links.first]);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump();
    expect(opened, [links.first, links.first]);
  });

  testWidgets('tapping a contact entry opens its link', (tester) async {
    await _open(tester, find.text('Contact').first);
    await tester.tap(find.text('github.com/SamuelRosengarten'));
    await tester.pump();
    expect(opened, [Uri.parse('https://github.com/SamuelRosengarten')]);
  });

  testWidgets('contact entries are announced as links with their value', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await _open(tester, find.text('Contact').first);
    for (final label in [
      'Email: samrosengarten1@gmail.com',
      'GitHub: github.com/SamuelRosengarten',
      'LinkedIn: linkedin.com/in/samuel-rosengarten',
    ]) {
      final node = tester.getSemantics(find.bySemanticsLabel(label));
      expect(
        node,
        isSemantics(label: label, isLink: true, hasTapAction: true),
        reason: label,
      );
    }
    // Location is information, not a link.
    expect(
      find.bySemanticsLabel(RegExp('^Email|^GitHub|^LinkedIn')),
      findsNWidgets(3),
    );
    handle.dispose();
  });

  testWidgets(
    'the public project sites are links; private repos are not linked',
    (tester) async {
      for (final (project, label) in [
        ('Synapse OS', 'Visit synapse-os.ca'),
        ('Shared Centuries', 'Visit sharedcenturies.ca'),
      ]) {
        if (project == 'Synapse OS') {
          await _open(tester, find.byTooltip(project));
        } else {
          await tester.tap(find.byTooltip('Close').last);
          await tester.pump(const Duration(milliseconds: 500));
          await tester.tap(find.byTooltip(project));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 500));
        }
        await tester.ensureVisible(find.text(label));
        await tester.pump();
        await tester.tap(find.text(label));
        await tester.pump();
      }
      expect(opened, [
        Uri.parse('https://synapse-os.ca'),
        Uri.parse('https://sharedcenturies.ca'),
      ]);
      final links = tester
          .widgetList<LinkTarget>(find.byType(LinkTarget, skipOffstage: false))
          .map((l) => l.uri.toString());
      for (final link in links) {
        expect(
          link,
          isNot(contains('github.com/SamuelRosengarten/')),
          reason: link,
        );
      }
    },
  );
}
