import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Page MoodTrip : dégradé doré, en-tête et contenu défilant.
class MoodScaffold extends StatelessWidget {
  const MoodScaffold({
    super.key,
    required this.eyebrow,
    required this.title,
    required this.children,
    this.trailing,
  });

  final String eyebrow;
  final String title;
  final List<Widget> children;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final canPop = ModalRoute.of(context)?.canPop ?? false;
    return Scaffold(
      body: DecoratedBox(
        decoration: BoxDecoration(gradient: context.colors.background),
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                children: [
                  Row(
                    children: [
                      if (canPop) ...[
                        IconButton.filled(
                          tooltip: 'Retour',
                          style: IconButton.styleFrom(
                            backgroundColor: context.colors.card,
                            foregroundColor: context.colors.ink,
                          ),
                          onPressed: () => Navigator.maybePop(context),
                          icon: const Icon(Icons.arrow_back),
                        ),
                        const SizedBox(width: 12),
                      ],
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              eyebrow.toUpperCase(),
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.6,
                                color: context.colors.accent,
                              ),
                            ),
                            Text(
                              title,
                              style: Theme.of(context).textTheme.headlineSmall
                                  ?.copyWith(fontWeight: FontWeight.w700),
                            ),
                          ],
                        ),
                      ),
                      ?trailing,
                    ],
                  ),
                  const SizedBox(height: 20),
                  ...children,
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
