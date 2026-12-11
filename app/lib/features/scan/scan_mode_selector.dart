import 'package:flutter/material.dart';

import '../../i18n/app_localizations.dart';

enum ScanMode { text, image, video, email }

/// Keeps every input type reachable without scrolling or shortening its name.
class ScanModeSelector extends StatelessWidget {
  const ScanModeSelector({
    super.key,
    required this.selected,
    required this.onChanged,
  });

  final ScanMode selected;
  final ValueChanged<ScanMode>? onChanged;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final style = theme.textTheme.labelLarge!;
    final labels = {
      for (final mode in ScanMode.values) mode: t.t('scan.mode.${mode.name}'),
    };
    return Semantics(
      container: true,
      label: t.t('scan.mode.label'),
      child: LayoutBuilder(builder: (context, constraints) {
        const spacing = 8.0;
        var widestLabel = 0.0;
        for (final label in labels.values) {
          final painter = TextPainter(
            text: TextSpan(text: label, style: style),
            textDirection: Directionality.of(context),
            textScaler: MediaQuery.textScalerOf(context),
          )..layout();
          if (painter.width > widestLabel) widestLabel = painter.width;
          painter.dispose();
        }
        final columns =
            constraints.maxWidth >= (widestLabel + 24) * 4 + spacing * 3
                ? 4
                : constraints.maxWidth >= (widestLabel + 24) * 2 + spacing
                    ? 2
                    : 1;
        final width =
            (constraints.maxWidth - spacing * (columns - 1)) / columns;
        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: [
            for (final mode in ScanMode.values)
              SizedBox(
                width: width,
                child: Semantics(
                  selected: selected == mode,
                  child: OutlinedButton(
                    key: ValueKey('scan-mode-${mode.name}'),
                    onPressed:
                        onChanged == null ? null : () => onChanged!(mode),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 64),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 8),
                      foregroundColor: selected == mode
                          ? theme.colorScheme.primary
                          : theme.colorScheme.onSurface,
                      backgroundColor: selected == mode
                          ? theme.colorScheme.primary.withValues(alpha: .14)
                          : null,
                      side: BorderSide(
                          color: selected == mode
                              ? theme.colorScheme.primary
                              : theme.colorScheme.outline),
                      textStyle: style,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                            switch (mode) {
                              ScanMode.text => Icons.text_fields,
                              ScanMode.image => Icons.image_outlined,
                              ScanMode.video => Icons.video_library_outlined,
                              ScanMode.email => Icons.email_outlined,
                            },
                            size: 20),
                        const SizedBox(height: 4),
                        Text(labels[mode]!, textAlign: TextAlign.center),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        );
      }),
    );
  }
}
