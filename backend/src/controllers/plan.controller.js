import { planService } from '../services/plan.service.js';
import { sendSuccess } from '../utils/response.js';

export const planController = {
  async list(req, res, next) {
    try {
      const plans = await planService.listPlans(req.user.id, req.query);
      return sendSuccess(res, {
        message: 'Plans fetched successfully.',
        data: { plans },
      });
    } catch (err) {
      return next(err);
    }
  },

  async create(req, res, next) {
    try {
      const plan = await planService.createPlan(
        req.user.id,
        req.user.timezone,
        req.body
      );
      return sendSuccess(res, {
        statusCode: 201,
        message: 'Plan created successfully.',
        data: { plan },
      });
    } catch (err) {
      return next(err);
    }
  },

  async getById(req, res, next) {
    try {
      const plan = await planService.getPlanDetails(req.user.id, req.params.planId);
      return sendSuccess(res, {
        message: 'Plan details fetched successfully.',
        data: { plan },
      });
    } catch (err) {
      return next(err);
    }
  },

  async update(req, res, next) {
    try {
      const plan = await planService.updatePlan(
        req.user.id,
        req.params.planId,
        req.body
      );
      return sendSuccess(res, {
        message: 'Plan updated successfully.',
        data: { plan },
      });
    } catch (err) {
      return next(err);
    }
  },

  async remove(req, res, next) {
    try {
      const result = await planService.archivePlan(req.user.id, req.params.planId);
      return sendSuccess(res, {
        message: 'Plan archived successfully.',
        data: result,
      });
    } catch (err) {
      return next(err);
    }
  },
};
