import { groupService } from '../services/group.service.js';
import { sendSuccess } from '../utils/response.js';

export const groupController = {
  async listGroups(req, res, next) {
    try {
      const groups = await groupService.listMyGroups(
        req.user.id,
        req.user.timezone
      );
      return sendSuccess(res, { data: { groups } });
    } catch (err) {
      return next(err);
    }
  },

  async createGroup(req, res, next) {
    try {
      const group = await groupService.createGroup(req.user.id, req.body);
      return sendSuccess(res, {
        statusCode: 201,
        message: 'Group created.',
        data: { group },
      });
    } catch (err) {
      return next(err);
    }
  },

  async lookupUser(req, res, next) {
    try {
      const users = await groupService.lookupUserByCode(
        req.user.id,
        req.query.code
      );
      return sendSuccess(res, { data: { users } });
    } catch (err) {
      return next(err);
    }
  },

  async listPendingInvites(req, res, next) {
    try {
      const invites = await groupService.listPendingInvites(req.user.id);
      return sendSuccess(res, { data: { invites } });
    } catch (err) {
      return next(err);
    }
  },

  async respondInvite(req, res, next) {
    try {
      const result = await groupService.respondToInvite(
        req.user.id,
        req.params.inviteId,
        {
          action: req.body.action,
          isPro: req.user.isPro || req.user.isAdmin,
        }
      );
      return sendSuccess(res, {
        message:
          result.status === 'ACCEPTED'
            ? `Joined ${result.groupName}.`
            : 'Invitation declined.',
        data: result,
      });
    } catch (err) {
      return next(err);
    }
  },

  async getGroupDetails(req, res, next) {
    try {
      const data = await groupService.getGroupDetails(
        req.user.id,
        req.params.groupId,
        req.user.timezone
      );
      return sendSuccess(res, { data });
    } catch (err) {
      return next(err);
    }
  },

  async inviteMember(req, res, next) {
    try {
      const invite = await groupService.inviteMember(
        req.user.id,
        req.params.groupId,
        req.body
      );
      return sendSuccess(res, {
        statusCode: 201,
        message: `Invite sent to ${invite.invitee.fullName}.`,
        data: { invite },
      });
    } catch (err) {
      return next(err);
    }
  },

  async removeMember(req, res, next) {
    try {
      const result = await groupService.removeMemberOrLeave(
        req.user.id,
        req.params.groupId,
        req.params.memberId || req.user.id
      );
      return sendSuccess(res, {
        message: 'Updated group membership.',
        data: result,
      });
    } catch (err) {
      return next(err);
    }
  },
};
