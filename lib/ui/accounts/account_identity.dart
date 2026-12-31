import 'package:autonitor/models/account.dart';
import 'package:autonitor/ui/components/app_group.dart';
import 'package:autonitor/ui/components/user_avatar.dart';
import 'package:flutter/widgets.dart';

/// Shared presentation of a signed-in account, including restored accounts
/// that have an ID but no cached profile.
AppIdentity accountIdentity(
  Account account,
  String? mediaDir, {
  VoidCallback? onTap,
  String? heroTag,
  Widget? trailing,
}) => AppIdentity(
  avatar: UserAvatar(
    avatarUrl: account.avatarUrl,
    avatarLocalPath: account.avatarLocalPath,
    mediaDir: mediaDir,
    heroTag: heroTag,
    isHighQuality: true,
  ),
  name: account.name ?? account.screenName ?? account.id,
  handle: '@${account.screenName ?? account.id}',
  detail: 'ID: ${account.id}',
  trailing: trailing,
  onTap: onTap,
);
