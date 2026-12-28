class EvoGroupSummary {
  const EvoGroupSummary({
    required this.id,
    required this.name,
    required this.ownerId,
    required this.isOwner,
    required this.membersCount,
    this.myRank,
    this.myTodaySteps = 0,
    this.leaderName,
    this.leaderSteps = 0,
  });

  final String id;
  final String name;
  final String ownerId;
  final bool isOwner;
  final int membersCount;
  final int? myRank;
  final int myTodaySteps;
  final String? leaderName;
  final int leaderSteps;

  factory EvoGroupSummary.fromJson(Map<String, dynamic> json) {
    return EvoGroupSummary(
      id: (json['id'] as String?) ?? '',
      name: (json['name'] as String?) ?? 'Group',
      ownerId: (json['ownerId'] as String?) ?? '',
      isOwner: (json['isOwner'] as bool?) ?? false,
      membersCount: (json['membersCount'] as num?)?.toInt() ?? 1,
      myRank: (json['myRank'] as num?)?.toInt(),
      myTodaySteps: (json['myTodaySteps'] as num?)?.toInt() ?? 0,
      leaderName: json['leaderName'] as String?,
      leaderSteps: (json['leaderSteps'] as num?)?.toInt() ?? 0,
    );
  }
}

class EvoGroupMemberRank {
  const EvoGroupMemberRank({
    required this.userId,
    required this.fullName,
    this.userCode,
    this.profileMediaId,
    this.isOwner = false,
    this.todaySteps = 0,
    this.todayDistanceMeters = 0,
    this.rank,
  });

  final String userId;
  final String fullName;
  final String? userCode;
  final String? profileMediaId;
  final bool isOwner;
  final int todaySteps;
  final int todayDistanceMeters;
  final int? rank;

  String? get profileMediaContentPath =>
      profileMediaId != null ? '/media/$profileMediaId/content' : null;

  factory EvoGroupMemberRank.fromJson(Map<String, dynamic> json) {
    return EvoGroupMemberRank(
      userId: (json['userId'] as String?) ?? '',
      fullName: (json['fullName'] as String?) ?? 'Member',
      userCode: json['userCode'] as String?,
      profileMediaId: json['profileMediaId'] as String?,
      isOwner: (json['isOwner'] as bool?) ?? false,
      todaySteps: (json['todaySteps'] as num?)?.toInt() ?? 0,
      todayDistanceMeters: (json['todayDistanceMeters'] as num?)?.toInt() ?? 0,
      rank: (json['rank'] as num?)?.toInt(),
    );
  }
}

class EvoGroupPendingInvite {
  const EvoGroupPendingInvite({
    required this.id,
    required this.groupId,
    required this.groupName,
    required this.membersCount,
    required this.inviterName,
    this.inviterCode,
    this.inviterProfileMediaId,
  });

  final String id;
  final String groupId;
  final String groupName;
  final int membersCount;
  final String inviterName;
  final String? inviterCode;
  final String? inviterProfileMediaId;

  String? get inviterMediaContentPath => inviterProfileMediaId != null
      ? '/media/$inviterProfileMediaId/content'
      : null;

  factory EvoGroupPendingInvite.fromJson(Map<String, dynamic> json) {
    return EvoGroupPendingInvite(
      id: (json['id'] as String?) ?? '',
      groupId: (json['groupId'] as String?) ?? '',
      groupName: (json['groupName'] as String?) ?? 'Group',
      membersCount: (json['membersCount'] as num?)?.toInt() ?? 1,
      inviterName: (json['inviterName'] as String?) ?? 'Friend',
      inviterCode: json['inviterCode'] as String?,
      inviterProfileMediaId: json['inviterProfileMediaId'] as String?,
    );
  }
}

class EvoGroupOutgoingInvite {
  const EvoGroupOutgoingInvite({
    required this.id,
    required this.inviteeId,
    required this.fullName,
    this.userCode,
    this.profileMediaId,
  });

  final String id;
  final String inviteeId;
  final String fullName;
  final String? userCode;
  final String? profileMediaId;

  factory EvoGroupOutgoingInvite.fromJson(Map<String, dynamic> json) {
    return EvoGroupOutgoingInvite(
      id: (json['id'] as String?) ?? '',
      inviteeId: (json['inviteeId'] as String?) ?? '',
      fullName: (json['fullName'] as String?) ?? 'User',
      userCode: json['userCode'] as String?,
      profileMediaId: json['profileMediaId'] as String?,
    );
  }
}

class EvoGroupDetail {
  const EvoGroupDetail({
    required this.id,
    required this.name,
    required this.ownerId,
    required this.isOwner,
    required this.membersCount,
    required this.leaderboard,
    this.pendingInvites = const [],
  });

  final String id;
  final String name;
  final String ownerId;
  final bool isOwner;
  final int membersCount;
  final List<EvoGroupMemberRank> leaderboard;
  final List<EvoGroupOutgoingInvite> pendingInvites;

  factory EvoGroupDetail.fromJson(Map<String, dynamic> json) {
    final lbRaw = (json['leaderboard'] as List?) ?? [];
    final invRaw = (json['pendingInvites'] as List?) ?? [];
    return EvoGroupDetail(
      id: (json['id'] as String?) ?? '',
      name: (json['name'] as String?) ?? 'Group',
      ownerId: (json['ownerId'] as String?) ?? '',
      isOwner: (json['isOwner'] as bool?) ?? false,
      membersCount: (json['membersCount'] as num?)?.toInt() ?? 0,
      leaderboard: lbRaw
          .whereType<Map<String, dynamic>>()
          .map(EvoGroupMemberRank.fromJson)
          .toList(),
      pendingInvites: invRaw
          .whereType<Map<String, dynamic>>()
          .map(EvoGroupOutgoingInvite.fromJson)
          .toList(),
    );
  }
}

class UserLookupCandidate {
  const UserLookupCandidate({
    required this.id,
    required this.fullName,
    required this.userCode,
    this.profileMediaId,
    this.isPro = false,
  });

  final String id;
  final String fullName;
  final String userCode;
  final String? profileMediaId;
  final bool isPro;

  String? get profileMediaContentPath =>
      profileMediaId != null ? '/media/$profileMediaId/content' : null;

  factory UserLookupCandidate.fromJson(Map<String, dynamic> json) {
    return UserLookupCandidate(
      id: (json['id'] as String?) ?? '',
      fullName: (json['fullName'] as String?) ?? 'User',
      userCode: (json['userCode'] as String?) ?? '',
      profileMediaId: json['profileMediaId'] as String?,
      isPro: (json['isPro'] as bool?) ?? false,
    );
  }
}
