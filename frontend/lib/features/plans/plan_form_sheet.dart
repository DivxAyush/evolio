import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/constants/app_constants.dart';
import '../../core/errors/app_exception.dart';
import '../../core/theme/evolio_colors.dart';
import '../../core/utils/date_utils.dart';
import '../../core/utils/image_utils.dart';
import '../../core/validators/form_validators.dart';
import '../../shared/models/plan_model.dart';
import '../../shared/providers/core_providers.dart';
import '../../shared/providers/plans_provider.dart';
import '../../shared/widgets/app_bottom_sheet.dart';
import '../../shared/widgets/app_buttons.dart';
import '../../shared/widgets/app_text_fields.dart';
import '../../shared/widgets/image_upload.dart';

class PlanFormSheet extends ConsumerStatefulWidget {
  const PlanFormSheet({super.key, this.existing});

  final PlanModel? existing;

  static Future<PlanModel?> show(BuildContext context, {PlanModel? existing}) {
    return AppBottomSheet.show<PlanModel>(
      context: context,
      builder: (_) => PlanFormSheet(existing: existing),
    );
  }

  @override
  ConsumerState<PlanFormSheet> createState() => _PlanFormSheetState();
}

class _PlanFormSheetState extends ConsumerState<PlanFormSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _descController;
  late final TextEditingController _customDurationController;

  final ImagePicker _picker = ImagePicker();
  File? _selectedImage;
  bool _removeExistingImage = false;
  int? _presetDuration = 30;
  bool _isCustomDuration = false;
  late DateTime _startDate;
  bool _isSubmitting = false;
  String? _formError;
  Map<String, String> _fieldErrors = {};

  bool get _isEditing => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    _nameController = TextEditingController(text: existing?.name ?? '');
    _descController = TextEditingController(text: existing?.description ?? '');

    if (existing != null) {
      if (AppConstants.presetPlanDurations.contains(existing.durationDays)) {
        _presetDuration = existing.durationDays;
        _isCustomDuration = false;
        _customDurationController = TextEditingController();
      } else {
        _presetDuration = null;
        _isCustomDuration = true;
        _customDurationController =
            TextEditingController(text: '${existing.durationDays}');
      }
      _startDate = DateTime.tryParse(existing.startDate) ?? DateTime.now();
    } else {
      _customDurationController = TextEditingController();
      final now = DateTime.now();
      _startDate = DateTime(now.year, now.month, now.day);
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descController.dispose();
    _customDurationController.dispose();
    super.dispose();
  }

  int get _effectiveDuration {
    if (_isCustomDuration) {
      return int.tryParse(_customDurationController.text.trim()) ?? 1;
    }
    return _presetDuration ?? 30;
  }

  DateTime get _calculatedEndDate =>
      EvolioDateUtils.calculateInclusiveEndDate(_startDate, _effectiveDuration);

  Future<void> _pickImage(ImageSource source) async {
    try {
      final picked = await _picker.pickImage(source: source, imageQuality: 92);
      if (picked == null) return;
      final compressed = await ImageUtils.validateAndCompressImage(
        File(picked.path),
      );
      if (!mounted) return;
      setState(() {
        _selectedImage = compressed;
        _removeExistingImage = false;
        _formError = null;
      });
    } on AppException catch (e) {
      if (!mounted) return;
      setState(() => _formError = e.message);
    } catch (_) {
      if (!mounted) return;
      setState(() => _formError = 'Unable to select image.');
    }
  }

  Future<void> _pickStartDate() async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final maxDate = today.add(const Duration(days: 365));

    final picked = await showDatePicker(
      context: context,
      initialDate: _startDate.isBefore(today) ? today : _startDate,
      firstDate: today,
      lastDate: maxDate,
    );
    if (picked != null) {
      setState(() => _startDate = picked);
    }
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _formError = null;
      _fieldErrors = {};
    });

    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSubmitting = true);
    try {
      String? uploadedMediaId;
      if (_selectedImage != null) {
        final res = await ref.read(dioClientProvider).uploadImage(
          '/media/upload',
          file: _selectedImage!,
          fields: {'purpose': 'PLAN_COVER'},
        );
        final mediaJson = res['media'] as Map<String, dynamic>;
        uploadedMediaId = mediaJson['id'] as String;
      }

      final startIso = EvolioDateUtils.toIsoDate(_startDate);
      final duration = _effectiveDuration;

      PlanModel result;
      if (_isEditing) {
        result = await ref.read(plansProvider.notifier).updatePlan(
              widget.existing!.id,
              name: _nameController.text,
              description: _descController.text,
              durationDays: duration,
              startDate: widget.existing!.status == 'UPCOMING' ? startIso : null,
              coverMediaId: uploadedMediaId,
              clearCoverMedia: _removeExistingImage && uploadedMediaId == null,
            );
      } else {
        result = await ref.read(plansProvider.notifier).createPlan(
              name: _nameController.text,
              description: _descController.text,
              durationDays: duration,
              startDate: startIso,
              coverMediaId: uploadedMediaId,
            );
      }

      if (!mounted) return;
      Navigator.of(context).pop(result);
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
      setState(() => _formError = 'Unable to save plan. Please try again.');
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    final canEditStartDate =
        !_isEditing || widget.existing!.status == 'UPCOMING';

    return AppBottomSheet(
      title: _isEditing ? 'Edit plan' : 'Create a new plan',
      stickyFooter: PrimaryButton(
        label: _isEditing ? 'Save Changes' : 'Create Plan',
        isLoading: _isSubmitting,
        onPressed: _submit,
      ),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (_formError != null) ...[
              FieldError(message: _formError!),
              const SizedBox(height: 12),
            ],
            ImageUpload(
              localFile: _selectedImage,
              existingMediaContentPath: _removeExistingImage
                  ? null
                  : widget.existing?.coverMediaContentPath,
              placeholderLabel: 'Add cover photograph (optional)',
              onPickCamera: () => _pickImage(ImageSource.camera),
              onPickGallery: () => _pickImage(ImageSource.gallery),
              onRemove: () => setState(() {
                _selectedImage = null;
                _removeExistingImage = true;
              }),
            ),
            const SizedBox(height: 16),
            AppTextField(
              label: 'Plan name',
              requiredField: true,
              controller: _nameController,
              hintText: '30 Days Better Self',
              maxLength: 60,
              validator: FormValidators.planName,
              errorText: _fieldErrors['name'],
            ),
            const SizedBox(height: 14),
            AppTextArea(
              label: 'Description',
              controller: _descController,
              hintText: 'What do you want to improve?',
              maxLength: 500,
              validator: FormValidators.planDescription,
              errorText: _fieldErrors['description'],
            ),
            const SizedBox(height: 16),
            Text(
              'Duration *',
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: colors.secondaryText,
                  ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ...AppConstants.presetPlanDurations.map((days) {
                  final selected = !_isCustomDuration && _presetDuration == days;
                  return ChoiceChip(
                    label: Text('$days Days'),
                    selected: selected,
                    selectedColor: colors.accent,
                    backgroundColor: colors.elevatedSurface,
                    labelStyle: TextStyle(
                      color: selected ? colors.accentText : colors.primaryText,
                      fontWeight: FontWeight.w600,
                      fontSize: 12.5,
                    ),
                    side: BorderSide(
                      color: selected ? colors.accent : colors.border,
                    ),
                    onSelected: (_) => setState(() {
                      _isCustomDuration = false;
                      _presetDuration = days;
                    }),
                  );
                }),
                ChoiceChip(
                  label: const Text('Custom'),
                  selected: _isCustomDuration,
                  selectedColor: colors.accent,
                  backgroundColor: colors.elevatedSurface,
                  labelStyle: TextStyle(
                    color: _isCustomDuration
                        ? colors.accentText
                        : colors.primaryText,
                    fontWeight: FontWeight.w600,
                    fontSize: 12.5,
                  ),
                  side: BorderSide(
                    color: _isCustomDuration ? colors.accent : colors.border,
                  ),
                  onSelected: (_) => setState(() => _isCustomDuration = true),
                ),
              ],
            ),
            if (_isCustomDuration) ...[
              const SizedBox(height: 12),
              AppTextField(
                label: 'Custom duration (days)',
                requiredField: true,
                controller: _customDurationController,
                hintText: 'e.g. 45',
                keyboardType: TextInputType.number,
                validator: FormValidators.customDuration,
                errorText: _fieldErrors['durationDays'],
                onChanged: (_) => setState(() {}),
              ),
            ],
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: _DateInfoTile(
                    label: 'Start date',
                    value: EvolioDateUtils.formatCompactDate(_startDate),
                    onTap: canEditStartDate ? _pickStartDate : null,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _DateInfoTile(
                    label: 'End date',
                    value: EvolioDateUtils.formatCompactDate(_calculatedEndDate),
                    readOnly: true,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }
}

class _DateInfoTile extends StatelessWidget {
  const _DateInfoTile({
    required this.label,
    required this.value,
    this.onTap,
    this.readOnly = false,
  });

  final String label;
  final String value;
  final VoidCallback? onTap;
  final bool readOnly;

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: colors.secondaryText,
              ),
        ),
        const SizedBox(height: 6),
        InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppRadii.input),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
            decoration: BoxDecoration(
              color: readOnly ? colors.neutralCalendar : colors.elevatedSurface,
              borderRadius: BorderRadius.circular(AppRadii.input),
              border: Border.all(color: colors.border),
            ),
            child: Row(
              children: [
                Icon(
                  LucideIcons.calendarDays,
                  size: 16,
                  color: colors.secondaryText,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: colors.primaryText,
                          fontWeight: FontWeight.w500,
                        ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
