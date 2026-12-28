import 'package:flutter/material.dart';
import '../core/theme/evolio_colors.dart';
import '../shared/widgets/app_bottom_sheet.dart';
import '../shared/widgets/app_buttons.dart';
import '../shared/widgets/app_media.dart';
import '../shared/widgets/evo_brand_marks.dart';
import 'evopace_groups_model.dart';

enum GroupInviteAction { accept, decline }

class GroupInvitePromptSheet extends StatelessWidget {
  const GroupInvitePromptSheet({
    super.key,
    required this.invite,
    required this.isPro,
  });

  final EvoGroupPendingInvite invite;
  final bool isPro;

  static Future<GroupInviteAction?> show(
    BuildContext context, {
    required EvoGroupPendingInvite invite,
    required bool isPro,
  }) {
    return AppBottomSheet.show<GroupInviteAction>(
      context: context,
      builder: (_) => GroupInvitePromptSheet(
        invite: invite,
        isPro: isPro,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    return AppBottomSheet(
      title: 'EvoPace Group Invite',
      maxHeightFactor: 0.48,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: colors.elevatedSurface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: colors.border),
            ),
            child: Row(
              children: [
                AppAvatar(
                  contentPath: invite.inviterMediaContentPath,
                  size: 46,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        invite.groupName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context)
                            .textTheme
                            .titleMedium
                            ?.copyWith(fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${invite.inviterName}${invite.inviterCode != null ? ' (${invite.inviterCode})' : ''} invited you to track daily steps together.',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: colors.secondaryText,
                            ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (!isPro) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                EvoPassLogo(
                  size: 16,
                  color: colors.isDark ? colors.accent : colors.primaryText,
                ),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    'Evo Pass is required to join and compete in groups.',
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: colors.secondaryText,
                        ),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 18),
          PrimaryButton(
            label: isPro ? 'Accept Invite' : 'Unlock Evo Pass & Join',
            customIcon: isPro
                ? null
                : EvoPassLogo(size: 18, color: colors.accentText),
            onPressed: () =>
                Navigator.of(context).pop(GroupInviteAction.accept),
          ),
          const SizedBox(height: 10),
          SecondaryButton(
            label: 'Decline',
            onPressed: () =>
                Navigator.of(context).pop(GroupInviteAction.decline),
          ),
        ],
      ),
    );
  }
}
