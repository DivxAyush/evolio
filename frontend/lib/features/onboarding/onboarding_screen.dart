import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/constants/app_constants.dart';
import '../../core/theme/evolio_colors.dart';
import '../../shared/providers/auth_provider.dart';
import '../../shared/widgets/app_buttons.dart';
import '../../shared/widgets/evolio_logo.dart';

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final PageController _controller = PageController(viewportFraction: 0.90);
  int _pageIndex = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _finish() async {
    await ref.read(authProvider.notifier).completeOnboarding();
    if (!mounted) return;
    context.go('/login');
  }

  void _next() {
    if (_pageIndex < 2) {
      _controller.nextPage(
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
      );
    } else {
      _finish();
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;

    final pages = [
      (
        title: 'Build your better self.',
        description:
            'Create meaningful goals and turn them into simple daily actions.',
        visual: const _OnboardingPlanVisual(),
      ),
      (
        title: 'Small actions. Real progress.',
        description:
            'Follow your personal plans and build better daily habits.',
        visual: const _OnboardingTasksVisual(),
      ),
      (
        title: 'Make every day count.',
        description:
            'See your consistency grow through your achievement calendar.',
        visual: const _OnboardingCalendarVisual(),
      ),
    ];

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const EvolioLogo(size: 36),
                  TextButton(
                    onPressed: _finish,
                    child: Text(
                      'Skip',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            color: colors.secondaryText,
                            fontWeight: FontWeight.w600,
                          ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: PageView.builder(
                controller: _controller,
                itemCount: pages.length,
                onPageChanged: (index) => setState(() => _pageIndex = index),
                itemBuilder: (context, index) {
                  final page = pages[index];
                  return AnimatedBuilder(
                    animation: _controller,
                    builder: (context, child) {
                      double scale = 1.0;
                      double opacity = 1.0;
                      if (_controller.hasClients &&
                          _controller.position.haveDimensions) {
                        final currentPage =
                            _controller.page ?? _pageIndex.toDouble();
                        final delta = (currentPage - index).abs().clamp(0.0, 1.0);
                        scale = 1.0 - (delta * 0.05);
                        opacity = 1.0 - (delta * 0.32);
                      } else if (index != _pageIndex) {
                        scale = 0.95;
                        opacity = 0.68;
                      }
                      return Transform.scale(
                        scale: scale,
                        child: Opacity(opacity: opacity, child: child),
                      );
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 12,
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Expanded(
                            child: Center(child: page.visual),
                          ),
                          const SizedBox(height: 28),
                          Text(
                            page.title,
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.headlineMedium,
                          ),
                          const SizedBox(height: 12),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            child: Text(
                              page.description,
                              textAlign: TextAlign.center,
                              style: Theme.of(context)
                                  .textTheme
                                  .bodyMedium
                                  ?.copyWith(
                                    color: colors.secondaryText,
                                    height: 1.45,
                                  ),
                            ),
                          ),
                          const SizedBox(height: 20),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(3, (index) {
                      final active = index == _pageIndex;
                      return AnimatedContainer(
                        duration: const Duration(milliseconds: 220),
                        margin: const EdgeInsets.symmetric(horizontal: 5),
                        width: active ? 26 : 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: active ? colors.accent : colors.border,
                          borderRadius: BorderRadius.circular(999),
                        ),
                      );
                    }),
                  ),
                  const SizedBox(height: 22),
                  PrimaryButton(
                    label: _pageIndex == 2 ? 'Get Started' : 'Continue',
                    onPressed: _next,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OnboardingPlanVisual extends StatelessWidget {
  const _OnboardingPlanVisual();

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: colors.progressCard,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: colors.accent,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              AppConstants.philosophy,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: colors.accentText,
                    fontWeight: FontWeight.w600,
                  ),
            ),
          ),
          const SizedBox(height: 18),
          Text(
            '30 Days Better Self',
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  color: colors.progressCardText,
                ),
          ),
          const SizedBox(height: 6),
          Text(
            'Nutrition · Study · Hydration · Reading',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: colors.progressCardText.withValues(alpha: 0.72),
                ),
          ),
          const SizedBox(height: 20),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: const [
              _MiniTag(icon: LucideIcons.utensils, label: 'Food'),
              _MiniTag(icon: LucideIcons.target, label: 'Daily Habit'),
              _MiniTag(icon: LucideIcons.bell, label: 'Reminders'),
            ],
          ),
        ],
      ),
    );
  }
}

class _MiniTag extends StatelessWidget {
  const _MiniTag({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: colors.progressCardText.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            size: 13,
            color: colors.isDark ? EvolioColors.limeGreen : colors.accent,
          ),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              color: colors.progressCardText,
              fontSize: 11.5,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

class _OnboardingTasksVisual extends StatelessWidget {
  const _OnboardingTasksVisual();

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    final sample = [
      (name: 'Boiled Eggs', detail: '5 eggs · High Protein', done: true, icon: LucideIcons.utensils),
      (name: 'Read a Book', detail: '10 pages daily · Growth', done: true, icon: LucideIcons.target),
      (name: 'Drink Water', detail: '3 litres · Hydration', done: false, icon: LucideIcons.target),
    ];

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: sample.map((item) {
        return Container(
          margin: const EdgeInsets.only(bottom: 14),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: colors.border),
          ),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: colors.neutralCalendar,
                  borderRadius: BorderRadius.circular(12),
                ),
                alignment: Alignment.center,
                child: Icon(item.icon, size: 19, color: colors.secondaryText),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(item.name, style: Theme.of(context).textTheme.titleMedium),
                    Text(item.detail, style: Theme.of(context).textTheme.bodySmall),
                  ],
                ),
              ),
              Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: item.done ? colors.success.withValues(alpha: 0.14) : Colors.transparent,
                  border: Border.all(
                    color: item.done ? colors.success : colors.mutedText,
                    width: 1.5,
                  ),
                ),
                child: item.done
                    ? Icon(LucideIcons.check, size: 14, color: colors.success)
                    : null,
              ),
            ],
          ),
        );
      }).toList(),
    );
  }
}

class _OnboardingCalendarVisual extends StatelessWidget {
  const _OnboardingCalendarVisual();

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    final states = [
      'G', 'G', 'R', 'G', 'G', 'G', 'R',
      'R', 'G', 'G', 'G', 'G', 'N', 'T',
    ];

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Achievement Calendar', style: Theme.of(context).textTheme.titleMedium),
              Text(
                '75% rate',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: colors.success,
                      fontWeight: FontWeight.w600,
                    ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: states.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 7,
              crossAxisSpacing: 6,
              mainAxisSpacing: 6,
            ),
            itemBuilder: (context, i) {
              final st = states[i];
              Color bg = colors.neutralCalendar;
              Color fg = colors.primaryText;
              if (st == 'G') {
                bg = colors.isDark ? colors.accent : colors.success;
                fg = colors.accentText;
              } else if (st == 'R') {
                bg = colors.failure;
                fg = Colors.white;
              }
              return Container(
                decoration: BoxDecoration(
                  color: bg,
                  borderRadius: BorderRadius.circular(8),
                  border: st == 'T'
                      ? Border.all(color: colors.primaryText, width: 1.5)
                      : null,
                ),
                alignment: Alignment.center,
                child: Text(
                  '${i + 1}',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: fg,
                        fontWeight: FontWeight.w600,
                      ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}
