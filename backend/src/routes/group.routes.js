import { Router } from 'express';
import { z } from 'zod';
import { groupController } from '../controllers/group.controller.js';
import { requireAuth, requirePro } from '../middleware/auth.middleware.js';
import { validate } from '../middleware/validate.middleware.js';
import { objectIdSchema } from '../validators/common.validator.js';
import {
  createGroupSchema,
  inviteMemberSchema,
  lookupUserQuerySchema,
  respondInviteSchema,
} from '../validators/group.validator.js';

const router = Router();
router.use(requireAuth);

// Pending invites remain readable for notifications & decline; ACCEPT checks Evo Pass.
router.get('/invites/pending', groupController.listPendingInvites);
router.post(
  '/invites/:inviteId/respond',
  validate({
    params: z.object({ inviteId: objectIdSchema }),
    body: respondInviteSchema,
  }),
  groupController.respondInvite
);

// All group management & leaderboard routes are Evo Pass (Pro) features.
router.use(requirePro);

router.get('/', groupController.listGroups);
router.post(
  '/',
  validate({ body: createGroupSchema }),
  groupController.createGroup
);
router.get(
  '/lookup',
  validate({ query: lookupUserQuerySchema }),
  groupController.lookupUser
);
router.get(
  '/:groupId',
  validate({ params: z.object({ groupId: objectIdSchema }) }),
  groupController.getGroupDetails
);
router.post(
  '/:groupId/invite',
  validate({
    params: z.object({ groupId: objectIdSchema }),
    body: inviteMemberSchema,
  }),
  groupController.inviteMember
);
router.delete(
  '/:groupId/members/:memberId',
  validate({
    params: z.object({
      groupId: objectIdSchema,
      memberId: objectIdSchema,
    }),
  }),
  groupController.removeMember
);

export default router;
