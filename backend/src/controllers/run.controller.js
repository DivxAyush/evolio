import { runService } from '../services/run.service.js';
import { sendSuccess } from '../utils/response.js';
import { recordMetric, trackServerEvent } from '../utils/telemetry.js';

export const runController = {
  async createRun(req, res, next) {
    try {
      const run = await runService.createRun(
        req.user.id,
        req.user.timezone,
        req.body
      );
      recordMetric('runs.synced', 1, { outcome: 'success' });
      trackServerEvent(
        'run_synced',
        { distanceMeters: run?.distanceMeters || 0 },
        req
      );
      return sendSuccess(res, {
        statusCode: 201,
        message: 'Run activity saved.',
        data: { run },
      });
    } catch (err) {
      recordMetric('runs.synced', 1, { outcome: 'error' });
      return next(err);
    }
  },

  async listRuns(req, res, next) {
    try {
      const runs = await runService.listRuns(req.user.id, req.query);
      return sendSuccess(res, {
        data: { runs },
      });
    } catch (err) {
      return next(err);
    }
  },

  async getSummary(req, res, next) {
    try {
      const summary = await runService.getDashboardRunSummary(
        req.user.id,
        req.user.timezone
      );
      return sendSuccess(res, {
        data: { summary },
      });
    } catch (err) {
      return next(err);
    }
  },

  async getCalendar(req, res, next) {
    try {
      const calendar = await runService.getRunCalendar(
        req.user.id,
        req.user.timezone,
        req.query
      );
      return sendSuccess(res, {
        data: calendar,
      });
    } catch (err) {
      return next(err);
    }
  },

  async getDashboard(req, res, next) {
    try {
      const dashboard = await runService.getEvoPaceDashboard(
        req.user.id,
        req.user.timezone,
        req.query
      );
      return sendSuccess(res, {
        data: { dashboard },
      });
    } catch (err) {
      return next(err);
    }
  },

  async syncSteps(req, res, next) {
    try {
      const result = await runService.syncDailySteps(
        req.user.id,
        req.user.timezone,
        req.body
      );
      return sendSuccess(res, {
        message: 'Steps synced.',
        data: result,
      });
    } catch (err) {
      return next(err);
    }
  },

  async deleteRun(req, res, next) {
    try {
      const result = await runService.deleteRun(
        req.user.id,
        req.params.runId
      );
      return sendSuccess(res, {
        message: 'Run activity deleted.',
        data: result,
      });
    } catch (err) {
      return next(err);
    }
  },
};
