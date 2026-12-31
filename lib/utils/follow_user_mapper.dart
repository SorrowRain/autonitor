import 'dart:convert';

import '../models/twitter_user.dart';
import '../services/database.dart';

extension FollowUserMapping on FollowUser {
  /// Profile details come from the snapshot. Row identity and relationships
  /// come from the same columns used for filtering, including during replay.
  TwitterUser toTwitterUser() {
    final raw = latestRawJson;
    if (raw != null && raw.isNotEmpty) {
      try {
        return TwitterUser.fromJson(
          jsonDecode(raw) as Map<String, dynamic>,
        ).copyWith(
          restId: userId,
          avatarLocalPath: avatarLocalPath,
          bannerLocalPath: bannerLocalPath,
          isFollower: isFollower,
          isFollowing: isFollowing,
        );
      } catch (_) {
        // Older snapshots may have only the normalized columns.
      }
    }
    return TwitterUser(
      restId: userId,
      name: name,
      screenName: screenName,
      avatarUrl: avatarUrl,
      avatarLocalPath: avatarLocalPath,
      bannerUrl: bannerUrl,
      bannerLocalPath: bannerLocalPath,
      bio: bio,
      isFollower: isFollower,
      isFollowing: isFollowing,
    );
  }
}
