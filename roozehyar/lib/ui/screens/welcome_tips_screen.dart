import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/ui/theme.dart';
import '../../domain/welcome/welcome_tip.dart';
import '../motion.dart';
import '../widgets/common.dart';

/// Presents the pair already selected for this app entry. Selection, lifecycle
/// and the one-shot welcome sound are owned by the app's entry coordinator.
class WelcomeTipsScreen extends StatelessWidget {
  const WelcomeTipsScreen({
    super.key,
    required this.pair,
    required this.onContinue,
  });

  final WelcomeTipPair pair;
  final VoidCallback onContinue;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      key: const ValueKey('welcome-tips-screen'),
      appBar: AppBar(
        automaticallyImplyLeading: false,
        toolbarHeight: 66,
        leading: const ExcludeSemantics(child: Icon(Icons.spa_outlined)),
        title: const Text('فستینو'),
        centerTitle: true,
        actions: const [
          ExcludeSemantics(
            child: Padding(
              padding: EdgeInsetsDirectional.only(end: 18),
              child: Icon(Icons.wb_sunny_outlined, size: 23),
            ),
          ),
        ],
      ),
      body: ConceptBackdrop(
        sceneAsset: 'page_scene_wellbeing',
        decorationAsset: 'page_decor_wellbeing',
        child: ListView(
          key: const ValueKey('welcome-tips-scroll'),
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 26),
          children: [
            const FadeSlideIn(child: _WelcomeGarden()),
            const SizedBox(height: 18),
            FadeSlideIn(
              index: 1,
              child: _TipCard(
                key: const ValueKey('welcome-motivation-card'),
                title: 'یک یادآوری مهربانانه',
                subtitle: 'برای حال بهترت',
                icon: Icons.favorite_border_rounded,
                accent: scheme.primary,
                text: pair.motivation.text,
                textKey: const ValueKey('welcome-motivation-text'),
              ),
            ),
            const SizedBox(height: 14),
            FadeSlideIn(
              index: 2,
              child: _TipCard(
                key: const ValueKey('welcome-science-card'),
                title: 'یک نکته برای تغذیه و سلامت',
                subtitle: 'کوتاه، روشن و با منبع',
                icon: Icons.lightbulb_outline_rounded,
                accent: scheme.secondary,
                text: pair.science.text,
                textKey: const ValueKey('welcome-science-text'),
                footer: TextButton.icon(
                  key: const ValueKey('welcome-science-source'),
                  style: TextButton.styleFrom(
                    foregroundColor: scheme.secondary,
                    alignment: AlignmentDirectional.centerStart,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                  onPressed: () => _showSource(context),
                  icon: const Icon(Icons.link_rounded, size: 19),
                  label: Text(
                    'منبع علمی · ${pair.source.titleFa}',
                    style: const TextStyle(fontSize: 12, height: 1.8),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 20),
            const _GardenOrnament(),
          ],
        ),
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: scheme.surface,
          border: Border(
            top: BorderSide(color: scheme.outline.withValues(alpha: 0.18)),
          ),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
            child: Center(
              heightFactor: 1,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 728),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    key: const ValueKey('welcome-continue'),
                    onPressed: onContinue,
                    icon: const Icon(Icons.arrow_back_rounded, size: 22),
                    label: const Text(
                      'بزن بریم',
                      semanticsLabel: 'بزن بریم؛ شروع روز من',
                      style: TextStyle(fontSize: 18),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _showSource(BuildContext context) => showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      key: const ValueKey('welcome-source-dialog'),
      title: const Text('منبع این نکته'),
      content: SizedBox(
        width: double.maxFinite,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SelectableText(
                pair.source.titleFa,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  height: 1.8,
                ),
              ),
              const SizedBox(height: 12),
              SelectableText(
                pair.source.url,
                key: const ValueKey('welcome-source-url'),
                textDirection: TextDirection.ltr,
                style: const TextStyle(fontSize: 12, height: 1.8),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext),
          child: const Text('بستن'),
        ),
        FilledButton.icon(
          key: const ValueKey('welcome-copy-source'),
          onPressed: () async {
            try {
              await Clipboard.setData(ClipboardData(text: pair.source.url));
              if (!dialogContext.mounted) return;
              Navigator.pop(dialogContext);
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('پیوند منبع کپی شد.')),
                );
              }
            } on PlatformException {
              if (dialogContext.mounted) {
                ScaffoldMessenger.of(dialogContext).showSnackBar(
                  const SnackBar(content: Text('پیوند را لمس و کپی کن.')),
                );
              }
            }
          },
          icon: const Icon(Icons.copy_outlined, size: 18),
          label: const Text('کپی پیوند'),
        ),
      ],
    ),
  );
}

class _WelcomeGarden extends StatelessWidget {
  const _WelcomeGarden();

  @override
  Widget build(BuildContext context) => Container(
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(28),
      border: Border.all(color: AppTheme.goldLight.withValues(alpha: 0.7)),
      gradient: const LinearGradient(
        colors: [Color(0xFF164E40), Color(0xFF0A352C)],
        begin: Alignment.topRight,
        end: Alignment.bottomLeft,
      ),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AspectRatio(
          aspectRatio: 2.2,
          child: Stack(
            fit: StackFit.expand,
            children: [
              const AppImage(
                'persian_wellbeing_tea_v1',
                fit: BoxFit.cover,
                alignment: Alignment(0, -0.1),
                cacheWidth: 1200,
              ),
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Colors.transparent, Color(0x660A352C)],
                  ),
                ),
              ),
              PositionedDirectional(
                top: 12,
                start: 12,
                child: ExcludeSemantics(
                  child: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xE6164E40),
                      shape: BoxShape.circle,
                      border: Border.all(color: AppTheme.goldLight),
                    ),
                    child: const Icon(
                      Icons.eco_outlined,
                      color: AppTheme.goldLight,
                      size: 25,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                header: true,
                child: const Text(
                  'خوش اومدی،\nیک شروع آرام برای تو',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 23,
                    height: 1.6,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(height: 7),
              const Text(
                'قبل از شروع، دو نکته کوچک با هم بخوانیم.',
                style: TextStyle(
                  color: Color(0xFFF0EACF),
                  fontSize: 13,
                  height: 1.8,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _TipCard extends StatelessWidget {
  const _TipCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.accent,
    required this.text,
    required this.textKey,
    this.footer,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final Color accent;
  final String text;
  final Key textKey;
  final Widget? footer;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(19),
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surface,
      borderRadius: BorderRadius.circular(24),
      border: Border.all(color: accent.withValues(alpha: 0.22)),
      boxShadow: [
        BoxShadow(
          color: accent.withValues(alpha: 0.04),
          blurRadius: 18,
          offset: const Offset(0, 5),
        ),
      ],
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ExcludeSemantics(
              child: Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(icon, size: 23, color: accent),
              ),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Semantics(
                    header: true,
                    child: Text(
                      title,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                        height: 1.7,
                        color: accent,
                      ),
                    ),
                  ),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 11,
                      height: 1.7,
                      color: AppTheme.secondaryText(context),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Text(
          text,
          key: textKey,
          style: const TextStyle(
            fontSize: 18,
            height: 1.9,
            fontWeight: FontWeight.w500,
          ),
        ),
        if (footer != null) ...[
          const SizedBox(height: 10),
          Divider(color: accent.withValues(alpha: 0.13)),
          footer!,
        ],
      ],
    ),
  );
}

class _GardenOrnament extends StatelessWidget {
  const _GardenOrnament();

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(
          Icons.eco_outlined,
          size: 17,
          color: AppTheme.tertiaryText(context),
        ),
        const SizedBox(width: 10),
        Container(width: 26, height: 1, color: AppTheme.goldLight),
        const SizedBox(width: 10),
        const Icon(
          Icons.favorite_outline_rounded,
          size: 16,
          color: AppTheme.gold,
        ),
        const SizedBox(width: 10),
        Container(width: 26, height: 1, color: AppTheme.goldLight),
        const SizedBox(width: 10),
        Icon(
          Icons.eco_outlined,
          size: 17,
          color: AppTheme.tertiaryText(context),
        ),
      ],
    ),
  );
}
