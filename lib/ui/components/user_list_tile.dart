import 'package:autonitor/l10n/app_localizations.dart';
import 'package:autonitor/models/twitter_user.dart';
import 'package:autonitor/theme/app_ui.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import 'user_avatar.dart';

class UserListTile extends StatelessWidget {
  final TwitterUser user;
  final String? mediaDir;
  final VoidCallback? onTap;
  final String? customHeroTag;
  final String? highlightQuery;
  final String? avatarLocalPathOverride;

  const UserListTile({
    super.key,
    required this.user,
    required this.mediaDir,
    required this.onTap,
    this.customHeroTag,
    this.highlightQuery,
    this.avatarLocalPathOverride,
  });

  List<TextSpan> _buildHighlightedSpans(
    BuildContext context,
    String text,
    String? query,
    TextStyle? baseStyle,
  ) {
    if (query == null || query.trim().isEmpty) {
      return [TextSpan(text: text, style: baseStyle)];
    }

    final String lowerText = text.toLowerCase();
    final String lowerQuery = query.toLowerCase();
    final List<TextSpan> spans = [];
    int start = 0;
    int indexOfHighlight = lowerText.indexOf(lowerQuery);

    while (indexOfHighlight != -1) {
      if (indexOfHighlight > start) {
        spans.add(
          TextSpan(
            text: text.substring(start, indexOfHighlight),
            style: baseStyle,
          ),
        );
      }
      spans.add(
        TextSpan(
          text: text.substring(
            indexOfHighlight,
            indexOfHighlight + query.length,
          ),
          style: baseStyle?.copyWith(
            color: Theme.of(context).colorScheme.primary,
            fontWeight: FontWeight.bold,
          ),
        ),
      );
      start = indexOfHighlight + query.length;
      indexOfHighlight = lowerText.indexOf(lowerQuery, start);
    }

    if (start < text.length) {
      spans.add(TextSpan(text: text.substring(start), style: baseStyle));
    }
    return spans;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    final effectiveAvatarPath = avatarLocalPathOverride ?? user.avatarLocalPath;

    final avatarWidget = UserAvatar(
      avatarUrl: user.avatarUrl,
      avatarLocalPath: effectiveAvatarPath,
      mediaDir: mediaDir,
      radius: 24,
      heroTag: customHeroTag ?? 'avatar_${user.restId}',
      isHighQuality: true,
    );

    final listTile = ListTile(
      titleAlignment: ListTileTitleAlignment.top,
      onTap: user.isFollower ? null : onTap,
      leading: avatarWidget,
      title: _buildTitleRow(context, user, l10n),
      subtitle: _buildSubtitle(context, user, l10n),
    );

    final content = user.isFollower
        ? InkWell(
            onTap: onTap,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 14),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 70,
                        child: Align(
                          alignment: Alignment.centerRight,
                          child: Icon(
                            Icons.person,
                            size: 16,
                            color: Theme.of(context).hintColor,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          l10n.follows_you,
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(color: Theme.of(context).hintColor),
                        ),
                      ),
                    ],
                  ),
                ),
                IgnorePointer(child: listTile),
              ],
            ),
          )
        : listTile;

    return RepaintBoundary(child: content);
  }

  Widget _buildTitleRow(
    BuildContext context,
    TwitterUser user,
    AppLocalizations l10n,
  ) {
    final theme = Theme.of(context);

    final identity = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Flexible(
              child: Text.rich(
                TextSpan(
                  children: _buildHighlightedSpans(
                    context,
                    user.name ?? user.screenName ?? user.restId,
                    highlightQuery,
                    AppType.compactTitle.copyWith(
                      color: theme.colorScheme.onSurface,
                    ),
                  ),
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (user.isVerified)
              Padding(
                padding: const EdgeInsets.only(left: 4),
                child: const _VerifiedMark(size: 18),
              ),
            if (user.isProtected)
              Padding(
                padding: const EdgeInsets.only(left: 4),
                child: SvgPicture.asset(
                  'assets/icon/protected.svg',
                  width: 18,
                  height: 18,
                  colorFilter: ColorFilter.mode(
                    theme.colorScheme.onSurface,
                    BlendMode.srcIn,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 2),
        Text.rich(
          TextSpan(
            children: _buildHighlightedSpans(
              context,
              '@${user.screenName ?? user.restId}',
              highlightQuery,
              theme.textTheme.bodyMedium?.copyWith(color: theme.hintColor),
            ),
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
    if (!user.isFollowing) return identity;

    final badge = Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppMetrics.rowGap,
        vertical: 5,
      ),
      decoration: BoxDecoration(
        color: theme.canvasColor,
        border: Border.all(color: theme.dividerColor, width: 1.5),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        l10n.following,
        style: AppType.footnote.copyWith(fontWeight: FontWeight.bold),
      ),
    );
    if (AppMetrics.stackValue(context)) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: AppMetrics.smallGap,
        children: [identity, badge],
      );
    }
    return Row(
      spacing: AppMetrics.smallGap,
      children: [
        Expanded(child: identity),
        badge,
      ],
    );
  }

  Widget _buildSubtitle(
    BuildContext context,
    TwitterUser user,
    AppLocalizations l10n,
  ) {
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (user.automatedScreenName != null)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SvgPicture.asset(
                      'assets/icon/bot.svg',
                      width: 16,
                      height: 16,
                      colorFilter: ColorFilter.mode(
                        Theme.of(context).hintColor,
                        BlendMode.srcIn,
                      ),
                      placeholderBuilder: (_) =>
                          const SizedBox(width: 16, height: 16),
                    ),
                    const SizedBox(width: 4),
                    ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: MediaQuery.of(context).size.width * 0.6,
                      ),
                      child: Text(
                        l10n.automated,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        softWrap: false,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Theme.of(context).hintColor,
                        ),
                      ),
                    ),
                  ],
                ),
              if (user.parodyCommentaryFanLabel != null &&
                  user.parodyCommentaryFanLabel != "None")
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SvgPicture.asset(
                      'assets/icon/mask.svg',
                      width: 16,
                      height: 16,
                      placeholderBuilder: (_) =>
                          const SizedBox(width: 16, height: 16),
                    ),
                    const SizedBox(width: 4),
                    ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: MediaQuery.of(context).size.width * 0.6,
                      ),
                      child: Text(
                        user.parodyCommentaryFanLabel!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        softWrap: false,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Theme.of(context).hintColor,
                        ),
                      ),
                    ),
                  ],
                ),
            ],
          ),

          if (user.bio?.isNotEmpty == true && user.bio != null)
            _buildBio(context, user.bio!),
        ],
      ),
    );
  }

  Widget _buildBio(BuildContext context, String bio) {
    bio = bio.replaceAll(RegExp(r'\s+'), ' ').trim();

    final bool isMatch =
        highlightQuery != null &&
        highlightQuery!.trim().isNotEmpty &&
        bio.toLowerCase().contains(highlightQuery!.toLowerCase());

    if (isMatch) {
      return Text.rich(
        TextSpan(
          children: _buildHighlightedSpans(
            context,
            bio,
            highlightQuery,
            Theme.of(context).textTheme.bodyMedium,
          ),
        ),
      );
    }

    return Text(
      bio,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: Theme.of(context).textTheme.bodyMedium,
    );
  }
}

class _VerifiedMark extends StatelessWidget {
  const _VerifiedMark({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) => SvgPicture.asset(
    'assets/icon/verified.svg',
    width: size,
    height: size,
    colorFilter: const ColorFilter.mode(Color(0xFF1DA1F2), BlendMode.srcIn),
  );
}

/// Horizontal, compact alternative to the full result row.
class RecentUserStrip extends StatelessWidget {
  const RecentUserStrip({
    super.key,
    required this.users,
    required this.mediaDir,
    required this.onOpen,
  });

  final List<TwitterUser> users;
  final String? mediaDir;
  final void Function(TwitterUser, String)? onOpen;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    return SizedBox(
      height: 78 + MediaQuery.textScalerOf(context).scale(32),
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: users.length,
        separatorBuilder: (_, _) => const SizedBox(width: 14),
        itemBuilder: (context, index) {
          final user = users[index];
          final heroTag = 'recent_user_${user.restId}';
          return SizedBox(
            width: 78,
            child: InkWell(
              borderRadius: BorderRadius.circular(AppMetrics.fieldRadius),
              onTap: onOpen == null ? null : () => onOpen!(user, heroTag),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  UserAvatar(
                    avatarUrl: user.avatarUrl,
                    avatarLocalPath: user.avatarLocalPath,
                    mediaDir: mediaDir,
                    radius: 26,
                    heroTag: heroTag,
                  ),
                  const SizedBox(height: 6),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Flexible(
                        child: Text(
                          user.name ?? user.screenName ?? user.restId,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontWeight: FontWeight.bold,
                            color: cs.onSurface,
                          ),
                        ),
                      ),
                      if (user.isVerified)
                        Padding(
                          padding: const EdgeInsets.only(left: 2),
                          child: const _VerifiedMark(size: 13),
                        ),
                    ],
                  ),
                  Text(
                    '@${user.screenName ?? user.restId}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: cs.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
