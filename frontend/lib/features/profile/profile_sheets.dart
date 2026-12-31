import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/constants/app_constants.dart';
import '../../core/errors/app_exception.dart';
import '../../core/theme/evolio_colors.dart';
import '../../core/utils/image_utils.dart';
import '../../core/validators/form_validators.dart';
import '../../shared/providers/auth_provider.dart';
import '../../shared/providers/core_providers.dart';
import '../../shared/widgets/app_bottom_sheet.dart';
import '../../shared/widgets/app_buttons.dart';
import '../../shared/widgets/app_media.dart';
import '../../shared/widgets/app_text_fields.dart';
import '../../shared/widgets/evolio_logo.dart';
import '../../shared/widgets/image_crop_screen.dart';

class EditProfileSheet extends ConsumerStatefulWidget {
  const EditProfileSheet({super.key});

  static Future<void> show(BuildContext context) {
    return AppBottomSheet.show(
      context: context,
      builder: (_) => const EditProfileSheet(),
    );
  }

  @override
  ConsumerState<EditProfileSheet> createState() => _EditProfileSheetState();
}

class _EditProfileSheetState extends ConsumerState<EditProfileSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  final ImagePicker _picker = ImagePicker();
  File? _selectedImage;
  bool _removeExisting = false;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final user = ref.read(userProvider);
    _nameController = TextEditingController(text: user?.fullName ?? '');
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      final picked = await _picker.pickImage(source: source, imageQuality: 96);
      if (picked == null || !mounted) return;
      final cropped = await ImageCropScreen.cropForProfile(
        context,
        File(picked.path),
      );
      if (cropped == null || !mounted) return;
      final compressed = await ImageUtils.validateAndCompressImage(cropped);
      if (mounted) {
        setState(() {
          _selectedImage = compressed;
          _removeExisting = false;
          _error = null;
        });
      }
    } on AppException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });

    try {
      String? mediaId;
      if (_selectedImage != null) {
        final uploadRes = await ref.read(dioClientProvider).uploadImage(
          '/media/upload',
          file: _selectedImage!,
          fields: {'purpose': 'PROFILE'},
        );
        final media = uploadRes['media'] as Map<String, dynamic>;
        mediaId = media['id'] as String;
      }

      await ref.read(authProvider.notifier).updateProfile(
            fullName: _nameController.text,
            profileMediaId: mediaId,
            clearProfileMedia: _removeExisting && mediaId == null,
          );
      if (mounted) Navigator.of(context).pop();
    } on AppException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'Unable to update profile.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _showAvatarSourceSheet(BuildContext context, bool hasImage) {
    final colors = context.evolioColors;
    AppBottomSheet.show(
      context: context,
      builder: (ctx) => AppBottomSheet(
        title: hasImage ? 'Update profile photo' : 'Select profile photo',
        maxHeightFactor: 0.42,
        child: Column(
          children: [
            ListTile(
              leading: Icon(LucideIcons.camera, color: colors.primaryText),
              title: const Text('Take Photo'),
              onTap: () {
                Navigator.of(ctx).pop();
                _pickImage(ImageSource.camera);
              },
            ),
            ListTile(
              leading: Icon(LucideIcons.image, color: colors.primaryText),
              title: const Text('Choose from Gallery'),
              onTap: () {
                Navigator.of(ctx).pop();
                _pickImage(ImageSource.gallery);
              },
            ),
            if (hasImage)
              ListTile(
                leading: Icon(LucideIcons.trash2, color: colors.failure),
                title: Text(
                  'Remove Photo',
                  style: TextStyle(color: colors.failure),
                ),
                onTap: () {
                  Navigator.of(ctx).pop();
                  setState(() {
                    _selectedImage = null;
                    _removeExisting = true;
                  });
                },
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    final user = ref.watch(userProvider);
    final existingPath =
        _removeExisting ? null : user?.profileMediaContentPath;
    final hasImage =
        _selectedImage != null || (existingPath != null && existingPath.isNotEmpty);

    return AppBottomSheet(
      title: 'Edit Profile',
      stickyFooter: PrimaryButton(
        label: 'Save Changes',
        isLoading: _saving,
        onPressed: _save,
      ),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (_error != null) ...[
              FieldError(message: _error!),
              const SizedBox(height: 12),
            ],
            Center(
              child: GestureDetector(
                onTap: () => _showAvatarSourceSheet(context, hasImage),
                child: Column(
                  children: [
                    Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Container(
                          width: 104,
                          height: 104,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: colors.elevatedSurface,
                            border: Border.all(
                              color: colors.border,
                              width: 1.5,
                            ),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: _selectedImage != null
                              ? Image.file(_selectedImage!, fit: BoxFit.cover)
                              : (existingPath != null && existingPath.isNotEmpty)
                                  ? ProtectedMediaImage(
                                      contentPath: existingPath,
                                      fallbackIcon: LucideIcons.userRound,
                                      width: 104,
                                      height: 104,
                                      borderRadius: 52,
                                      iconSize: 40,
                                    )
                                  : Icon(
                                      LucideIcons.userRound,
                                      size: 42,
                                      color: colors.secondaryText,
                                    ),
                        ),
                        Positioned(
                          right: 0,
                          bottom: 0,
                          child: Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              color: colors.accent,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: colors.surface,
                                width: 2.5,
                              ),
                            ),
                            alignment: Alignment.center,
                            child: Icon(
                              LucideIcons.camera,
                              size: 16,
                              color: colors.accentText,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      hasImage ? 'Tap to change photo' : 'Tap to add photo',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: colors.secondaryText,
                            fontWeight: FontWeight.w500,
                          ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            AppTextField(
              label: 'Full name',
              requiredField: true,
              controller: _nameController,
              maxLength: 60,
              validator: FormValidators.fullName,
            ),
            const SizedBox(height: 14),
            Material(
              color: colors.elevatedSurface,
              borderRadius: BorderRadius.circular(14),
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () {
                  final navigator = Navigator.of(context);
                  navigator.pop();
                  ChangePasswordSheet.show(navigator.context);
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 13,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: colors.border),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        LucideIcons.keyRound,
                        size: 18,
                        color: colors.primaryText,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Change Password',
                          style:
                              Theme.of(context).textTheme.bodyMedium?.copyWith(
                                    fontWeight: FontWeight.w600,
                                  ),
                        ),
                      ),
                      Icon(
                        LucideIcons.chevronRight,
                        size: 16,
                        color: colors.mutedText,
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
  }
}

class ChangePasswordSheet extends ConsumerStatefulWidget {
  const ChangePasswordSheet({super.key});

  static Future<void> show(BuildContext context) {
    return AppBottomSheet.show(
      context: context,
      builder: (_) => const ChangePasswordSheet(),
    );
  }

  @override
  ConsumerState<ChangePasswordSheet> createState() =>
      _ChangePasswordSheetState();
}

class _ChangePasswordSheetState extends ConsumerState<ChangePasswordSheet> {
  final _formKey = GlobalKey<FormState>();
  final _newCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _newCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });

    try {
      await ref.read(authProvider.notifier).changePassword(
            newPassword: _newCtrl.text,
            confirmPassword: _confirmCtrl.text,
          );
      if (!mounted) return;
      Navigator.of(context).pop();
      context.go('/login');
    } on AppException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppBottomSheet(
      title: 'Change Password',
      stickyFooter: PrimaryButton(
        label: 'Update Password',
        isLoading: _saving,
        onPressed: _submit,
      ),
      child: Form(
        key: _formKey,
        child: Column(
          children: [
            if (_error != null) ...[
              FieldError(message: _error!),
              const SizedBox(height: 12),
            ],
            PasswordField(
              label: 'New password',
              controller: _newCtrl,
              validator: FormValidators.newPassword,
            ),
            const SizedBox(height: 12),
            PasswordField(
              label: 'Confirm new password',
              controller: _confirmCtrl,
              validator: (v) =>
                  FormValidators.confirmPassword(v, _newCtrl.text),
            ),
          ],
        ),
      ),
    );
  }
}

class DeleteAccountSheet extends ConsumerStatefulWidget {
  const DeleteAccountSheet({super.key});

  static Future<void> show(BuildContext context) {
    return AppBottomSheet.show(
      context: context,
      builder: (_) => const DeleteAccountSheet(),
    );
  }

  @override
  ConsumerState<DeleteAccountSheet> createState() => _DeleteAccountSheetState();
}

class _DeleteAccountSheetState extends ConsumerState<DeleteAccountSheet> {
  final _formKey = GlobalKey<FormState>();
  final _passwordCtrl = TextEditingController();
  bool _deleting = false;
  String? _error;

  @override
  void dispose() {
    _passwordCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _deleting = true;
      _error = null;
    });

    try {
      await ref
          .read(authProvider.notifier)
          .deleteAccount(password: _passwordCtrl.text);
      if (!mounted) return;
      Navigator.of(context).pop();
      context.go('/login');
    } on AppException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _deleting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    return AppBottomSheet(
      title: 'Delete Account',
      maxHeightFactor: 0.62,
      stickyFooter: PrimaryButton(
        label: 'Permanently Delete Account',
        backgroundColor: colors.failure,
        foregroundColor: Colors.white,
        isLoading: _deleting,
        onPressed: _submit,
      ),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'This permanently deletes your profile, all plans, tasks, daily completion history, achievement calendar records, and stored photographs. This action cannot be undone.',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: colors.secondaryText,
                  ),
            ),
            const SizedBox(height: 16),
            if (_error != null) ...[
              FieldError(message: _error!),
              const SizedBox(height: 12),
            ],
            PasswordField(
              label: 'Confirm with your password',
              controller: _passwordCtrl,
              validator: FormValidators.loginPassword,
            ),
          ],
        ),
      ),
    );
  }
}

class PrivacyPolicySheet extends StatelessWidget {
  const PrivacyPolicySheet({super.key});

  static Future<void> show(BuildContext context) {
    return AppBottomSheet.show(
      context: context,
      builder: (_) => const PrivacyPolicySheet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    return AppBottomSheet(
      title: 'Privacy Policy',
      maxHeightFactor: 0.80,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _SheetHeroCard(
            eyebrow: 'Your Data, Protected',
            title: 'Privacy First.',
            subtitle: 'Effective December 2026 · Built by Trivon',
            gradientColors: colors.isDark
                ? const [
                    Color(0xFF1A3A3A),
                    Color(0xFF0F2629),
                    Color(0xFF0B1416),
                  ]
                : const [
                    Color(0xFF1E5650),
                    Color(0xFF133A38),
                    Color(0xFF0E2626),
                  ],
            motif: const _SheetMotifShield(),
          ),
          const SizedBox(height: 14),
          Text(
            'Evolio ("we", "our") is built by Trivon to help you track personal habits, nutrition, and runs while keeping your data strictly under your control.',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 14),
          const _PolicySection(
            title: '1. Information We Collect',
            body:
                '• Account Data: Your full name, email address, account credentials, and timezone.\n'
                '• Wellness & Routine Data: Your personal plans, daily habits, completion history, meal entries, and optional body metrics (height, weight, age, gender, and fitness goal) used solely to compute your daily targets.',
          ),
          const _PolicySection(
            title: '2. Camera, Photos & AI Food Analysis',
            body:
                '• Saved profile, plan, and task photographs are stripped of EXIF metadata and stored in private authenticated Cloudinary storage accessible only to your signed-in account.\n'
                '• Only when you explicitly scan a meal photo is the image sent securely to Groq Vision AI to estimate calories and macros. Unsaved scan images are discarded and not permanently stored.',
          ),
          const _PolicySection(
            title: '3. Location & EvoPace Runs',
            body:
                '• GPS location (including background location while a run is active) is collected solely when you start an EvoPace run so we can measure distance, pace, splits, and your route.\n'
                '• You can pause, discard, or delete any run anytime. We never use location data for advertising or background profiling.',
          ),
          const _PolicySection(
            title: '4. Local Storage & Notifications',
            body:
                '• Reminders are scheduled locally on your device without external push notification servers.\n'
                '• Session tokens are encrypted in device secure storage, and offline caches stay scoped to your account.',
          ),
          const _PolicySection(
            title: '5. Data Sharing & Account Deletion',
            body:
                '• We never sell, rent, or trade your personal information or health data to third parties or advertisers.\n'
                '• Using Settings → Delete Account permanently removes your profile, plans, tasks, runs, nutrition logs, and stored photographs from our servers.',
          ),
        ],
      ),
    );
  }
}

class TermsOfServiceSheet extends StatelessWidget {
  const TermsOfServiceSheet({super.key});

  static Future<void> show(BuildContext context) {
    return AppBottomSheet.show(
      context: context,
      builder: (_) => const TermsOfServiceSheet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    return AppBottomSheet(
      title: 'Terms & Conditions',
      maxHeightFactor: 0.80,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _SheetHeroCard(
            eyebrow: 'Service Agreement',
            title: 'Fair & Clear.',
            subtitle: 'Evolio Terms of Service · Effective December 2026',
            gradientColors: colors.isDark
                ? const [
                    Color(0xFF284F14),
                    Color(0xFF18310C),
                    Color(0xFF0E1B08),
                  ]
                : const [
                    Color(0xFF3E7818),
                    Color(0xFF254D10),
                    Color(0xFF16300A),
                  ],
            motif: const _SheetMotifDiamond(),
          ),
          const SizedBox(height: 14),
          Text(
            'By using Evolio (developed by Trivon), you agree to the following terms governing your account, wellness tracking, and optional Evo Pass access.',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 14),
          const _PolicySection(
            title: '1. Wellness & Informational Purpose Only',
            body:
                '• Evolio provides habit checklists, calorie/protein estimates, AI meal scanning, step tracking, and GPS run telemetry strictly for personal wellness and fitness tracking.\n'
                '• It does not provide medical advice, diagnosis, or treatment. Always consult a qualified healthcare professional before making significant dietary or exercise changes.',
          ),
          const _PolicySection(
            title: '2. Your Account & Conduct',
            body:
                '• You are responsible for maintaining the confidentiality of your account credentials and for all activity under your account.\n'
                '• Do not abuse APIs, automate bulk requests, upload unlawful imagery, or interfere with group leaderboards.',
          ),
          const _PolicySection(
            title: '3. AI Food Analysis & Accuracy',
            body:
                '• Nutrition estimates returned by EvoBite AI are approximations based on visual food recognition and portion heuristics.\n'
                '• Review and adjust macro values anytime before logging meals.',
          ),
          const _PolicySection(
            title: '4. Evo Pass & Payments',
            body:
                '• Optional Evo Pass upgrades unlock expanded daily scan quotas, personalized nutrition targets, and Pro features for the selected duration.\n'
                '• Submitted UPI transaction references are verified before activation; support requests can be raised anytime via Contact Us.',
          ),
          const _PolicySection(
            title: '5. Account Termination & Updates',
            body:
                '• You may delete your account at any time from Settings → Delete Account.\n'
                '• We may update these terms periodically to reflect new features or legal requirements.',
          ),
        ],
      ),
    );
  }
}

class _PolicySection extends StatelessWidget {
  const _PolicySection({required this.title, required this.body});

  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w700,
                ),
          ),
          const SizedBox(height: 4),
          Text(
            body,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: colors.secondaryText,
                  height: 1.48,
                ),
          ),
        ],
      ),
    );
  }
}

class AboutEvolioSheet extends StatelessWidget {
  const AboutEvolioSheet({super.key});

  static Future<void> show(BuildContext context) {
    return AppBottomSheet.show(
      context: context,
      builder: (_) => const AboutEvolioSheet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    return AppBottomSheet(
      title: 'About Evolio',
      maxHeightFactor: 0.64,
      child: Column(
        children: [
          _SheetHeroCard(
            eyebrow: AppConstants.philosophy,
            title: AppConstants.brandWordmark,
            subtitle: AppConstants.tagline,
            gradientColors: colors.isDark
                ? const [
                    Color(0xFF447812),
                    Color(0xFF234009),
                    Color(0xFF101D06),
                  ]
                : const [
                    Color(0xFF5FA017),
                    Color(0xFF33610B),
                    Color(0xFF1C3806),
                  ],
            motif: const _SheetMotifOrbits(),
            leading: Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.25),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.2),
                ),
              ),
              alignment: Alignment.center,
              child: const EvolioLogo(size: 32),
            ),
          ),
          const SizedBox(height: 16),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: colors.border),
            ),
            child: Column(
              children: [
                Text(
                  'Version ${AppConstants.appVersion}',
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                ),
                const SizedBox(height: 4),
                Text(
                  AppConstants.developerCredit,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: colors.secondaryText,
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

class _SheetHeroCard extends StatelessWidget {
  const _SheetHeroCard({
    required this.eyebrow,
    required this.title,
    required this.subtitle,
    required this.gradientColors,
    required this.motif,
    this.leading,
  });

  final String eyebrow;
  final String title;
  final String subtitle;
  final List<Color> gradientColors;
  final Widget motif;
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: gradientColors,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Positioned.fill(child: motif),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 18, 72, 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (leading != null) ...[
                  leading!,
                  const SizedBox(height: 12),
                ],
                Text(
                  eyebrow,
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: EvolioColors.limeGreen,
                        fontWeight: FontWeight.w700,
                      ),
                ),
                const SizedBox(height: 4),
                Text(
                  title,
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                      ),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Colors.white.withValues(alpha: 0.8),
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

class _SheetMotifOrbits extends StatelessWidget {
  const _SheetMotifOrbits();

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned(
          right: -34,
          top: -34,
          child: Container(
            width: 158,
            height: 158,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: EvolioColors.limeGreen.withValues(alpha: 0.28),
                width: 14,
              ),
            ),
          ),
        ),
        Positioned(
          right: -14,
          bottom: -26,
          child: Transform.rotate(
            angle: -0.45,
            child: Container(
              width: 112,
              height: 44,
              decoration: BoxDecoration(
                color: EvolioColors.limeGreen.withValues(alpha: 0.26),
                borderRadius: BorderRadius.circular(999),
              ),
            ),
          ),
        ),
        Positioned(
          right: 16,
          top: 22,
          child: Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: EvolioColors.limeGreen.withValues(alpha: 0.45),
              shape: BoxShape.circle,
            ),
          ),
        ),
      ],
    );
  }
}

class _SheetMotifDiamond extends StatelessWidget {
  const _SheetMotifDiamond();

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned(
          right: -22,
          top: -26,
          child: Transform.rotate(
            angle: 0.785,
            child: Container(
              width: 122,
              height: 122,
              decoration: BoxDecoration(
                color: EvolioColors.limeGreen.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(22),
                border: Border.all(
                  color: EvolioColors.limeGreen.withValues(alpha: 0.42),
                  width: 2.2,
                ),
              ),
            ),
          ),
        ),
        Positioned(
          right: 4,
          bottom: -18,
          child: Transform.rotate(
            angle: 0.785,
            child: Container(
              width: 68,
              height: 68,
              decoration: BoxDecoration(
                color: EvolioColors.limeGreen.withValues(alpha: 0.24),
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          ),
        ),
        Positioned(
          right: 18,
          bottom: 16,
          child: Container(
            width: 34,
            height: 34,
            decoration: const BoxDecoration(
              color: EvolioColors.limeGreen,
              shape: BoxShape.circle,
            ),
          ),
        ),
      ],
    );
  }
}

class _SheetMotifShield extends StatelessWidget {
  const _SheetMotifShield();

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned(
          right: -28,
          bottom: -32,
          child: Transform.rotate(
            angle: 0.26,
            child: Container(
              width: 132,
              height: 148,
              decoration: BoxDecoration(
                color: const Color(0xFF2DD4BF).withValues(alpha: 0.20),
                borderRadius: BorderRadius.circular(32),
                border: Border.all(
                  color: const Color(0xFF5EEAD4).withValues(alpha: 0.32),
                  width: 2,
                ),
              ),
            ),
          ),
        ),
        Positioned(
          right: 10,
          top: -20,
          child: Container(
            width: 84,
            height: 84,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: const Color(0xFF2DD4BF).withValues(alpha: 0.25),
                width: 8,
              ),
            ),
          ),
        ),
        Positioned(
          right: 16,
          top: 16,
          child: Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: const Color(0xFF2DD4BF).withValues(alpha: 0.30),
              shape: BoxShape.circle,
              border: Border.all(
                color: const Color(0xFF5EEAD4).withValues(alpha: 0.7),
                width: 1.8,
              ),
            ),
            alignment: Alignment.center,
            child: const Icon(
              LucideIcons.shieldCheck,
              size: 21,
              color: Colors.white,
            ),
          ),
        ),
      ],
    );
  }
}
