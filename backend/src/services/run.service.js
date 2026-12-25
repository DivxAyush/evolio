import { Run } from '../models/Run.js';
import { userRepository } from '../repositories/user.repository.js';
import {
  enumerateLocalDates,
  getMonthRange,
  getTodayLocalDate,
  isValidLocalDate,
} from '../utils/date.js';
import { NotFoundError, ValidationError } from '../utils/errors.js';

const MAX_STORED_ROUTE_POINTS = 280;

export function downsampleRoutePoints(points, maxPoints = MAX_STORED_ROUTE_POINTS) {
  if (!Array.isArray(points) || points.length <= maxPoints) {
    return Array.isArray(points) ? points : [];
  }
  const result = [points[0]];
  const innerTarget = maxPoints - 2;
  const span = points.length - 2;
  for (let i = 1; i <= innerTarget; i += 1) {
    const idx = Math.round((i * span) / (innerTarget + 1));
    result.push(points[idx]);
  }
  result.push(points[points.length - 1]);
  return result;
}

function serializeRun(run, { includeRoute = true } = {}) {
  return {
    id: run._id.toString(),
    clientRunId: run.clientRunId,
    title: run.title || 'Run',
    localDate: run.localDate,
    startedAt: run.startedAt,
    endedAt: run.endedAt,
    durationSeconds: Math.round(run.durationSeconds || 0),
    movingSeconds: Math.round(run.movingSeconds || 0),
    distanceMeters: Math.round(run.distanceMeters || 0),
    avgPaceSecondsPerKm: Math.round(run.avgPaceSecondsPerKm || 0),
    bestPaceSecondsPerKm: Math.round(run.bestPaceSecondsPerKm || 0),
    caloriesBurned: Math.round(run.caloriesBurned || 0),
    ignoredVehicleSeconds: Math.round(run.ignoredVehicleSeconds || 0),
    splits: Array.isArray(run.splits) ? run.splits : [],
    routePoints: includeRoute && Array.isArray(run.routePoints) ? run.routePoints : [],
    createdAt: run.createdAt,
  };
}

function deriveDefaultRunTitle(dateIso, startedAt) {
  const hour = new Date(startedAt).getHours();
  if (hour < 11) return 'Morning Run';
  if (hour < 16) return 'Afternoon Run';
  if (hour < 20) return 'Evening Run';
  return 'Night Run';
}

export const runService = {
  async createRun(userId, userTimezone, payload) {
    const user = await userRepository.findById(userId);
    if (!user) throw new NotFoundError('User not found.');

    const tz = user.timezone || userTimezone;
    const localDate = payload.localDate || getTodayLocalDate(tz, new Date(payload.startedAt));
    if (!isValidLocalDate(localDate)) {
      throw new ValidationError('Invalid run localDate.', [
        { field: 'localDate', message: 'Expected YYYY-MM-DD format.' },
      ]);
    }

    const existing = await Run.findOne({
      userId,
      clientRunId: payload.clientRunId,
    })
      .lean()
      .exec();
    if (existing) {
      return serializeRun(existing);
    }

    const distKm = payload.distanceMeters / 1000;
    const avgPace =
      payload.avgPaceSecondsPerKm > 0
        ? Math.round(payload.avgPaceSecondsPerKm)
        : distKm > 0.01
          ? Math.round(payload.movingSeconds / distKm)
          : 0;
    const weight = user.weightKg || 68;
    const calories =
      payload.caloriesBurned > 0
        ? Math.round(payload.caloriesBurned)
        : Math.max(1, Math.round(weight * distKm * 1.036));

    const created = await Run.create({
      userId,
      clientRunId: payload.clientRunId,
      title: payload.title?.trim() || deriveDefaultRunTitle(localDate, payload.startedAt),
      localDate,
      startedAt: new Date(payload.startedAt),
      endedAt: new Date(payload.endedAt),
      durationSeconds: payload.durationSeconds,
      movingSeconds: payload.movingSeconds,
      distanceMeters: payload.distanceMeters,
      avgPaceSecondsPerKm: avgPace,
      bestPaceSecondsPerKm: Math.round(payload.bestPaceSecondsPerKm || avgPace),
      caloriesBurned: calories,
      ignoredVehicleSeconds: payload.ignoredVehicleSeconds || 0,
      splits: payload.splits || [],
      routePoints: downsampleRoutePoints(payload.routePoints),
    });

    return serializeRun(created.toObject());
  },

  async listRuns(userId, { date = null, limit = 30 } = {}) {
    const filter = { userId };
    if (date) {
      filter.localDate = date;
    }
    const runs = await Run.find(filter)
      .sort({ startedAt: -1 })
      .limit(limit)
      .lean()
      .exec();
    return runs.map((r) => serializeRun(r, { includeRoute: true }));
  },

  async getRunCalendar(userId, userTimezone, { year, month } = {}, now = new Date()) {
    const user = await userRepository.findById(userId);
    if (!user) throw new NotFoundError('User not found.');

    const tz = user.timezone || userTimezone;
    const todayLocalDate = getTodayLocalDate(tz, now);
    const [todayY, todayM] = todayLocalDate.split('-').map(Number);
    const targetYear = year || todayY;
    const targetMonth = month || todayM;

    const { startDate, endDate } = getMonthRange(targetYear, targetMonth);
    const dates = enumerateLocalDates(startDate, endDate);

    const runs = await Run.find({
      userId,
      localDate: { $gte: startDate, $lte: endDate },
    })
      .select('localDate distanceMeters movingSeconds avgPaceSecondsPerKm caloriesBurned')
      .lean()
      .exec();

    const byDate = new Map();
    let totalDistanceMeters = 0;
    let totalMovingSeconds = 0;
    let totalCalories = 0;

    for (const r of runs) {
      totalDistanceMeters += Number(r.distanceMeters) || 0;
      totalMovingSeconds += Number(r.movingSeconds) || 0;
      totalCalories += Number(r.caloriesBurned) || 0;

      const cur = byDate.get(r.localDate) || {
        distanceMeters: 0,
        movingSeconds: 0,
        caloriesBurned: 0,
        runsCount: 0,
      };
      cur.distanceMeters += Number(r.distanceMeters) || 0;
      cur.movingSeconds += Number(r.movingSeconds) || 0;
      cur.caloriesBurned += Number(r.caloriesBurned) || 0;
      cur.runsCount += 1;
      byDate.set(r.localDate, cur);
    }

    const totalKm = totalDistanceMeters / 1000;
    const avgPaceSecondsPerKm =
      totalKm > 0.01 ? Math.round(totalMovingSeconds / totalKm) : 0;

    const days = dates.map((d) => {
      const entry = byDate.get(d);
      const km = entry ? entry.distanceMeters / 1000 : 0;
      return {
        localDate: d,
        isToday: d === todayLocalDate,
        isFuture: d > todayLocalDate,
        hasRun: Boolean(entry && entry.runsCount > 0),
        runsCount: entry?.runsCount || 0,
        distanceMeters: Math.round(entry?.distanceMeters || 0),
        movingSeconds: Math.round(entry?.movingSeconds || 0),
        caloriesBurned: Math.round(entry?.caloriesBurned || 0),
        avgPaceSecondsPerKm:
          km > 0.01 ? Math.round((entry?.movingSeconds || 0) / km) : 0,
      };
    });

    return {
      year: targetYear,
      month: targetMonth,
      todayLocalDate,
      monthTotals: {
        runsCount: runs.length,
        distanceMeters: Math.round(totalDistanceMeters),
        movingSeconds: Math.round(totalMovingSeconds),
        caloriesBurned: Math.round(totalCalories),
        avgPaceSecondsPerKm,
      },
      days,
    };
  },

  async getDashboardRunSummary(userId, userTimezone, targetDate, now = new Date()) {
    try {
      const todayLocalDate = targetDate || getTodayLocalDate(userTimezone, now);
      const [y, m] = todayLocalDate.split('-').map(Number);
      const { startDate, endDate } = getMonthRange(y, m);

      const [latestRun, todayRuns, monthRuns] = await Promise.all([
        Run.findOne({ userId })
          .sort({ startedAt: -1 })
          .select('-__v')
          .lean()
          .exec(),
        Run.find({ userId, localDate: todayLocalDate })
          .select('distanceMeters movingSeconds caloriesBurned')
          .lean()
          .exec(),
        Run.find({ userId, localDate: { $gte: startDate, $lte: endDate } })
          .select('distanceMeters movingSeconds')
          .lean()
          .exec(),
      ]);

      if (!latestRun && monthRuns.length === 0) {
        return {
          hasData: false,
          todayDistanceMeters: 0,
          todayMovingSeconds: 0,
          todayRunsCount: 0,
          monthDistanceMeters: 0,
          monthMovingSeconds: 0,
          monthRunsCount: 0,
          latestRun: null,
        };
      }

      const sumField = (arr, k) =>
        arr.reduce((acc, item) => acc + (Number(item[k]) || 0), 0);

      return {
        hasData: true,
        todayDistanceMeters: Math.round(sumField(todayRuns, 'distanceMeters')),
        todayMovingSeconds: Math.round(sumField(todayRuns, 'movingSeconds')),
        todayRunsCount: todayRuns.length,
        monthDistanceMeters: Math.round(sumField(monthRuns, 'distanceMeters')),
        monthMovingSeconds: Math.round(sumField(monthRuns, 'movingSeconds')),
        monthRunsCount: monthRuns.length,
        latestRun: latestRun ? serializeRun(latestRun, { includeRoute: true }) : null,
      };
    } catch {
      return {
        hasData: false,
        todayDistanceMeters: 0,
        todayMovingSeconds: 0,
        todayRunsCount: 0,
        monthDistanceMeters: 0,
        monthMovingSeconds: 0,
        monthRunsCount: 0,
        latestRun: null,
      };
    }
  },

  async deleteRun(userId, runId) {
    const deleted = await Run.findOneAndDelete({ _id: runId, userId }).exec();
    if (!deleted) {
      throw new NotFoundError('Run activity not found.');
    }
    return { deletedId: runId };
  },
};
