import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:go_router/go_router.dart';
import '../../core/errors/app_exception.dart';
import '../../core/theme/evolio_colors.dart';
import '../../core/validators/form_validators.dart';
import '../../shared/providers/auth_provider.dart';
import '../../shared/widgets/app_buttons.dart';
import '../../shared/widgets/app_text_fields.dart';
import '../../shared/widgets/evolio_logo.dart';

class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();
  String? _formError;
  Map<String, String> _fieldErrors = {};

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _formError = null;
      _fieldErrors = {};
    });

    if (!_formKey.currentState!.validate()) return;

    String? timezone;
    try {
      timezone = await FlutterTimezone.getLocalTimezone();
    } catch (_) {}

    try {
      await ref.read(authProvider.notifier).register(
            fullName: _nameController.text,
            email: _emailController.text,
            password: _passwordController.text,
            confirmPassword: _confirmController.text,
            timezone: timezone,
          );
      if (!mounted) return;
      context.go('/home');
    } on ValidationAppException catch (e) {
      setState(() {
        _formError = e.message;
        _fieldErrors = e.fieldErrors;
      });
    } on AppException catch (e) {
      setState(() => _formError = e.message);
    } catch (_) {
      setState(() => _formError = 'Unable to create account. Please try again.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    final authState = ref.watch(authProvider);

    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 8),
                const EvolioLogo(size: 52),
                const SizedBox(height: 20),
                Text(
                  'Create your account',
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
                const SizedBox(height: 6),
                Text(
                  'Start building consistent daily habits.',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: colors.secondaryText,
                      ),
                ),
                const SizedBox(height: 24),
                if (_formError != null) ...[
                  FieldError(message: _formError!),
                  const SizedBox(height: 16),
                ],
                AppTextField(
                  label: 'Full name',
                  controller: _nameController,
                  hintText: 'Ayush Sharma',
                  textInputAction: TextInputAction.next,
                  validator: FormValidators.fullName,
                  errorText: _fieldErrors['fullName'],
                ),
                const SizedBox(height: 14),
                AppTextField(
                  label: 'Email address',
                  controller: _emailController,
                  hintText: 'you@example.com',
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                  validator: FormValidators.email,
                  errorText: _fieldErrors['email'],
                ),
                const SizedBox(height: 14),
                PasswordField(
                  label: 'Password',
                  controller: _passwordController,
                  textInputAction: TextInputAction.next,
                  validator: FormValidators.newPassword,
                  errorText: _fieldErrors['password'],
                ),
                const SizedBox(height: 14),
                PasswordField(
                  label: 'Confirm password',
                  controller: _confirmController,
                  textInputAction: TextInputAction.done,
                  validator: (v) => FormValidators.confirmPassword(
                    v,
                    _passwordController.text,
                  ),
                  errorText: _fieldErrors['confirmPassword'],
                  onFieldSubmitted: (_) => _submit(),
                ),
                const SizedBox(height: 26),
                PrimaryButton(
                  label: 'Create Account',
                  isLoading: authState.isSubmitting,
                  onPressed: _submit,
                ),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      'Already have an account?',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            color: colors.secondaryText,
                          ),
                    ),
                    TextButton(
                      onPressed: authState.isSubmitting
                          ? null
                          : () => context.go('/login'),
                      child: Text(
                        'Sign In',
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w600,
                              color: colors.primaryText,
                            ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
