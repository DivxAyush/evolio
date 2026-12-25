import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/validators/form_validators.dart';
import '../../../shared/providers/auth_provider.dart';
import '../../../shared/widgets/app_text_fields.dart';
import 'widgets/auth_surface_widgets.dart';
import 'widgets/login_hero_carousel.dart';

class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen>
    with WidgetsBindingObserver {
  final _step1FormKey = GlobalKey<FormState>();
  final _step2FormKey = GlobalKey<FormState>();
  final _scrollController = ScrollController();

  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();
  final _heightController = TextEditingController();
  final _weightController = TextEditingController();

  final _nameFocus = FocusNode();
  final _emailFocus = FocusNode();
  final _passwordFocus = FocusNode();
  final _confirmFocus = FocusNode();
  final _heightFocus = FocusNode();
  final _weightFocus = FocusNode();

  int _step = 0; // 0 = Step 1 (Account), 1 = Step 2 (Fitness profile)
  String _fitnessGoal = 'GAIN';
  bool _obscurePassword = true;
  bool _obscureConfirm = true;
  bool _submittingLocal = false;
  bool _appActive = true;
  String? _formError;
  Map<String, String> _fieldErrors = {};

  static const _statusBarStyle = SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
    statusBarBrightness: Brightness.dark,
    systemNavigationBarColor: Color(0xFF0B0C0C),
    systemNavigationBarIconBrightness: Brightness.light,
  );

  static const Set<String> _step1ServerFields = {
    'fullName',
    'email',
    'password',
    'confirmPassword',
  };

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    for (final fn in [
      _nameFocus,
      _emailFocus,
      _passwordFocus,
      _confirmFocus,
      _heightFocus,
      _weightFocus,
    ]) {
      fn.addListener(_onFocusChange);
    }
  }

  void _onFocusChange() {
    if (mounted) setState(() {});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final nextActive = state == AppLifecycleState.resumed;
    if (nextActive != _appActive && mounted) {
      setState(() => _appActive = nextActive);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _scrollController.dispose();
    for (final fn in [
      _nameFocus,
      _emailFocus,
      _passwordFocus,
      _confirmFocus,
      _heightFocus,
      _weightFocus,
    ]) {
      fn.removeListener(_onFocusChange);
      fn.dispose();
    }
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    _heightController.dispose();
    _weightController.dispose();
    super.dispose();
  }

  void _scrollToTop() {
    if (_scrollController.hasClients && _scrollController.offset > 0) {
      _scrollController.jumpTo(0);
    }
  }

  void _handleBack() {
    if (ref.read(authProvider).isSubmitting) return;
    FocusScope.of(context).unfocus();
    if (_step == 1) {
      setState(() {
        _step = 0;
        _formError = null;
      });
      _scrollToTop();
    } else {
      context.go('/login');
    }
  }

  void _continueToStep2() {
    FocusScope.of(context).unfocus();
    setState(() {
      _formError = null;
      _fieldErrors = {};
    });

    if (!_step1FormKey.currentState!.validate()) return;

    setState(() => _step = 1);
    _scrollToTop();
  }

  Future<void> _submit() async {
    if (_submittingLocal || ref.read(authProvider).isSubmitting) return;

    FocusScope.of(context).unfocus();
    setState(() {
      _formError = null;
      _fieldErrors = {};
    });

    if (!_step2FormKey.currentState!.validate()) return;

    setState(() => _submittingLocal = true);
    String? timezone;
    try {
      try {
        timezone = await FlutterTimezone.getLocalTimezone().timeout(
          const Duration(milliseconds: 800),
        );
      } catch (_) {}

      final h = double.tryParse(_heightController.text.trim());
      final w = double.tryParse(_weightController.text.trim());
      await ref.read(authProvider.notifier).register(
            fullName: _nameController.text,
            email: _emailController.text,
            password: _passwordController.text,
            confirmPassword: _confirmController.text,
            timezone: timezone,
            heightCm: h,
            weightKg: w,
            fitnessGoal: (h != null && w != null) ? _fitnessGoal : null,
          );
      if (!mounted) return;
      context.go('/home');
    } on ValidationAppException catch (e) {
      if (!mounted) return;
      final hasStep1Error =
          e.fieldErrors.keys.any(_step1ServerFields.contains);
      setState(() {
        _formError = e.message;
        _fieldErrors = e.fieldErrors;
        if (hasStep1Error) _step = 0;
      });
    } on AppException catch (e) {
      if (!mounted) return;
      setState(() => _formError = e.message);
    } catch (_) {
      if (!mounted) return;
      setState(() => _formError = 'Unable to create account. Please try again.');
    } finally {
      if (mounted) {
        setState(() => _submittingLocal = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authProvider);
    final mq = MediaQuery.of(context);
    final screenHeight = mq.size.height;
    final screenWidth = mq.size.width;
    final safeTop = mq.padding.top;
    final safeBottom = mq.padding.bottom;
    final keyboardVisible = mq.viewInsets.bottom > 0;
    final reduceMotion = mq.disableAnimations || mq.accessibleNavigation;
    final isRouteCurrent = ModalRoute.of(context)?.isCurrent ?? true;

    final isSubmitting = _submittingLocal || authState.isSubmitting;
    final hasInputFocus = _nameFocus.hasFocus ||
        _emailFocus.hasFocus ||
        _passwordFocus.hasFocus ||
        _confirmFocus.hasFocus ||
        _heightFocus.hasFocus ||
        _weightFocus.hasFocus;
    final autoplayPaused = !_appActive ||
        !isRouteCurrent ||
        hasInputFocus ||
        keyboardVisible ||
        isSubmitting;

    final isCompactScreen = screenHeight <= 700 || screenWidth <= 340;
    // Balanced hero height so Step 1's 4 inputs and Step 2's goal cards fit
    // cleanly inside typical 390x844 viewports without clipping or scrolling.
    final double expandedHeroHeight = (screenHeight *
            (isCompactScreen ? 0.30 : 0.335))
        .clamp(safeTop + 150.0, math.max(safeTop + 160.0, screenHeight * 0.36));
    final double collapsedHeroHeight = safeTop + (isCompactScreen ? 52.0 : 62.0);
    final double heroHeight =
        keyboardVisible ? collapsedHeroHeight : expandedHeroHeight;

    final topRadius = isCompactScreen ? 28.0 : 32.0;
    final horizontalPad = isCompactScreen ? 20.0 : 22.0;
    final topPad = isCompactScreen ? 14.0 : 18.0;
    final bottomPad = math.max(
      (keyboardVisible ? 16.0 : safeBottom) + 4.0,
      isCompactScreen ? 12.0 : 14.0,
    );

    return PopScope(
      canPop: _step == 0 && !isSubmitting,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          _handleBack();
        }
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: _statusBarStyle,
        child: Scaffold(
          backgroundColor: const Color(0xFF090A0A),
          resizeToAvoidBottomInset: true,
          body: LayoutBuilder(
            builder: (context, constraints) {
              final viewportHeight = constraints.maxHeight;
              final minPanelHeight = math.max(0.0, viewportHeight - heroHeight);

              return SingleChildScrollView(
                controller: _scrollController,
                physics: const ClampingScrollPhysics(),
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: viewportHeight),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      LoginHeroCarousel(
                        height: heroHeight,
                        safeTop: safeTop,
                        collapsed: keyboardVisible,
                        autoplayPaused: autoplayPaused,
                        reduceMotion: reduceMotion,
                        showFeatureStrip: false,
                        showMountainElevationLabel: false,
                        targetSlideIndex: _step == 0 ? 0 : 2,
                        leadingAction: Semantics(
                          button: true,
                          label: _step == 1
                              ? 'Back to Step 1'
                              : 'Back to Sign In',
                          child: Material(
                            color: Colors.transparent,
                            child: InkWell(
                              borderRadius: BorderRadius.circular(20),
                              onTap: isSubmitting ? null : _handleBack,
                              child: const SizedBox(
                                width: 40,
                                height: 40,
                                child: Icon(
                                  LucideIcons.chevronLeft,
                                  size: 22,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      AuthBottomPanel(
                        minHeight: minPanelHeight,
                        topRadius: topRadius,
                        padding: EdgeInsets.fromLTRB(
                          horizontalPad,
                          topPad,
                          horizontalPad,
                          bottomPad,
                        ),
                        child: AutofillGroup(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              _StepProgressBar(
                                step: _step,
                                compact: isCompactScreen,
                              ),
                              SizedBox(height: isCompactScreen ? 8 : 10),
                              if (_step == 0)
                                _buildStep1(
                                  context,
                                  compact: isCompactScreen,
                                  isSubmitting: isSubmitting,
                                )
                              else
                                _buildStep2(
                                  context,
                                  compact: isCompactScreen,
                                  isSubmitting: isSubmitting,
                                ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildStep1(
    BuildContext context, {
    required bool compact,
    required bool isSubmitting,
  }) {
    return Form(
      key: _step1FormKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          AuthPanelHeading(
            title: 'Create your account',
            subtitle: 'Set up your Evolio account to get started.',
            titleSize: compact ? 25.0 : 28.0,
            subtitleSize: compact ? 13.0 : 14.0,
          ),
          SizedBox(height: compact ? 10 : 13),
          if (_formError != null) ...[
            FieldError(message: _formError!),
            const SizedBox(height: 10),
          ],
          AuthFieldLabel('Full name', compact: compact),
          const SizedBox(height: 4),
          AuthTextFormField(
            controller: _nameController,
            focusNode: _nameFocus,
            hintText: 'Your full name',
            prefixIcon: LucideIcons.user,
            textInputAction: TextInputAction.next,
            autofillHints: const [AutofillHints.name],
            validator: FormValidators.fullName,
            errorText: _fieldErrors['fullName'],
            enabled: !isSubmitting,
            compact: true,
            onFieldSubmitted: (_) =>
                FocusScope.of(context).requestFocus(_emailFocus),
          ),
          SizedBox(height: compact ? 8 : 10),
          AuthFieldLabel('Email address', compact: compact),
          const SizedBox(height: 4),
          AuthTextFormField(
            controller: _emailController,
            focusNode: _emailFocus,
            hintText: 'you@example.com',
            prefixIcon: LucideIcons.mail,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.next,
            autofillHints: const [AutofillHints.email],
            validator: FormValidators.email,
            errorText: _fieldErrors['email'],
            enabled: !isSubmitting,
            compact: true,
            onFieldSubmitted: (_) =>
                FocusScope.of(context).requestFocus(_passwordFocus),
          ),
          SizedBox(height: compact ? 8 : 10),
          AuthFieldLabel('Password', compact: compact),
          const SizedBox(height: 4),
          AuthTextFormField(
            controller: _passwordController,
            focusNode: _passwordFocus,
            hintText: '••••••••',
            prefixIcon: LucideIcons.lock,
            obscureText: _obscurePassword,
            textInputAction: TextInputAction.next,
            autofillHints: const [AutofillHints.newPassword],
            validator: FormValidators.newPassword,
            errorText: _fieldErrors['password'],
            enabled: !isSubmitting,
            compact: true,
            onFieldSubmitted: (_) =>
                FocusScope.of(context).requestFocus(_confirmFocus),
            suffixIcon: IconButton(
              onPressed: isSubmitting
                  ? null
                  : () => setState(() => _obscurePassword = !_obscurePassword),
              icon: Icon(
                _obscurePassword ? LucideIcons.eye : LucideIcons.eyeOff,
                size: 18.5,
                color: const Color(0xFFD8DBD8),
              ),
              tooltip: _obscurePassword ? 'Show password' : 'Hide password',
            ),
          ),
          SizedBox(height: compact ? 8 : 10),
          AuthFieldLabel('Confirm password', compact: compact),
          const SizedBox(height: 4),
          AuthTextFormField(
            controller: _confirmController,
            focusNode: _confirmFocus,
            hintText: '••••••••',
            prefixIcon: LucideIcons.lock,
            obscureText: _obscureConfirm,
            textInputAction: TextInputAction.done,
            autofillHints: const [AutofillHints.newPassword],
            validator: (v) =>
                FormValidators.confirmPassword(v, _passwordController.text),
            errorText: _fieldErrors['confirmPassword'],
            enabled: !isSubmitting,
            compact: true,
            onFieldSubmitted: (_) => _continueToStep2(),
            suffixIcon: IconButton(
              onPressed: isSubmitting
                  ? null
                  : () => setState(() => _obscureConfirm = !_obscureConfirm),
              icon: Icon(
                _obscureConfirm ? LucideIcons.eye : LucideIcons.eyeOff,
                size: 18.5,
                color: const Color(0xFFD8DBD8),
              ),
              tooltip: _obscureConfirm ? 'Show password' : 'Hide password',
            ),
          ),
          SizedBox(height: compact ? 13 : 16),
          AuthPrimaryButton(
            label: 'Continue',
            isLoading: false,
            onPressed: _continueToStep2,
            compact: compact,
          ),
          SizedBox(height: compact ? 10 : 12),
          AuthFooterPrompt(
            prompt: 'Already have an account?',
            actionLabel: 'Sign In',
            compact: compact,
            onTap: isSubmitting ? null : () => context.go('/login'),
          ),
        ],
      ),
    );
  }

  Widget _buildStep2(
    BuildContext context, {
    required bool compact,
    required bool isSubmitting,
  }) {
    return Form(
      key: _step2FormKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          AuthPanelHeading(
            title: 'Your fitness profile',
            subtitle: 'Help us personalize your fitness journey.',
            titleSize: compact ? 25.0 : 28.0,
            subtitleSize: compact ? 13.0 : 14.0,
          ),
          SizedBox(height: compact ? 12 : 15),
          if (_formError != null) ...[
            FieldError(message: _formError!),
            const SizedBox(height: 10),
          ],
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AuthFieldLabel('Height (cm)', compact: compact),
                    const SizedBox(height: 5),
                    AuthTextFormField(
                      controller: _heightController,
                      focusNode: _heightFocus,
                      hintText: '175',
                      prefixIcon: LucideIcons.ruler,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      textInputAction: TextInputAction.next,
                      enabled: !isSubmitting,
                      compact: compact,
                      onFieldSubmitted: (_) =>
                          FocusScope.of(context).requestFocus(_weightFocus),
                      validator: (v) {
                        final t = (v ?? '').trim();
                        if (t.isEmpty) return null;
                        final n = double.tryParse(t);
                        if (n == null || n < 80 || n > 260) {
                          return '80–260 cm';
                        }
                        return null;
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AuthFieldLabel('Weight (kg)', compact: compact),
                    const SizedBox(height: 5),
                    AuthTextFormField(
                      controller: _weightController,
                      focusNode: _weightFocus,
                      hintText: '70',
                      prefixIcon: LucideIcons.scale,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      textInputAction: TextInputAction.done,
                      enabled: !isSubmitting,
                      compact: compact,
                      validator: (v) {
                        final t = (v ?? '').trim();
                        if (t.isEmpty) return null;
                        final n = double.tryParse(t);
                        if (n == null || n < 25 || n > 350) {
                          return '25–350 kg';
                        }
                        return null;
                      },
                    ),
                  ],
                ),
              ),
            ],
          ),
          SizedBox(height: compact ? 12 : 16),
          AuthFieldLabel('Your goal', compact: compact),
          const SizedBox(height: 7),
          _GoalRadioCard(
            label: 'Weight Gain',
            icon: LucideIcons.trendingUp,
            selected: _fitnessGoal == 'GAIN',
            compact: compact,
            onTap: isSubmitting
                ? null
                : () => setState(() => _fitnessGoal = 'GAIN'),
          ),
          const SizedBox(height: 8),
          _GoalRadioCard(
            label: 'Weight Loss',
            icon: LucideIcons.trendingDown,
            selected: _fitnessGoal == 'LOSS',
            compact: compact,
            onTap: isSubmitting
                ? null
                : () => setState(() => _fitnessGoal = 'LOSS'),
          ),
          const SizedBox(height: 8),
          _GoalRadioCard(
            label: 'Maintain',
            icon: LucideIcons.arrowRight,
            selected: _fitnessGoal == 'MAINTAIN',
            compact: compact,
            onTap: isSubmitting
                ? null
                : () => setState(() => _fitnessGoal = 'MAINTAIN'),
          ),
          SizedBox(height: compact ? 14 : 18),
          AuthPrimaryButton(
            label: 'Create Account',
            isLoading: isSubmitting,
            onPressed: _submit,
            compact: compact,
          ),
          SizedBox(height: compact ? 10 : 12),
          AuthFooterPrompt(
            prompt: 'Already have an account?',
            actionLabel: 'Sign In',
            compact: compact,
            onTap: isSubmitting ? null : () => context.go('/login'),
          ),
        ],
      ),
    );
  }
}

class _StepProgressBar extends StatelessWidget {
  const _StepProgressBar({required this.step, required this.compact});

  final int step;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(
          'Step ${step + 1} of 2',
          style: TextStyle(
            fontFamily: AppTheme.fontFamily,
            color: kLoginLime,
            fontSize: compact ? 12.0 : 12.5,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.1,
          ),
        ),
        const Spacer(),
        _StepSegment(active: true, compact: compact),
        const SizedBox(width: 6),
        _StepSegment(active: step >= 1, compact: compact),
      ],
    );
  }
}

class _StepSegment extends StatelessWidget {
  const _StepSegment({required this.active, required this.compact});

  final bool active;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      width: compact ? 26 : 30,
      height: 5,
      decoration: BoxDecoration(
        color: active ? kLoginLime : const Color(0xFF4A4D4B),
        borderRadius: BorderRadius.circular(9),
      ),
    );
  }
}

class _GoalRadioCard extends StatelessWidget {
  const _GoalRadioCard({
    required this.label,
    required this.icon,
    required this.selected,
    required this.compact,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final bool compact;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(14);
    final height = compact ? 46.0 : 50.0;

    return Semantics(
      inMutuallyExclusiveGroup: true,
      selected: selected,
      button: true,
      label: label,
      child: Material(
        color: selected ? const Color(0xFF17210D) : const Color(0xFF202121),
        borderRadius: radius,
        child: InkWell(
          borderRadius: radius,
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOutCubic,
            height: height,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              borderRadius: radius,
              border: Border.all(
                color: selected ? kLoginLime : const Color(0xFF393A39),
                width: selected ? 1.4 : 1.0,
              ),
            ),
            child: Row(
              children: [
                Icon(
                  icon,
                  size: 18.5,
                  color: selected ? kLoginLime : const Color(0xFFD8DBD8),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    label,
                    style: TextStyle(
                      fontFamily: AppTheme.fontFamily,
                      color: Colors.white,
                      fontSize: compact ? 14.0 : 14.5,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                    ),
                  ),
                ),
                _RadioCircle(selected: selected),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RadioCircle extends StatelessWidget {
  const _RadioCircle({required this.selected});

  final bool selected;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      width: 20,
      height: 20,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: selected ? kLoginLime : const Color(0xFF7B807D),
          width: 1.6,
        ),
      ),
      child: selected
          ? Center(
              child: Container(
                width: 10,
                height: 10,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  color: kLoginLime,
                ),
              ),
            )
          : null,
    );
  }
}
