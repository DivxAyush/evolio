import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/errors/app_exception.dart';
import '../../core/theme/evolio_colors.dart';
import '../../core/utils/image_utils.dart';
import '../../core/validators/form_validators.dart';
import '../../shared/models/plan_model.dart';
import '../../shared/models/task_model.dart';
import '../../shared/providers/core_providers.dart';
import '../../shared/providers/daily_provider.dart';
import '../../shared/providers/plans_provider.dart';
import '../../shared/widgets/app_bottom_sheet.dart';
import '../../shared/widgets/app_buttons.dart';
import '../../shared/widgets/app_text_fields.dart';
import '../../shared/widgets/image_upload.dart';
import '../../shared/widgets/reminder_widgets.dart';
import '../../shared/widgets/selectors.dart';

class TaskFormPrefill {
  const TaskFormPrefill({
    this.localImageFile,
    this.name,
    this.tag,
    this.description,
    this.category = TaskCategory.food,
    this.nutrition,
  });

  final File? localImageFile;
  final String? name;
  final String? tag;
  final String? description;
  final TaskCategory category;
  final TaskNutrition? nutrition;
}

class TaskFormSheet extends ConsumerStatefulWidget {
  const TaskFormSheet({
    super.key,
    this.planId,
    this.existing,
    this.prefill,
    this.allowPlanSelection = false,
  });

  final String? planId;
  final TaskModel? existing;
  final TaskFormPrefill? prefill;
  final bool allowPlanSelection;

  static Future<TaskModel?> show(
    BuildContext context, {
    String? planId,
    TaskModel? existing,
    TaskFormPrefill? prefill,
    bool allowPlanSelection = false,
  }) {
    return AppBottomSheet.show<TaskModel>(
      context: context,
      builder: (_) => TaskFormSheet(
        planId: planId,
        existing: existing,
        prefill: prefill,
        allowPlanSelection: allowPlanSelection,
      ),
    );
  }

  @override
  ConsumerState<TaskFormSheet> createState() => _TaskFormSheetState();
}

class _TaskFormSheetState extends ConsumerState<TaskFormSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _tagController;
  late final TextEditingController _detailsController;
  late final TextEditingController _caloriesController;
  late final TextEditingController _proteinController;
  late final TextEditingController _carbsController;
  late final TextEditingController _fatController;

  final ImagePicker _picker = ImagePicker();
  File? _selectedImage;
  bool _removeExistingImage = false;
  late TaskCategory _category;
  late bool _reminderEnabled;
  String? _reminderTime;
  String? _selectedPlanId;

  bool _isSubmitting = false;
  String? _formError;
  Map<String, String> _fieldErrors = {};

  bool get _isEditing => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    final prefill = widget.prefill;

    _selectedPlanId = existing?.planId ?? widget.planId;
    _selectedImage = prefill?.localImageFile;

    _nameController = TextEditingController(
      text: existing?.name ?? prefill?.name ?? '',
    );
    _tagController = TextEditingController(
      text: existing?.tag ?? prefill?.tag ?? '',
    );
    _detailsController = TextEditingController(
      text: existing?.description ?? prefill?.description ?? '',
    );

    final nutrition = existing?.nutrition ?? prefill?.nutrition;
    _caloriesController = TextEditingController(
      text: nutrition?.calories != null
          ? nutrition!.calories!.round().toString()
          : '',
    );
    _proteinController = TextEditingController(
      text: nutrition?.proteinGrams != null
          ? _formatNum(nutrition!.proteinGrams!)
          : '',
    );
    _carbsController = TextEditingController(
      text: nutrition?.carbsGrams != null
          ? _formatNum(nutrition!.carbsGrams!)
          : '',
    );
    _fatController = TextEditingController(
      text: nutrition?.fatGrams != null
          ? _formatNum(nutrition!.fatGrams!)
          : '',
    );

    _category =
        existing?.category ?? prefill?.category ?? TaskCategory.food;
    _reminderEnabled = existing?.reminderEnabled ?? false;
    _reminderTime = existing?.reminderTime ?? '09:00';
  }

  String _formatNum(double v) =>
      v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(1);

  @override
  void dispose() {
    _nameController.dispose();
    _tagController.dispose();
    _detailsController.dispose();
    _caloriesController.dispose();
    _proteinController.dispose();
    _carbsController.dispose();
    _fatController.dispose();
    super.dispose();
  }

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

  TaskNutrition? _buildNutritionPayload() {
    if (_category != TaskCategory.food) return null;
    final cal = double.tryParse(_caloriesController.text.trim());
    final pro = double.tryParse(_proteinController.text.trim());
    final carb = double.tryParse(_carbsController.text.trim());
    final fat = double.tryParse(_fatController.text.trim());
    if (cal == null && pro == null && carb == null && fat == null) {
      return null;
    }
    return TaskNutrition(
      calories: cal,
      proteinGrams: pro,
      carbsGrams: carb,
      fatGrams: fat,
      isEstimated: widget.prefill?.nutrition?.isEstimated ?? false,
      source: widget.prefill?.nutrition?.source ?? 'MANUAL',
    );
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _formError = null;
      _fieldErrors = {};
    });

    if (_selectedPlanId == null || _selectedPlanId!.isEmpty) {
      setState(() => _formError = 'Please select a plan for this task.');
      return;
    }

    if (!_formKey.currentState!.validate()) return;

    final reminderErr = FormValidators.reminderTime(
      _reminderTime,
      enabled: _reminderEnabled,
    );
    if (reminderErr != null) {
      setState(() => _fieldErrors['reminderTime'] = reminderErr);
      return;
    }

    setState(() => _isSubmitting = true);
    try {
      String? uploadedMediaId;
      if (_selectedImage != null) {
        final purpose = widget.prefill != null ? 'FOOD_SCAN' : 'TASK';
        final uploadRes = await ref.read(dioClientProvider).uploadImage(
          '/media/upload',
          file: _selectedImage!,
          fields: {'purpose': purpose},
        );
        final mediaJson = uploadRes['media'] as Map<String, dynamic>;
        uploadedMediaId = mediaJson['id'] as String;
      }

      final controller = ref.read(tasksControllerProvider);
      TaskModel savedTask;
      bool takesEffectTomorrow = false;

      if (_isEditing) {
        final res = await controller.updateTask(
          taskId: widget.existing!.id,
          planId: _selectedPlanId!,
          name: _nameController.text,
          tag: _tagController.text,
          description: _detailsController.text,
          category: _category,
          mediaId: uploadedMediaId,
          clearMedia: _removeExistingImage && uploadedMediaId == null,
          nutrition: _buildNutritionPayload(),
          reminderEnabled: _reminderEnabled,
          reminderTime: _reminderEnabled ? _reminderTime : null,
        );
        savedTask = res.task;
        takesEffectTomorrow = res.takesEffectTomorrow;
      } else {
        savedTask = await controller.createTask(
          planId: _selectedPlanId!,
          name: _nameController.text,
          tag: _tagController.text,
          description: _detailsController.text,
          category: _category,
          mediaId: uploadedMediaId,
          nutrition: _buildNutritionPayload(),
          reminderEnabled: _reminderEnabled,
          reminderTime: _reminderEnabled ? _reminderTime : null,
        );
      }

      if (_reminderEnabled) {
        try {
          await ref.read(localNotificationServiceProvider).requestPermissions();
        } catch (_) {}
      }

      try {
        await ref.read(todayTasksProvider.notifier).refresh();
      } catch (_) {
        ref.invalidate(todayTasksProvider);
      }
      if (!mounted) return;
      if (takesEffectTomorrow) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Task updated. Content changes take effect tomorrow.'),
          ),
        );
      }
      Navigator.of(context).pop(savedTask);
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
      setState(() => _formError = 'Unable to save task. Please try again.');
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    final plansAsync = ref.watch(plansProvider);
    final availablePlans = plansAsync.valueOrNull ?? const <PlanModel>[];

    if (_selectedPlanId == null && availablePlans.isNotEmpty) {
      _selectedPlanId = availablePlans.first.id;
    }

    return AppBottomSheet(
      title: _isEditing ? 'Edit Task' : 'Create Task',
      stickyFooter: PrimaryButton(
        label: _isEditing ? 'Save Changes' : 'Create Task',
        isLoading: _isSubmitting,
        onPressed: _submit,
      ),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (_isEditing) ...[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: colors.neutralCalendar,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  'Content edits on active plans take effect tomorrow. Reminder updates apply immediately.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            ],
            if (_formError != null) ...[
              FieldError(message: _formError!),
              const SizedBox(height: 12),
            ],
            if (widget.allowPlanSelection) ...[
              Text(
                'Plan *',
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: colors.secondaryText,
                    ),
              ),
              const SizedBox(height: 6),
              DropdownButtonFormField<String>(
                value: availablePlans.any((p) => p.id == _selectedPlanId)
                    ? _selectedPlanId
                    : null,
                decoration: const InputDecoration(hintText: 'Select plan'),
                items: availablePlans
                    .map(
                      (p) => DropdownMenuItem(
                        value: p.id,
                        child: Text(p.name, overflow: TextOverflow.ellipsis),
                      ),
                    )
                    .toList(),
                onChanged: (v) => setState(() => _selectedPlanId = v),
              ),
              const SizedBox(height: 14),
            ],
            ImageUpload(
              localFile: _selectedImage,
              existingMediaContentPath: _removeExistingImage
                  ? null
                  : widget.existing?.mediaContentPath,
              placeholderLabel: 'Add photograph',
              onPickCamera: () => _pickImage(ImageSource.camera),
              onPickGallery: () => _pickImage(ImageSource.gallery),
              onRemove: () => setState(() {
                _selectedImage = null;
                _removeExistingImage = true;
              }),
            ),
            const SizedBox(height: 16),
            AppTextField(
              label: 'Task name',
              requiredField: true,
              controller: _nameController,
              hintText: _category == TaskCategory.food
                  ? 'Boiled eggs'
                  : 'Read a book',
              maxLength: 80,
              validator: FormValidators.taskName,
              errorText: _fieldErrors['name'],
            ),
            const SizedBox(height: 12),
            AppTextField(
              label: 'Tag',
              controller: _tagController,
              hintText: _category == TaskCategory.food
                  ? 'High Protein'
                  : 'Personal Growth',
              maxLength: 30,
              validator: FormValidators.taskTag,
              errorText: _fieldErrors['tag'],
            ),
            const SizedBox(height: 12),
            AppTextArea(
              label: 'Details',
              controller: _detailsController,
              hintText: _category == TaskCategory.food
                  ? '5 eggs every evening'
                  : '10 pages every day',
              maxLines: 2,
              maxLength: 1000,
              validator: FormValidators.taskDetails,
              errorText: _fieldErrors['description'],
            ),
            const SizedBox(height: 16),
            Text(
              'Category *',
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: colors.secondaryText,
                  ),
            ),
            const SizedBox(height: 8),
            CategorySelector(
              selected: _category,
              onChanged: (cat) => setState(() => _category = cat),
            ),
            if (_category == TaskCategory.food) ...[
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Nutrition (optional)',
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                          color: colors.secondaryText,
                        ),
                  ),
                  if (widget.prefill == null && !_isEditing)
                    TextButton.icon(
                      onPressed: () {
                        Navigator.of(context).pop();
                        context.go('/scan');
                      },
                      icon: Icon(
                        LucideIcons.scanLine,
                        size: 15,
                        color: colors.primaryText,
                      ),
                      label: Text(
                        'Scan with AI',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: colors.primaryText,
                              fontWeight: FontWeight.w600,
                            ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: AppTextField(
                      label: 'Calories (kcal)',
                      controller: _caloriesController,
                      hintText: '390',
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      validator: (v) => FormValidators.optionalNutrient(
                        v,
                        label: 'Calories',
                        max: 10000,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: AppTextField(
                      label: 'Protein (g)',
                      controller: _proteinController,
                      hintText: '32',
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      validator: (v) => FormValidators.optionalNutrient(
                        v,
                        label: 'Protein',
                        max: 1000,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: AppTextField(
                      label: 'Carbs (g)',
                      controller: _carbsController,
                      hintText: '3',
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      validator: (v) => FormValidators.optionalNutrient(
                        v,
                        label: 'Carbs',
                        max: 2000,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: AppTextField(
                      label: 'Fat (g)',
                      controller: _fatController,
                      hintText: '26',
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      validator: (v) => FormValidators.optionalNutrient(
                        v,
                        label: 'Fat',
                        max: 1000,
                      ),
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 16),
            ReminderToggle(
              value: _reminderEnabled,
              onChanged: (v) async {
                setState(() => _reminderEnabled = v);
                if (v) {
                  await ref
                      .read(localNotificationServiceProvider)
                      .requestPermissions();
                }
              },
            ),
            if (_reminderEnabled) ...[
              const SizedBox(height: 10),
              ReminderTimePicker(
                hhmm: _reminderTime,
                errorText: _fieldErrors['reminderTime'],
                onSelected: (time) => setState(() {
                  _reminderTime = time;
                  _fieldErrors.remove('reminderTime');
                }),
              ),
            ],
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }
}
