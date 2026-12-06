import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_theme.dart';
import '../widgets/liquid_glass.dart';

/// Renders a bundled Markdown legal document as selectable plain text.
///
/// The same files live under `assets/legal/` so the store listing can point at
/// an identical public URL after they are published.
class LegalScreen extends StatelessWidget {
  const LegalScreen({
    super.key,
    required this.title,
    required this.assetPath,
  });

  final String title;
  final String assetPath;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Scaffold(
      backgroundColor: palette.surface,
      body: Stack(
        children: [
          const Positioned.fill(child: LiquidCanvasBackground()),
          SafeArea(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 8, 16, 8),
                  child: Row(
                    children: [
                      IconButton(
                        onPressed: () => Navigator.of(context).pop(),
                        icon: const Icon(Icons.arrow_back),
                      ),
                      Expanded(
                        child: Text(
                          title,
                          style: AppTextStyles.headlineTitleMd(
                            color: palette.onSurface,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: FutureBuilder<String>(
                    future: rootBundle.loadString(assetPath),
                    builder: (context, snapshot) {
                      if (snapshot.hasError) {
                        return Center(
                          child: Text(
                            'Tekst ýüklenip bilinmedi.',
                            style: AppTextStyles.bodyMd(
                              color: palette.onSurfaceVariant,
                            ),
                          ),
                        );
                      }
                      final text = snapshot.data;
                      if (text == null) {
                        return const Center(child: CircularProgressIndicator());
                      }
                      return SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
                        child: _MarkdownText(
                          text: text,
                          palette: palette,
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MarkdownText extends StatelessWidget {
  const _MarkdownText({required this.text, required this.palette});

  final String text;
  final AppPalette palette;

  @override
  Widget build(BuildContext context) {
    final baseStyle = AppTextStyles.bodyMd(
      color: palette.onSurface,
    ).copyWith(height: 1.5);

    final lines = text.split('\\n');
    final widgets = <Widget>[];
    final paragraph = <String>[];

    void flushParagraph() {
      if (paragraph.isEmpty) return;
      final content = paragraph.join(' ');
      widgets.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: SelectableText.rich(
            TextSpan(children: _inlineSpans(content, baseStyle)),
            style: baseStyle,
          ),
        ),
      );
      paragraph.clear();
    }

    for (final raw in lines) {
      final line = raw.trimRight();
      final trimmed = line.trim();
      if (trimmed.isEmpty) {
        flushParagraph();
        continue;
      }
      if (trimmed.startsWith('# ')) {
        flushParagraph();
        widgets.add(
          Padding(
            padding: const EdgeInsets.only(top: 12, bottom: 6),
            child: Text(
              trimmed.substring(2),
              style: AppTextStyles.headlineMd(color: palette.onSurface),
            ),
          ),
        );
      } else if (trimmed.startsWith('## ')) {
        flushParagraph();
        widgets.add(
          Padding(
            padding: const EdgeInsets.only(top: 10, bottom: 4),
            child: Text(
              trimmed.substring(3),
              style: AppTextStyles.headlineTitleMd(color: palette.onSurface),
            ),
          ),
        );
      } else if (trimmed.startsWith('### ')) {
        flushParagraph();
        widgets.add(
          Padding(
            padding: const EdgeInsets.only(top: 8, bottom: 4),
            child: Text(
              trimmed.substring(4),
              style: AppTextStyles.titleMd(color: palette.onSurface),
            ),
          ),
        );
      } else if (trimmed.startsWith('- ') || trimmed.startsWith('* ')) {
        flushParagraph();
        final bulletText = trimmed.substring(2);
        widgets.add(
          Padding(
            padding: const EdgeInsets.only(bottom: 4, left: 4),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('•  ', style: baseStyle),
                Expanded(
                  child: SelectableText.rich(
                    TextSpan(children: _inlineSpans(bulletText, baseStyle)),
                    style: baseStyle,
                  ),
                ),
              ],
            ),
          ),
        );
      } else if (RegExp(r'^\\d+\\. ').hasMatch(trimmed)) {
        flushParagraph();
        final match = RegExp(r'^(\\d+\\.)\\s*(.*)$').firstMatch(trimmed)!;
        widgets.add(
          Padding(
            padding: const EdgeInsets.only(bottom: 4, left: 4),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${match.group(1)}  ', style: baseStyle),
                Expanded(
                  child: SelectableText.rich(
                    TextSpan(
                      children: _inlineSpans(match.group(2)!, baseStyle),
                    ),
                    style: baseStyle,
                  ),
                ),
              ],
            ),
          ),
        );
      } else {
        paragraph.add(trimmed);
      }
    }
    flushParagraph();

    if (widgets.isEmpty) {
      widgets.add(SelectableText(text, style: baseStyle));
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: widgets,
    );
  }

  static List<InlineSpan> _inlineSpans(String text, TextStyle base) {
    final spans = <InlineSpan>[];
    final regex = RegExp(r'\\*\\*(.+?)\\*\\*|`(.+?)`|_(.+?)_');
    var last = 0;
    for (final match in regex.allMatches(text)) {
      if (match.start > last) {
        spans.add(TextSpan(text: text.substring(last, match.start), style: base));
      }
      if (match.group(1) != null) {
        spans.add(
          TextSpan(
            text: match.group(1),
            style: base.copyWith(fontWeight: FontWeight.bold),
          ),
        );
      } else if (match.group(2) != null) {
        spans.add(
          TextSpan(
            text: match.group(2),
            style: base.copyWith(
              fontFamily: 'monospace',
              backgroundColor: const Color(0x22000000),
            ),
          ),
        );
      } else if (match.group(3) != null) {
        spans.add(
          TextSpan(
            text: match.group(3),
            style: base.copyWith(fontStyle: FontStyle.italic),
          ),
        );
      }
      last = match.end;
    }
    if (last < text.length) {
      spans.add(TextSpan(text: text.substring(last), style: base));
    }
    if (spans.isEmpty) {
      spans.add(TextSpan(text: text, style: base));
    }
    return spans;
  }
}
