import 'package:autonitor/services/database.dart';
import 'package:autonitor/utils/follow_user_mapper.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  FollowUser row(String? raw) => FollowUser(
    ownerId: 'owner',
    userId: 'a',
    name: 'Stored',
    latestRawJson: raw,
    avatarLocalPath: 'avatar',
    bannerLocalPath: 'banner',
    isFollower: true,
    isFollowing: false,
  );

  test(
    'snapshot details keep the row identity, relations and local images',
    () {
      final user = row(
        '{"name":"Snapshot","is_following":true,"is_verified":true}',
      ).toTwitterUser();
      expect(user.name, 'Snapshot');
      expect(user.isVerified, isTrue);
      expect(user.restId, 'a');
      expect(user.isFollower, isTrue);
      expect(user.isFollowing, isFalse);
      expect(user.avatarLocalPath, 'avatar');
      expect(user.bannerLocalPath, 'banner');
    },
  );

  test('missing and malformed snapshots use normalized columns', () {
    for (final raw in [null, '', 'invalid', '[]']) {
      final user = row(raw).toTwitterUser();
      expect(user.name, 'Stored');
      expect(user.isFollower, isTrue);
      expect(user.restId, 'a');
    }
  });
}
