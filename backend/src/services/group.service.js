import { DailyStepLog } from '../models/DailyStepLog.js';
import { EvoGroup } from '../models/EvoGroup.js';
import { EvoGroupInvite } from '../models/EvoGroupInvite.js';
import { Run } from '../models/Run.js';
import { User } from '../models/User.js';
import { getTodayLocalDate } from '../utils/date.js';
import {
  ConflictError,
  ForbiddenError,
  NotFoundError,
  ValidationError,
} from '../utils/errors.js';

const MAX_GROUP_MEMBERS = 50;

function escapeRegex(value) {
  return value.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
}

async function computeTodayStatsForMembers(memberUsers, fallbackTimezone, now = new Date()) {
  if (!memberUsers.length) return new Map();

  const dateByUserId = new Map();
  const uniqueDates = new Set();
  const memberIds = [];

  for (const u of memberUsers) {
    const uid = u._id.toString();
    memberIds.push(u._id);
    const localDate = getTodayLocalDate(u.timezone || fallbackTimezone, now);
    dateByUserId.set(uid, localDate);
    uniqueDates.add(localDate);
  }

  const dateList = Array.from(uniqueDates);
  const [stepLogs, runs] = await Promise.all([
    DailyStepLog.find({
      userId: { $in: memberIds },
      localDate: { $in: dateList },
    })
      .select('userId localDate steps distanceMeters')
      .lean()
      .exec(),
    Run.find({
      userId: { $in: memberIds },
      localDate: { $in: dateList },
    })
      .select('userId localDate steps distanceMeters')
      .lean()
      .exec(),
  ]);

  const logByKey = new Map();
  for (const log of stepLogs) {
    const uid = log.userId.toString();
    if (dateByUserId.get(uid) === log.localDate) {
      logByKey.set(uid, {
        steps: Math.round(Number(log.steps) || 0),
        distanceMeters: Math.round(Number(log.distanceMeters) || 0),
      });
    }
  }

  const runSumByUid = new Map();
  for (const r of runs) {
    const uid = r.userId.toString();
    if (dateByUserId.get(uid) !== r.localDate) continue;
    const prev = runSumByUid.get(uid) || { steps: 0, distanceMeters: 0 };
    prev.steps += Number(r.steps) || 0;
    prev.distanceMeters += Number(r.distanceMeters) || 0;
    runSumByUid.set(uid, prev);
  }

  const statsMap = new Map();
  for (const u of memberUsers) {
    const uid = u._id.toString();
    const l = logByKey.get(uid);
    const rs = runSumByUid.get(uid);
    const steps = Math.max(
      Math.round(l?.steps || 0),
      Math.round(rs?.steps || 0)
    );
    const distanceMeters = Math.max(
      Math.round(l?.distanceMeters || 0),
      Math.round(rs?.distanceMeters || 0)
    );
    statsMap.set(uid, { steps, distanceMeters });
  }
  return statsMap;
}

function buildRankedLeaderboard(memberUsers, statsMap, ownerIdStr) {
  const entries = memberUsers.map((u) => {
    const uid = u._id.toString();
    const st = statsMap.get(uid) || { steps: 0, distanceMeters: 0 };
    return {
      userId: uid,
      fullName: u.fullName,
      userCode: u.userCode || null,
      profileMediaId: u.profileMediaId ? u.profileMediaId.toString() : null,
      isOwner: uid === ownerIdStr,
      todaySteps: st.steps,
      todayDistanceMeters: st.distanceMeters,
    };
  });

  entries.sort((a, b) => {
    if (b.todaySteps !== a.todaySteps) return b.todaySteps - a.todaySteps;
    if (b.todayDistanceMeters !== a.todayDistanceMeters) {
      return b.todayDistanceMeters - a.todayDistanceMeters;
    }
    return a.fullName.localeCompare(b.fullName);
  });

  return entries.map((entry, idx) => ({
    ...entry,
    // Strictly rank Top 3 (Olympic podium); ranks 4+ stay unranked in list.
    rank: idx < 3 ? idx + 1 : null,
  }));
}

export const groupService = {
  async createGroup(ownerId, { name }) {
    const group = await EvoGroup.create({
      name: name.trim(),
      ownerId,
      memberIds: [ownerId],
    });
    return {
      id: group._id.toString(),
      name: group.name,
      ownerId: group.ownerId.toString(),
      isOwner: true,
      membersCount: 1,
      createdAt: group.createdAt,
    };
  },

  async listMyGroups(userId, fallbackTimezone, now = new Date()) {
    const groups = await EvoGroup.find({ memberIds: userId })
      .sort({ updatedAt: -1 })
      .lean()
      .exec();

    if (!groups.length) return [];

    const allMemberIds = new Set();
    for (const g of groups) {
      for (const m of g.memberIds || []) {
        allMemberIds.add(m.toString());
      }
    }

    const users = await User.find({ _id: { $in: Array.from(allMemberIds) } })
      .select('_id fullName userCode profileMediaId timezone')
      .lean()
      .exec();
    const userById = new Map(users.map((u) => [u._id.toString(), u]));
    const statsMap = await computeTodayStatsForMembers(
      users,
      fallbackTimezone,
      now
    );

    return groups.map((g) => {
      const ownerIdStr = g.ownerId.toString();
      const memberUsers = (g.memberIds || [])
        .map((id) => userById.get(id.toString()))
        .filter(Boolean);
      const ranked = buildRankedLeaderboard(memberUsers, statsMap, ownerIdStr);
      const me = ranked.find((r) => r.userId === userId);
      const leader = ranked[0] || null;
      return {
        id: g._id.toString(),
        name: g.name,
        ownerId: ownerIdStr,
        isOwner: ownerIdStr === userId,
        membersCount: memberUsers.length,
        myRank: me?.rank ?? null,
        myTodaySteps: me?.todaySteps ?? 0,
        leaderName: leader?.fullName ?? null,
        leaderSteps: leader?.todaySteps ?? 0,
        updatedAt: g.updatedAt,
      };
    });
  },

  async lookupUserByCode(callerId, rawCode) {
    const code = rawCode.trim().toUpperCase();
    const regex = new RegExp(`^${escapeRegex(code)}`);
    const users = await User.find({
      _id: { $ne: callerId },
      role: 'USER',
      userCode: regex,
    })
      .select('_id fullName userCode profileMediaId proExpiresAt')
      .limit(8)
      .lean()
      .exec();

    const nowMs = Date.now();
    return users.map((u) => ({
      id: u._id.toString(),
      fullName: u.fullName,
      userCode: u.userCode,
      profileMediaId: u.profileMediaId ? u.profileMediaId.toString() : null,
      isPro: Boolean(u.proExpiresAt && new Date(u.proExpiresAt).getTime() > nowMs),
    }));
  },

  async inviteMember(ownerId, groupId, { userCode, targetUserId }) {
    const group = await EvoGroup.findById(groupId).lean().exec();
    if (!group) throw new NotFoundError('Group not found.');
    if (group.ownerId.toString() !== ownerId) {
      throw new ForbiddenError('Only the group owner can invite members.');
    }
    if ((group.memberIds || []).length >= MAX_GROUP_MEMBERS) {
      throw new ValidationError(
        `Groups can have at most ${MAX_GROUP_MEMBERS} members.`
      );
    }

    const query = targetUserId
      ? { _id: targetUserId, role: 'USER' }
      : { userCode: userCode.trim().toUpperCase(), role: 'USER' };
    const targetUser = await User.findOne(query)
      .select('_id fullName userCode profileMediaId')
      .lean()
      .exec();
    if (!targetUser) {
      throw new NotFoundError('No user found with that User ID.');
    }

    const targetIdStr = targetUser._id.toString();
    if (targetIdStr === ownerId) {
      throw new ValidationError('You are already the owner of this group.');
    }
    if ((group.memberIds || []).some((m) => m.toString() === targetIdStr)) {
      throw new ConflictError(`${targetUser.fullName} is already in this group.`);
    }

    const invite = await EvoGroupInvite.findOneAndUpdate(
      { groupId: group._id, inviteeId: targetUser._id },
      {
        $set: {
          inviterId: ownerId,
          status: 'PENDING',
        },
      },
      { upsert: true, new: true }
    )
      .lean()
      .exec();

    return {
      id: invite._id.toString(),
      groupId: group._id.toString(),
      groupName: group.name,
      invitee: {
        id: targetIdStr,
        fullName: targetUser.fullName,
        userCode: targetUser.userCode,
        profileMediaId: targetUser.profileMediaId
          ? targetUser.profileMediaId.toString()
          : null,
      },
      status: invite.status,
      createdAt: invite.createdAt,
    };
  },

  async listPendingInvites(userId) {
    const invites = await EvoGroupInvite.find({
      inviteeId: userId,
      status: 'PENDING',
    })
      .sort({ createdAt: -1 })
      .populate('groupId', 'name memberIds')
      .populate('inviterId', 'fullName userCode profileMediaId')
      .lean()
      .exec();

    return invites
      .filter((inv) => inv.groupId && inv.inviterId)
      .map((inv) => ({
        id: inv._id.toString(),
        groupId: inv.groupId._id.toString(),
        groupName: inv.groupId.name,
        membersCount: Array.isArray(inv.groupId.memberIds)
          ? inv.groupId.memberIds.length
          : 1,
        inviterName: inv.inviterId.fullName,
        inviterCode: inv.inviterId.userCode || null,
        inviterProfileMediaId: inv.inviterId.profileMediaId
          ? inv.inviterId.profileMediaId.toString()
          : null,
        createdAt: inv.createdAt,
      }));
  },

  async respondToInvite(userId, inviteId, { action, isPro }) {
    const invite = await EvoGroupInvite.findOne({
      _id: inviteId,
      inviteeId: userId,
      status: 'PENDING',
    }).exec();

    if (!invite) {
      throw new NotFoundError('Group invitation not found or already handled.');
    }

    if (action === 'DECLINE') {
      invite.status = 'DECLINED';
      await invite.save();
      return {
        inviteId: invite._id.toString(),
        groupId: invite.groupId.toString(),
        status: 'DECLINED',
      };
    }

    if (!isPro) {
      throw new ForbiddenError(
        'Evo Pass subscription required to join EvoPace Groups.',
        'PRO_REQUIRED'
      );
    }

    const group = await EvoGroup.findByIdAndUpdate(
      invite.groupId,
      { $addToSet: { memberIds: userId } },
      { new: true }
    )
      .lean()
      .exec();

    if (!group) {
      throw new NotFoundError('This group no longer exists.');
    }

    invite.status = 'ACCEPTED';
    await invite.save();

    return {
      inviteId: invite._id.toString(),
      groupId: group._id.toString(),
      groupName: group.name,
      status: 'ACCEPTED',
    };
  },

  async getGroupDetails(userId, groupId, fallbackTimezone, now = new Date()) {
    const group = await EvoGroup.findById(groupId).lean().exec();
    if (!group) throw new NotFoundError('Group not found.');

    const isMember = (group.memberIds || []).some(
      (id) => id.toString() === userId
    );
    if (!isMember) {
      throw new ForbiddenError('You are not a member of this group.');
    }

    const ownerIdStr = group.ownerId.toString();
    const isOwner = ownerIdStr === userId;

    const memberUsers = await User.find({ _id: { $in: group.memberIds } })
      .select('_id fullName userCode profileMediaId timezone')
      .lean()
      .exec();

    const statsMap = await computeTodayStatsForMembers(
      memberUsers,
      fallbackTimezone,
      now
    );
    const leaderboard = buildRankedLeaderboard(
      memberUsers,
      statsMap,
      ownerIdStr
    );

    let pendingInvites = [];
    if (isOwner) {
      const pendingDocs = await EvoGroupInvite.find({
        groupId: group._id,
        status: 'PENDING',
      })
        .populate('inviteeId', 'fullName userCode profileMediaId')
        .sort({ createdAt: -1 })
        .lean()
        .exec();

      pendingInvites = pendingDocs
        .filter((d) => d.inviteeId)
        .map((d) => ({
          id: d._id.toString(),
          inviteeId: d.inviteeId._id.toString(),
          fullName: d.inviteeId.fullName,
          userCode: d.inviteeId.userCode || null,
          profileMediaId: d.inviteeId.profileMediaId
            ? d.inviteeId.profileMediaId.toString()
            : null,
        }));
    }

    return {
      group: {
        id: group._id.toString(),
        name: group.name,
        ownerId: ownerIdStr,
        isOwner,
        membersCount: leaderboard.length,
        leaderboard,
        pendingInvites,
      },
    };
  },

  async removeMemberOrLeave(actorId, groupId, targetMemberId) {
    const group = await EvoGroup.findById(groupId).exec();
    if (!group) throw new NotFoundError('Group not found.');

    const ownerIdStr = group.ownerId.toString();
    if (targetMemberId !== actorId && ownerIdStr !== actorId) {
      throw new ForbiddenError('Only the group owner can remove members.');
    }

    if (targetMemberId === ownerIdStr) {
      await Promise.all([
        EvoGroupInvite.deleteMany({ groupId: group._id }),
        EvoGroup.deleteOne({ _id: group._id }),
      ]);
      return { deletedGroupId: group._id.toString() };
    }

    group.memberIds = group.memberIds.filter(
      (id) => id.toString() !== targetMemberId
    );
    await group.save();
    await EvoGroupInvite.deleteMany({
      groupId: group._id,
      inviteeId: targetMemberId,
    });
    return { removedUserId: targetMemberId };
  },
};
