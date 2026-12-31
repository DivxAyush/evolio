import { DateTime } from 'luxon';
import { DailyStepLog } from '../models/DailyStepLog.js';
import { DailyTask } from '../models/DailyTask.js';
import { EvoGroup } from '../models/EvoGroup.js';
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
    title: run.title || (run.activityType === 'WALK' ? 'Walk' : 'Run'),
    activityType: run.activityType === 'WALK' ? 'WALK' : 'RUN',
    steps: Math.round(run.steps || 0),
    localDate: run.localDate,
    startedAt: run.startedAt,
    endedAt: run.endedAt,
    durationSeconds: Math.round(run.durationSeconds || 0),
    movingSeconds: Math.round(run.movingSeconds || 0),
    distanceMeters: Math.round(run.distanceMeters || 0),
    avgPaceSecondsPerKm: Math.round(run.avgPaceSecondsPerKm || 0),
    bestPaceSecondsPerKm: Math.round(run.bestPaceSecondsPerKm || 0),
    caloriesBurned: Math.round(run.caloriesBurned || 0),
    elevationGainMeters: Math.round(run.elevationGainMeters || 0),
    maxElevationMeters: Math.round(run.maxElevationMeters || 0),
    ignoredVehicleSeconds: Math.round(run.ignoredVehicleSeconds || 0),
    splits: Array.isArray(run.splits) ? run.splits : [],
    routePoints: includeRoute && Array.isArray(run.routePoints) ? run.routePoints : [],
    createdAt: run.createdAt,
  };
}

function deriveDefaultRunTitle(timezone, startedAt, activityType = 'RUN') {
  const dt = DateTime.fromJSDate(new Date(startedAt), { zone: timezone });
  const hour = dt.isValid ? dt.hour : new Date(startedAt).getHours();
  const suffix = activityType === 'WALK' ? 'Walk' : 'Run';
  if (hour < 11) return `Morning ${suffix}`;
  if (hour < 16) return `Afternoon ${suffix}`;
  if (hour < 20) return `Evening ${suffix}`;
  return `Night ${suffix}`;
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
    const activityType = payload.activityType === 'WALK' ? 'WALK' : 'RUN';
    const steps = Math.max(0, Math.round(payload.steps || 0));
    const weight = user.weightKg || 68;
    const calorieFactor = activityType === 'WALK' ? 0.72 : 1.036;
    const calories =
      payload.caloriesBurned > 0
        ? Math.round(payload.caloriesBurned)
        : Math.max(1, Math.round(weight * distKm * calorieFactor));

    let created;
    try {
      created = await Run.create({
        userId,
        clientRunId: payload.clientRunId,
        title:
          payload.title?.trim() ||
          deriveDefaultRunTitle(tz, payload.startedAt, activityType),
        activityType,
        steps,
        localDate,
        startedAt: new Date(payload.startedAt),
        endedAt: new Date(payload.endedAt),
        durationSeconds: payload.durationSeconds,
        movingSeconds: payload.movingSeconds,
        distanceMeters: payload.distanceMeters,
        avgPaceSecondsPerKm: avgPace,
        bestPaceSecondsPerKm: Math.round(payload.bestPaceSecondsPerKm || avgPace),
        caloriesBurned: calories,
        elevationGainMeters: Math.max(0, Math.round(payload.elevationGainMeters || 0)),
        maxElevationMeters: Math.round(payload.maxElevationMeters || 0),
        ignoredVehicleSeconds: payload.ignoredVehicleSeconds || 0,
        splits: payload.splits || [],
        routePoints: downsampleRoutePoints(payload.routePoints),
      });
    } catch (err) {
      if (err?.code === 11000) {
        const duplicate = await Run.findOne({
          userId,
          clientRunId: payload.clientRunId,
        })
          .lean()
          .exec();
        if (duplicate) return serializeRun(duplicate);
      }
      throw err;
    }

    if (steps > 0) {
      try {
        const dayRuns = await Run.find({ userId, localDate })
          .select('steps distanceMeters')
          .lean()
          .exec();
        const totalDayRunSteps = dayRuns.reduce(
          (acc, item) => acc + (Number(item.steps) || 0),
          0
        );
        const totalDayRunDist = dayRuns.reduce(
          (acc, item) => acc + (Number(item.distanceMeters) || 0),
          0
        );
        await DailyStepLog.findOneAndUpdate(
          { userId, localDate },
          {
            $max: {
              steps: Math.round(totalDayRunSteps),
              distanceMeters: Math.round(totalDayRunDist),
            },
          },
          { upsert: true, new: true }
        ).exec();
      } catch {
        // Non-fatal in mocked test runs or transient step log syncs
      }
    }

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

    const [runs, stepLogs] = await Promise.all([
      Run.find({
        userId,
        localDate: { $gte: startDate, $lte: endDate },
      })
        .select('localDate distanceMeters movingSeconds avgPaceSecondsPerKm caloriesBurned steps activityType')
        .lean()
        .exec(),
      DailyStepLog.find({
        userId,
        localDate: { $gte: startDate, $lte: endDate },
      })
        .select('localDate steps')
        .lean()
        .exec()
        .catch(() => []),
    ]);
    const logStepsByDate = new Map(
      stepLogs.map((s) => [s.localDate, Math.round(Number(s.steps) || 0)])
    );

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
        steps: 0,
      };
      cur.distanceMeters += Number(r.distanceMeters) || 0;
      cur.movingSeconds += Number(r.movingSeconds) || 0;
      cur.caloriesBurned += Number(r.caloriesBurned) || 0;
      cur.runsCount += 1;
      cur.steps += Number(r.steps) || 0;
      byDate.set(r.localDate, cur);
    }

    const totalKm = totalDistanceMeters / 1000;
    const avgPaceSecondsPerKm =
      totalKm > 0.01 ? Math.round(totalMovingSeconds / totalKm) : 0;

    let totalSteps = 0;
    const days = dates.map((d) => {
      const entry = byDate.get(d);
      const km = entry ? entry.distanceMeters / 1000 : 0;
      const daySteps = Math.max(
        Math.round(entry?.steps || 0),
        logStepsByDate.get(d) || 0
      );
      totalSteps += daySteps;
      return {
        localDate: d,
        isToday: d === todayLocalDate,
        isFuture: d > todayLocalDate,
        hasRun: Boolean(entry && entry.runsCount > 0),
        runsCount: entry?.runsCount || 0,
        distanceMeters: Math.round(entry?.distanceMeters || 0),
        movingSeconds: Math.round(entry?.movingSeconds || 0),
        caloriesBurned: Math.round(entry?.caloriesBurned || 0),
        steps: daySteps,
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
        steps: totalSteps,
        avgPaceSecondsPerKm,
      },
      days,
    };
  },

  async syncDailySteps(userId, userTimezone, { localDate, steps }, now = new Date()) {
    const user = await userRepository.findById(userId);
    if (!user) throw new NotFoundError('User not found.');
    const tz = user.timezone || userTimezone;
    const targetDate = localDate || getTodayLocalDate(tz, now);
    if (!isValidLocalDate(targetDate)) {
      throw new ValidationError('Invalid localDate.', [
        { field: 'localDate', message: 'Expected YYYY-MM-DD format.' },
      ]);
    }
    const cleanSteps = Math.max(0, Math.round(steps || 0));
    const doc = await DailyStepLog.findOneAndUpdate(
      { userId, localDate: targetDate },
      { $max: { steps: cleanSteps } },
      { upsert: true, new: true }
    )
      .lean()
      .exec();

    return {
      localDate: targetDate,
      steps: Math.round(doc?.steps || cleanSteps),
    };
  },

  async getEvoPaceDashboard(
    userId,
    userTimezone,
    { date = null, year = null, month = null } = {},
    now = new Date()
  ) {
    const user = await userRepository.findById(userId);
    if (!user) throw new NotFoundError('User not found.');

    const tz = user.timezone || userTimezone;
    const todayLocalDate = getTodayLocalDate(tz, now);
    const selectedDate = date && isValidLocalDate(date) ? date : todayLocalDate;

    const [selY, selM] = selectedDate.split('-').map(Number);
    const targetYear = year || selY;
    const targetMonth = month || selM;
    const prevYear = targetMonth === 1 ? targetYear - 1 : targetYear;
    const prevMonth = targetMonth === 1 ? 12 : targetMonth - 1;

    const { startDate, endDate } = getMonthRange(targetYear, targetMonth);
    const prevRange = getMonthRange(prevYear, prevMonth);
    const dates = enumerateLocalDates(startDate, endDate);

    const safeQuery = async (fn, fallback) => {
      try {
        return await fn();
      } catch {
        return fallback;
      }
    };

    const [
      monthRuns,
      prevMonthRuns,
      selectedDayRuns,
      monthStepLogs,
      prevMonthStepLogs,
      bestDistanceRun,
      bestStepLog,
      allRunsForStepDays,
      bestPaceRun,
      topDistanceRuns,
      lifetimeAgg,
      latestSessionDoc,
      completedTasksCount,
      activeTaskDates,
      joinedGroupsCount,
    ] = await Promise.all([
      Run.find({ userId, localDate: { $gte: startDate, $lte: endDate } })
        .select('localDate distanceMeters movingSeconds caloriesBurned steps activityType avgPaceSecondsPerKm')
        .lean()
        .exec(),
      Run.find({
        userId,
        localDate: { $gte: prevRange.startDate, $lte: prevRange.endDate },
      })
        .select('localDate distanceMeters steps')
        .lean()
        .exec(),
      Run.find({ userId, localDate: selectedDate })
        .sort({ startedAt: -1 })
        .lean()
        .exec(),
      DailyStepLog.find({ userId, localDate: { $gte: startDate, $lte: endDate } })
        .select('localDate steps')
        .lean()
        .exec()
        .catch(() => []),
      DailyStepLog.find({
        userId,
        localDate: { $gte: prevRange.startDate, $lte: prevRange.endDate },
      })
        .select('localDate steps')
        .lean()
        .exec()
        .catch(() => []),
      Run.findOne({ userId })
        .sort({ distanceMeters: -1, startedAt: -1 })
        .select('title localDate distanceMeters activityType')
        .lean()
        .exec(),
      DailyStepLog.findOne({ userId })
        .sort({ steps: -1 })
        .select('localDate steps')
        .lean()
        .exec()
        .catch(() => null),
      Run.aggregate([
        { $match: { userId: user._id, steps: { $gt: 0 } } },
        { $group: { _id: '$localDate', totalSteps: { $sum: '$steps' } } },
        { $sort: { totalSteps: -1 } },
        { $limit: 1 },
      ]).catch(() => []),
      Run.findOne({ userId, bestPaceSecondsPerKm: { $gt: 0 } })
        .sort({ bestPaceSecondsPerKm: 1 })
        .select('bestPaceSecondsPerKm')
        .lean()
        .exec(),
      safeQuery(
        () =>
          Run.find({ userId })
            .sort({ distanceMeters: -1, startedAt: -1 })
            .limit(2)
            .select('title localDate distanceMeters movingSeconds avgPaceSecondsPerKm activityType')
            .lean()
            .exec(),
        []
      ),
      safeQuery(
        () =>
          Run.aggregate([
            { $match: { userId: user._id } },
            {
              $group: {
                _id: null,
                totalRuns: {
                  $sum: { $cond: [{ $ne: ['$activityType', 'WALK'] }, 1, 0] },
                },
                totalSessions: { $sum: 1 },
                totalDistanceMeters: { $sum: '$distanceMeters' },
                totalMovingSeconds: { $sum: '$movingSeconds' },
                totalCalories: { $sum: '$caloriesBurned' },
              },
            },
          ]),
        []
      ),
      safeQuery(
        () => Run.findOne({ userId }).sort({ startedAt: -1 }).lean().exec(),
        null
      ),
      safeQuery(
        () => DailyTask.countDocuments({ userId, isCompleted: true }),
        0
      ),
      safeQuery(
        () => DailyTask.distinct('localDate', { userId, isCompleted: true }),
        []
      ),
      safeQuery(
        () => EvoGroup.countDocuments({ memberIds: user._id }),
        0
      ),
    ]);
    const secondBestDistanceRun = topDistanceRuns?.[1] || null;
    const lifetimeSummary =
      lifetimeAgg?.[0] && lifetimeAgg[0].totalSessions != null
        ? lifetimeAgg[0]
        : null;

    const logStepsMap = new Map(
      monthStepLogs.map((l) => [l.localDate, Math.round(Number(l.steps) || 0)])
    );
    const byDate = new Map();
    let monthDist = 0;
    let monthMoving = 0;
    let monthCal = 0;
    let monthRunsOnly = 0;
    let monthWalksOnly = 0;

    for (const r of monthRuns) {
      const dist = Number(r.distanceMeters) || 0;
      const mov = Number(r.movingSeconds) || 0;
      const cal = Number(r.caloriesBurned) || 0;
      const st = Number(r.steps) || 0;
      const isWalk = r.activityType === 'WALK';

      monthDist += dist;
      monthMoving += mov;
      monthCal += cal;
      if (isWalk) monthWalksOnly += 1;
      else monthRunsOnly += 1;

      const cur = byDate.get(r.localDate) || {
        distanceMeters: 0,
        movingSeconds: 0,
        caloriesBurned: 0,
        steps: 0,
        sessionsCount: 0,
      };
      cur.distanceMeters += dist;
      cur.movingSeconds += mov;
      cur.caloriesBurned += cal;
      cur.steps += st;
      cur.sessionsCount += 1;
      byDate.set(r.localDate, cur);
    }

    let monthTotalSteps = 0;
    const dailySeries = dates.map((d, idx) => {
      const entry = byDate.get(d);
      const daySteps = Math.max(
        Math.round(entry?.steps || 0),
        logStepsMap.get(d) || 0
      );
      monthTotalSteps += daySteps;
      return {
        day: idx + 1,
        localDate: d,
        distanceMeters: Math.round(entry?.distanceMeters || 0),
        steps: daySteps,
        movingSeconds: Math.round(entry?.movingSeconds || 0),
        caloriesBurned: Math.round(entry?.caloriesBurned || 0),
        sessionsCount: entry?.sessionsCount || 0,
      };
    });

    const prevDist = prevMonthRuns.reduce(
      (acc, r) => acc + (Number(r.distanceMeters) || 0),
      0
    );
    const prevRunStepsByDate = new Map();
    for (const r of prevMonthRuns) {
      prevRunStepsByDate.set(
        r.localDate,
        (prevRunStepsByDate.get(r.localDate) || 0) + (Number(r.steps) || 0)
      );
    }
    const prevLogStepsMap = new Map(
      prevMonthStepLogs.map((l) => [l.localDate, Math.round(Number(l.steps) || 0)])
    );
    const prevDates = new Set([
      ...prevRunStepsByDate.keys(),
      ...prevLogStepsMap.keys(),
    ]);
    let prevSteps = 0;
    for (const d of prevDates) {
      prevSteps += Math.max(
        Math.round(prevRunStepsByDate.get(d) || 0),
        prevLogStepsMap.get(d) || 0
      );
    }

    let distanceDeltaPercent = null;
    if (prevDist > 0) {
      distanceDeltaPercent = Number(
        (((monthDist - prevDist) / prevDist) * 100).toFixed(1)
      );
    } else if (monthDist > 0) {
      distanceDeltaPercent = 100;
    }

    // Selected Day Breakdown
    const selectedDayLog =
      monthStepLogs.find((l) => l.localDate === selectedDate) ||
      (await DailyStepLog.findOne({ userId, localDate: selectedDate })
        .select('steps')
        .lean()
        .exec()
        .catch(() => null));

    let dayDist = 0;
    let dayMoving = 0;
    let dayCal = 0;
    let dayRunSteps = 0;
    let dayRunsOnly = 0;
    let dayWalksOnly = 0;

    for (const r of selectedDayRuns) {
      dayDist += Number(r.distanceMeters) || 0;
      dayMoving += Number(r.movingSeconds) || 0;
      dayCal += Number(r.caloriesBurned) || 0;
      dayRunSteps += Number(r.steps) || 0;
      if (r.activityType === 'WALK') dayWalksOnly += 1;
      else dayRunsOnly += 1;
    }
    const daySteps = Math.max(
      Math.round(dayRunSteps),
      Math.round(Number(selectedDayLog?.steps) || 0)
    );
    const dayKm = dayDist / 1000;

    // Personal Records
    const topAggDay = allRunsForStepDays?.[0];
    const logBestSteps = Math.round(Number(bestStepLog?.steps) || 0);
    const runBestSteps = Math.round(Number(topAggDay?.totalSteps) || 0);
    const bestDaySteps = Math.max(logBestSteps, runBestSteps);
    const bestDayStepsLocalDate =
      logBestSteps >= runBestSteps
        ? bestStepLog?.localDate || null
        : topAggDay?._id || null;

    return {
      todayLocalDate,
      selectedDate,
      year: targetYear,
      month: targetMonth,
      dayStats: {
        localDate: selectedDate,
        distanceMeters: Math.round(dayDist),
        steps: daySteps,
        movingSeconds: Math.round(dayMoving),
        caloriesBurned: Math.round(dayCal),
        runsCount: dayRunsOnly,
        walksCount: dayWalksOnly,
        sessionsCount: selectedDayRuns.length,
        avgPaceSecondsPerKm:
          dayKm > 0.01 ? Math.round(dayMoving / dayKm) : 0,
        sessions: selectedDayRuns.map((r) =>
          serializeRun(r, { includeRoute: true })
        ),
      },
      monthStats: {
        year: targetYear,
        month: targetMonth,
        distanceMeters: Math.round(monthDist),
        steps: monthTotalSteps,
        movingSeconds: Math.round(monthMoving),
        caloriesBurned: Math.round(monthCal),
        runsCount: monthRunsOnly,
        walksCount: monthWalksOnly,
        sessionsCount: monthRuns.length,
        prevMonthDistanceMeters: Math.round(prevDist),
        prevMonthSteps: prevSteps,
        distanceDeltaPercent,
        dailySeries,
      },
      personalRecords: {
        bestRunDistanceMeters: Math.round(
          Number(bestDistanceRun?.distanceMeters) || 0
        ),
        bestRunLocalDate: bestDistanceRun?.localDate || null,
        bestRunTitle: bestDistanceRun?.title || null,
        secondBestRunDistanceMeters: Math.round(
          Number(secondBestDistanceRun?.distanceMeters) || 0
        ),
        secondBestRunLocalDate: secondBestDistanceRun?.localDate || null,
        bestDaySteps,
        bestDayStepsLocalDate,
        bestPaceSecondsPerKm: Math.round(
          Number(bestPaceRun?.bestPaceSecondsPerKm) || 0
        ),
      },
      latestSession: latestSessionDoc
        ? serializeRun(latestSessionDoc, { includeRoute: true })
        : null,
      lifetimeStats: {
        totalRuns: Math.round(Number(lifetimeSummary?.totalRuns) || 0),
        totalSessions: Math.round(Number(lifetimeSummary?.totalSessions) || 0),
        totalDistanceMeters: Math.round(
          Number(lifetimeSummary?.totalDistanceMeters) || 0
        ),
        totalMovingSeconds: Math.round(
          Number(lifetimeSummary?.totalMovingSeconds) || 0
        ),
        totalCalories: Math.round(Number(lifetimeSummary?.totalCalories) || 0),
        totalCompletedTasks: Math.round(Number(completedTasksCount) || 0),
        activeTaskDaysCount: Array.isArray(activeTaskDates)
          ? activeTaskDates.length
          : 0,
        joinedGroupsCount: Math.round(Number(joinedGroupsCount) || 0),
      },
    };
  },

  async getDashboardRunSummary(userId, userTimezone, targetDate, now = new Date()) {
    try {
      const todayLocalDate = targetDate || getTodayLocalDate(userTimezone, now);
      const [y, m] = todayLocalDate.split('-').map(Number);
      const { startDate, endDate } = getMonthRange(y, m);

      const [latestRun, todayRuns, monthRuns, todayStepLog] = await Promise.all([
        Run.findOne({ userId })
          .sort({ startedAt: -1 })
          .select('-__v')
          .lean()
          .exec(),
        Run.find({ userId, localDate: todayLocalDate })
          .select('distanceMeters movingSeconds caloriesBurned steps activityType')
          .lean()
          .exec(),
        Run.find({ userId, localDate: { $gte: startDate, $lte: endDate } })
          .select('distanceMeters movingSeconds steps')
          .lean()
          .exec(),
        DailyStepLog.findOne({ userId, localDate: todayLocalDate })
          .select('steps')
          .lean()
          .exec()
          .catch(() => null),
      ]);

      const sumField = (arr, k) =>
        arr.reduce((acc, item) => acc + (Number(item[k]) || 0), 0);

      const todaySteps = Math.max(
        Math.round(sumField(todayRuns, 'steps')),
        Math.round(Number(todayStepLog?.steps) || 0)
      );
      const monthSteps = Math.round(sumField(monthRuns, 'steps'));

      if (!latestRun && monthRuns.length === 0 && todaySteps === 0) {
        return {
          hasData: false,
          todayDistanceMeters: 0,
          todayMovingSeconds: 0,
          todayRunsCount: 0,
          todaySteps: 0,
          monthDistanceMeters: 0,
          monthMovingSeconds: 0,
          monthRunsCount: 0,
          monthSteps: 0,
          latestRun: null,
        };
      }

      return {
        hasData: true,
        todayDistanceMeters: Math.round(sumField(todayRuns, 'distanceMeters')),
        todayMovingSeconds: Math.round(sumField(todayRuns, 'movingSeconds')),
        todayRunsCount: todayRuns.length,
        todaySteps,
        monthDistanceMeters: Math.round(sumField(monthRuns, 'distanceMeters')),
        monthMovingSeconds: Math.round(sumField(monthRuns, 'movingSeconds')),
        monthRunsCount: monthRuns.length,
        monthSteps,
        latestRun: latestRun ? serializeRun(latestRun, { includeRoute: true }) : null,
      };
    } catch {
      return {
        hasData: false,
        todayDistanceMeters: 0,
        todayMovingSeconds: 0,
        todayRunsCount: 0,
        todaySteps: 0,
        monthDistanceMeters: 0,
        monthMovingSeconds: 0,
        monthRunsCount: 0,
        monthSteps: 0,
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
