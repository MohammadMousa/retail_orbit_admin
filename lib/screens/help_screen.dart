import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;

/// The setup and everyday help, shown from the same HTML files that ship in
/// the server's docs/help folder (copied here by docs/help/sync_apps.sh).
/// Only the few tags those files use are understood.
class HelpScreen extends StatefulWidget {
  /// A side menu to keep on screen; without it the screen has a back arrow.
  final Widget? sidebar;

  const HelpScreen({super.key, this.sidebar});

  @override
  State<HelpScreen> createState() => _HelpScreenState();
}

class _HelpScreenState extends State<HelpScreen> {
  String? _language;
  Future<HelpDoc>? _doc;
  final _anchors = <String, GlobalKey>{};

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final language = Localizations.localeOf(context).languageCode == 'ar' ? 'AR' : 'EN';
    if (language != _language) {
      _language = language;
      _doc = rootBundle.loadString('assets/help/Help_$language.html').then(HelpDoc.parse);
    }
  }

  @override
  Widget build(BuildContext context) {
    final page = FutureBuilder<HelpDoc>(
      future: _doc,
      builder: (context, snap) {
        if (snap.hasError) return Center(child: Text('${snap.error}'));
        if (!snap.hasData) return const Center(child: CircularProgressIndicator());
        return _page(context, snap.data!);
      },
    );
    if (widget.sidebar == null) {
      return Scaffold(appBar: AppBar(), body: SafeArea(child: page));
    }
    return Scaffold(
      body: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        widget.sidebar!,
        Expanded(child: page),
      ]),
    );
  }

  Widget _page(BuildContext context, HelpDoc doc) {
    final theme = Theme.of(context);
    return SelectionArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Align(
          alignment: AlignmentDirectional.topStart,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 820),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(doc.title, style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold)),
              const SizedBox(height: 6),
              Text(doc.intro),
              const SizedBox(height: 12),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final s in doc.sections)
                  ActionChip(
                    label: Text(s.heading),
                    onPressed: () {
                      final target = _anchors[s.id]?.currentContext;
                      if (target != null) {
                        Scrollable.ensureVisible(target, duration: const Duration(milliseconds: 250));
                      }
                    },
                  ),
              ]),
              for (final s in doc.sections) ...[
                Padding(
                  key: _anchors.putIfAbsent(s.id, GlobalKey.new),
                  padding: const EdgeInsets.only(top: 24, bottom: 8),
                  child: Text(s.heading,
                      style: theme.textTheme.titleLarge?.copyWith(color: theme.colorScheme.primary)),
                ),
                for (final n in s.body.elements) _block(context, n),
              ],
            ]),
          ),
        ),
      ),
    );
  }

  Widget _block(BuildContext context, HelpNode node) {
    final scheme = Theme.of(context).colorScheme;
    Widget spaced(Widget child) => Padding(padding: const EdgeInsets.only(bottom: 10), child: child);
    switch (node.tag) {
      case 'pre':
        return spaced(Directionality(
          textDirection: TextDirection.ltr,
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
                color: scheme.surfaceContainerHighest, borderRadius: BorderRadius.circular(8)),
            // The app's own font: the web build has no monospace one and drops letters.
            child: Text(node.text.trim()),
          ),
        ));
      case 'ul':
      case 'ol':
        var number = 0;
        return spaced(Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (final item in node.elements)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                SizedBox(width: 26, child: Text(node.tag == 'ol' ? '${++number}.' : '•')),
                Expanded(child: _content(context, item)),
              ]),
            ),
        ]));
      case 'table':
        final rows = node.elements.toList();
        return spaced(Table(
          border: TableBorder.all(color: scheme.outlineVariant),
          children: [
            for (final row in rows)
              TableRow(children: [
                for (final cell in row.elements)
                  Padding(padding: const EdgeInsets.all(8), child: _content(context, cell)),
              ]),
          ],
        ));
      default:
        final text = _content(context, node);
        if (node.cssClass != 'note') return spaced(text);
        return spaced(Container(
          padding: const EdgeInsetsDirectional.fromSTEB(12, 8, 12, 8),
          decoration: BoxDecoration(
            color: scheme.secondaryContainer.withValues(alpha: .4),
            border: const BorderDirectional(start: BorderSide(color: Color(0xFFF2A93B), width: 4)),
          ),
          child: text,
        ));
    }
  }

  /// A paragraph, list item or cell: running text, with any code block it
  /// holds set below it.
  Widget _content(BuildContext context, HelpNode node) {
    final blocks = [for (final n in node.elements) if (n.tag == 'pre') n];
    final spans = <InlineSpan>[];
    void add(HelpNode n, TextStyle style) {
      if (n.tag == 'pre') return;
      if (n.tag == null) {
        spans.add(TextSpan(text: n.text, style: style));
        return;
      }
      if (n.tag == 'code') {
        // Isolated, so an address keeps its order inside Arabic text.
        spans.add(TextSpan(text: '\u2066${n.text}\u2069', style: style.copyWith(fontWeight: FontWeight.w600)));
        return;
      }
      final next = switch (n.tag) {
        'strong' || 'th' => style.copyWith(fontWeight: FontWeight.bold),
        'em' => style.copyWith(fontStyle: FontStyle.italic),
        _ => style,
      };
      for (final c in n.children) {
        add(c, next);
      }
    }

    add(node, const TextStyle());
    final text = Text.rich(TextSpan(children: spans));
    if (blocks.isEmpty) return text;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      text,
      const SizedBox(height: 6),
      for (final b in blocks) _block(context, b),
    ]);
  }
}

class HelpNode {
  /// Null for a run of text.
  final String? tag;
  final String _text;
  final String? cssClass;
  final String? id;
  final List<HelpNode> children = [];

  HelpNode(this.tag, {String text = '', this.cssClass, this.id}) : _text = text;

  String get text => tag == null ? _text : children.map((c) => c.text).join();

  Iterable<HelpNode> get elements => children.where((c) => c.tag != null);
}

class HelpSection {
  final String id;
  final String heading;
  final HelpNode body;
  const HelpSection(this.id, this.heading, this.body);
}

class HelpDoc {
  final String title;
  final String intro;
  final List<HelpSection> sections;
  const HelpDoc(this.title, this.intro, this.sections);

  static final _token = RegExp(r'<(/?)([a-z0-9]+)([^>]*)>|[^<]+');
  static String? _attribute(String attributes, String name) =>
      RegExp('$name="([^"]*)"').firstMatch(attributes)?.group(1);

  static String _unescape(String s) =>
      s.replaceAll('&lt;', '<').replaceAll('&gt;', '>').replaceAll('&quot;', '"').replaceAll('&amp;', '&');

  static HelpDoc parse(String html) {
    final body = html.substring(html.indexOf('<body>') + 6, html.indexOf('</body>'));
    final root = HelpNode('body');
    final open = [root];
    for (final m in _token.allMatches(body)) {
      final tag = m.group(2);
      if (tag == null) {
        // Line breaks in the source are only layout, except in a code block.
        var text = _unescape(m.group(0)!);
        if (!open.any((n) => n.tag == 'pre')) text = text.replaceAll(RegExp(r'\s+'), ' ');
        open.last.children.add(HelpNode(null, text: text));
      } else if (m.group(1) == '/') {
        final at = open.lastIndexWhere((n) => n.tag == tag);
        if (at > 0) open.removeRange(at, open.length);
      } else {
        final attributes = m.group(3)!;
        final node = HelpNode(tag,
            cssClass: _attribute(attributes, 'class'), id: _attribute(attributes, 'id'));
        open.last.children.add(node);
        open.add(node);
      }
    }
    HelpNode? first(HelpNode n, String tag) => n.elements.where((c) => c.tag == tag).firstOrNull;
    return HelpDoc(
      first(root, 'h1')?.text ?? '',
      first(root, 'p')?.text ?? '',
      [
        for (final s in root.elements.where((n) => n.tag == 'section'))
          HelpSection(
            s.id ?? '',
            first(s, 'h2')?.text ?? '',
            HelpNode('div')..children.addAll(s.children.where((c) => c.tag != 'h2')),
          ),
      ],
    );
  }
}
