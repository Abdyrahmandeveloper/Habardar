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
                        child: SelectableText(
                          text,
                          style: AppTextStyles.bodyMd(
                            color: palette.onSurface,
                          ).copyWith(height: 1.5),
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
