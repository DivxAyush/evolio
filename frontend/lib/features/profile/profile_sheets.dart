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
  late String _timezone;
  final ImagePicker _picker = ImagePicker();
  File? _selectedImage;
  bool _removeExisting = false;
  bool _saving = false;
  String? _error;

  static const _commonTimezones = [
    'Asia/Kolkata',
    'UTC',
    'America/New_York',
    'America/Los_Angeles',
    'Europe/London',
    'Europe/Berlin',
    'Asia/Singapore',
    'Asia/Tokyo',
    'Australia/Sydney',
  ];

  @override
  void initState() {
    super.initState();
    final user = ref.read(userProvider);
    _nameController = TextEditingController(text: user?.fullName ?? '');
    _timezone = user?.timezone ?? 'Asia/Kolkata';
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      final picked = await _picker.pickImage(source: source, imageQuality: 92);
      if (picked == null) return;
      final compressed = await ImageUtils.validateAndCompressImage(
        File(picked.path),
      );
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
            timezone: _timezone,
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
    final tzOptions = {
      ..._commonTimezones,
      if (!_commonTimezones.contains(_timezone)) _timezone,
    }.toList();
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
            Text(
              'Timezone',
              style: Theme.of(context).textTheme.labelMedium,
            ),
            const SizedBox(height: 6),
            DropdownButtonFormField<String>(
              value: _timezone,
              items: tzOptions
                  .map((tz) => DropdownMenuItem(value: tz, child: Text(tz)))
                  .toList(),
              onChanged: (v) {
                if (v != null) setState(() => _timezone = v);
              },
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
  final _currentCtrl = TextEditingController();
  final _newCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _currentCtrl.dispose();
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
            currentPassword: _currentCtrl.text,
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
              label: 'Current password',
              controller: _currentCtrl,
              validator: FormValidators.loginPassword,
            ),
            const SizedBox(height: 12),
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
    return AppBottomSheet(
      title: 'Privacy Policy',
      maxHeightFactor: 0.68,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Your plans, tasks, and photographs are private to your account.',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 10),
          Text(
            '• Saved photographs (profile, plan covers, and task photos) are stored securely in private Cloudinary delivery and accessed only by your authenticated account.\n\n'
            '• When you explicitly choose to analyze a meal photograph, the image is sent to Groq AI for nutritional estimation. Temporary scan images are not saved permanently unless you confirm creating a Food task.\n\n'
            '• Notifications are scheduled locally on your device without third-party push servers.\n\n'
            '• Deleting your account permanently removes your records and stored assets.',
            style: Theme.of(context).textTheme.bodyMedium,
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
    return AppBottomSheet(
      title: 'About Evolio',
      maxHeightFactor: 0.55,
      child: Column(
        children: [
          const SizedBox(height: 8),
          const EvolioLogo(size: 60),
          const SizedBox(height: 14),
          Text(
            AppConstants.brandWordmark,
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 4),
          Text(
            AppConstants.tagline,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 8),
          Text(
            AppConstants.philosophy,
            style: Theme.of(context).textTheme.labelMedium,
          ),
          const SizedBox(height: 16),
          Text(
            'Version ${AppConstants.appVersion} · ${AppConstants.developerCredit}',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}
