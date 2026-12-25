import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/validators/form_validators.dart';
import '../../../shared/providers/auth_provider.dart';
import '../../../shared/widgets/app_text_fields.dart';
import 'widgets/auth_surface_widgets.dart';
import 'widgets/login_hero_carousel.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen>
    with WidgetsBindingObserver {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _emailFocus = FocusNode();
  final _passwordFocus = FocusNode();

  bool _obscurePassword = true;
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

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _emailFocus.addListener(_onFocusChange);
    _passwordFocus.addListener(_onFocusChange);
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
    _emailFocus.removeListener(_onFocusChange);
    _passwordFocus.removeListener(_onFocusChange);
    _emailFocus.dispose();
    _passwordFocus.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (ref.read(authProvider).isSubmitting) return;

    FocusScope.of(context).unfocus();
    setState(() {
      _formError = null;
      _fieldErrors = {};
    });

    if (!_formKey.currentState!.validate()) return;

    try {
      await ref.read(authProvider.notifier).login(
            email: _emailController.text,
            password: _passwordController.text,
          );
      if (!mounted) return;
      context.go('/home');
    } on ValidationAppException catch (e) {
      if (!mounted) return;
      setState(() {
        _formError = e.message;
        _fieldErrors = e.fieldErrors;
      });
    } on AppException catch (e) {
      if (!mounted) return;
      setState(() => _formError = e.message);
    } catch (_) {
      if (!mounted) return;
      setState(() => _formError = 'Unable to sign in. Please try again.');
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

    final hasInputFocus = _emailFocus.hasFocus || _passwordFocus.hasFocus;
    final autoplayPaused = !_appActive ||
        !isRouteCurrent ||
        hasInputFocus ||
        keyboardVisible ||
        authState.isSubmitting;

    final isCompactScreen = screenHeight <= 700 || screenWidth <= 340;
    final double expandedHeroHeight = (screenHeight *
            (isCompactScreen ? 0.39 : 0.48))
        .clamp(safeTop + 196.0, math.max(safeTop + 210.0, screenHeight * 0.50));
    final double collapsedHeroHeight = safeTop + (isCompactScreen ? 52.0 : 62.0);
    final double heroHeight =
        keyboardVisible ? collapsedHeroHeight : expandedHeroHeight;

    final topRadius = isCompactScreen ? 28.0 : 32.0;
    final horizontalPad = isCompactScreen ? 20.0 : 22.0;
    final topPad = isCompactScreen ? 15.0 : 18.0;
    final bottomPad = math.max(
      (keyboardVisible ? 16.0 : safeBottom) + 4.0,
      isCompactScreen ? 12.0 : 14.0,
    );

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: _statusBarStyle,
      child: Scaffold(
        backgroundColor: const Color(0xFF090A0A),
        resizeToAvoidBottomInset: true,
        body: LayoutBuilder(
          builder: (context, constraints) {
            final viewportHeight = constraints.maxHeight;
            final minPanelHeight = math.max(0.0, viewportHeight - heroHeight);

            return SingleChildScrollView(
              physics: const ClampingScrollPhysics(),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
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
                        child: Form(
                          key: _formKey,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              AuthPanelHeading(
                                title: 'Welcome back',
                                subtitle:
                                    'Sign in to continue your daily plans.',
                                titleSize: isCompactScreen ? 27.0 : 30.0,
                                subtitleSize: isCompactScreen ? 13.5 : 14.5,
                              ),
                              SizedBox(height: isCompactScreen ? 10 : 14),
                              if (_formError != null) ...[
                                FieldError(message: _formError!),
                                const SizedBox(height: 10),
                              ],
                              AuthFieldLabel(
                                'Email address',
                                compact: isCompactScreen,
                              ),
                              const SizedBox(height: 5),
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
                                enabled: !authState.isSubmitting,
                                compact: isCompactScreen,
                                onFieldSubmitted: (_) {
                                  FocusScope.of(context)
                                      .requestFocus(_passwordFocus);
                                },
                              ),
                              SizedBox(height: isCompactScreen ? 10 : 11),
                              AuthFieldLabel(
                                'Password',
                                compact: isCompactScreen,
                              ),
                              const SizedBox(height: 5),
                              AuthTextFormField(
                                controller: _passwordController,
                                focusNode: _passwordFocus,
                                hintText: '••••••••',
                                prefixIcon: LucideIcons.lock,
                                obscureText: _obscurePassword,
                                textInputAction: TextInputAction.done,
                                autofillHints: const [AutofillHints.password],
                                validator: FormValidators.loginPassword,
                                errorText: _fieldErrors['password'],
                                enabled: !authState.isSubmitting,
                                compact: isCompactScreen,
                                onFieldSubmitted: (_) => _submit(),
                                suffixIcon: IconButton(
                                  onPressed: authState.isSubmitting
                                      ? null
                                      : () => setState(() {
                                            _obscurePassword =
                                                !_obscurePassword;
                                          }),
                                  icon: Icon(
                                    _obscurePassword
                                        ? LucideIcons.eye
                                        : LucideIcons.eyeOff,
                                    size: 19,
                                    color: const Color(0xFFD8DBD8),
                                  ),
                                  tooltip: _obscurePassword
                                      ? 'Show password'
                                      : 'Hide password',
                                ),
                              ),
                              SizedBox(height: isCompactScreen ? 13 : 16),
                              AuthPrimaryButton(
                                label: 'Sign In',
                                isLoading: authState.isSubmitting,
                                onPressed: _submit,
                                compact: isCompactScreen,
                              ),
                              SizedBox(height: isCompactScreen ? 10 : 12),
                              AuthFooterPrompt(
                                prompt: 'Don’t have an account?',
                                actionLabel: 'Create Account',
                                compact: isCompactScreen,
                                onTap: authState.isSubmitting
                                    ? null
                                    : () => context.go('/register'),
                              ),
                            ],
                          ),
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
    );
  }
}
