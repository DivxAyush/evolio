import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/errors/app_exception.dart';
import '../../core/theme/evolio_colors.dart';
import '../../shared/providers/membership_provider.dart';
import '../../shared/widgets/app_buttons.dart';
import '../../shared/widgets/app_header.dart';
import '../../shared/widgets/app_text_fields.dart';
import '../../shared/widgets/evolio_toast.dart';
import '../../shared/widgets/state_widgets.dart';

class ContactUsScreen extends ConsumerStatefulWidget {
  const ContactUsScreen({super.key});

  @override
  ConsumerState<ContactUsScreen> createState() => _ContactUsScreenState();
}

class _ContactUsScreenState extends ConsumerState<ContactUsScreen> {
  final _formKey = GlobalKey<FormState>();
  final _subjectCtrl = TextEditingController();
  final _messageCtrl = TextEditingController();
  bool _sending = false;
  String? _error;

  @override
  void dispose() {
    _subjectCtrl.dispose();
    _messageCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _sending = true;
      _error = null;
    });

    try {
      await ref.read(supportMessagesProvider.notifier).sendMessage(
            subject: _subjectCtrl.text,
            message: _messageCtrl.text,
          );
      _subjectCtrl.clear();
      _messageCtrl.clear();
      if (!mounted) return;
      EvolioToast.show(context, 'Message sent to Evolio team');
    } on AppException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Unable to send message. Try again.');
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    final messagesAsync = ref.watch(supportMessagesProvider);

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            AppHeader(
              title: 'Contact Us',
              onBack: () => context.pop(),
            ),
            Expanded(
              child: RefreshIndicator(
                color: colors.accent,
                onRefresh: () =>
                    ref.read(supportMessagesProvider.notifier).refresh(),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(18, 8, 18, 32),
                  children: [
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: colors.surface,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: colors.border),
                      ),
                      child: Form(
                        key: _formKey,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Need help or found a bug?',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Send a message directly to the Evolio team. Payment issues, feature requests, or account help.',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                            const SizedBox(height: 14),
                            if (_error != null) ...[
                              FieldError(message: _error!),
                              const SizedBox(height: 10),
                            ],
                            AppTextField(
                              label: 'Subject',
                              requiredField: true,
                              controller: _subjectCtrl,
                              hintText: 'e.g. UPI Payment / App Bug',
                              maxLength: 100,
                              validator: (v) => (v == null || v.trim().length < 3)
                                  ? 'Enter at least 3 characters'
                                  : null,
                            ),
                            const SizedBox(height: 12),
                            AppTextField(
                              label: 'Message',
                              requiredField: true,
                              controller: _messageCtrl,
                              hintText: 'Describe your issue in detail...',
                              maxLines: 4,
                              maxLength: 1500,
                              validator: (v) => (v == null || v.trim().length < 5)
                                  ? 'Enter at least 5 characters'
                                  : null,
                            ),
                            const SizedBox(height: 14),
                            PrimaryButton(
                              label: 'Send Message',
                              icon: LucideIcons.send,
                              isLoading: _sending,
                              onPressed: _submit,
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 22),
                    Text(
                      'Your Messages',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 10),
                    messagesAsync.when(
                      skipLoadingOnReload: true,
                      skipLoadingOnRefresh: true,
                      loading: () => const LoadingSkeleton(itemCount: 2),
                      error: (_, __) => ErrorState(
                        message: 'Could not load your messages.',
                        onRetry: () => ref
                            .read(supportMessagesProvider.notifier)
                            .refresh(),
                      ),
                      data: (items) {
                        if (items.isEmpty) {
                          return Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: colors.surface,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: colors.border),
                            ),
                            child: Text(
                              'No messages yet. If you face any issue, write to us above.',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          );
                        }
                        return Column(
                          children: items.map((msg) {
                            final dateStr = msg.createdAt != null
                                ? DateFormat('dd MMM, hh:mm a')
                                    .format(msg.createdAt!.toLocal())
                                : '';
                            return Container(
                              width: double.infinity,
                              margin: const EdgeInsets.only(bottom: 10),
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: colors.surface,
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(color: colors.border),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          msg.subject,
                                          style: Theme.of(context)
                                              .textTheme
                                              .titleMedium
                                              ?.copyWith(fontSize: 14.5),
                                        ),
                                      ),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 3,
                                        ),
                                        decoration: BoxDecoration(
                                          color: msg.isResolved
                                              ? colors.success
                                                  .withValues(alpha: 0.16)
                                              : const Color(0xFFF59E0B)
                                                  .withValues(alpha: 0.16),
                                          borderRadius:
                                              BorderRadius.circular(999),
                                        ),
                                        child: Text(
                                          msg.isResolved ? 'Resolved' : 'Open',
                                          style: Theme.of(context)
                                              .textTheme
                                              .labelSmall
                                              ?.copyWith(
                                                color: msg.isResolved
                                                    ? colors.success
                                                    : const Color(0xFFD97706),
                                                fontWeight: FontWeight.w700,
                                              ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    msg.message,
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodySmall
                                        ?.copyWith(color: colors.primaryText),
                                  ),
                                  if (msg.adminReply.isNotEmpty) ...[
                                    const SizedBox(height: 10),
                                    Container(
                                      width: double.infinity,
                                      padding: const EdgeInsets.all(10),
                                      decoration: BoxDecoration(
                                        color: colors.elevatedSurface,
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            'Admin Reply',
                                            style: Theme.of(context)
                                                .textTheme
                                                .labelSmall
                                                ?.copyWith(
                                                  color: colors.isDark
                                                      ? colors.accent
                                                      : colors.success,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            msg.adminReply,
                                            style: Theme.of(context)
                                                .textTheme
                                                .bodySmall,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                  if (dateStr.isNotEmpty) ...[
                                    const SizedBox(height: 6),
                                    Text(
                                      dateStr,
                                      style: Theme.of(context)
                                          .textTheme
                                          .labelSmall
                                          ?.copyWith(color: colors.mutedText),
                                    ),
                                  ],
                                ],
                              ),
                            );
                          }).toList(),
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
