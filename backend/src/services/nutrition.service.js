import { TASK_CATEGORIES } from '../constants/index.js';
import { DailyTask } from '../models/DailyTask.js';
import { FoodLog } from '../models/FoodLog.js';
import { userRepository } from '../repositories/user.repository.js';
import {
  enumerateLocalDates,
  getMonthRange,
  getTodayLocalDate,
  isValidLocalDate,
} from '../utils/date.js';
import { NotFoundError, ValidationError } from '../utils/errors.js';
import { mediaService } from './media.service.js';

export function calculateDailyNutritionTargets(user) {
  const heightCm = user?.heightCm ?? null;
  const weightKg = user?.weightKg ?? null;
  const fitnessGoal = user?.fitnessGoal ?? null;
  const age = user?.age ?? null;
  const gender = user?.gender ?? null;
  const customCalories = user?.customCalorieTarget ?? null;
  const customProtein = user?.customProteinTarget ?? null;

  if (!heightCm || !weightKg || !fitnessGoal) {
    const autoCalories = 2000;
    const autoProteinGrams = 100;
    const targetCalories = customCalories ?? autoCalories;
    const targetProteinGrams = customProtein ?? autoProteinGrams;
    const targetFatGrams = Math.max(35, Math.round((targetCalories * 0.25) / 9));
    const remainingCal = Math.max(
      0,
      targetCalories - targetProteinGrams * 4 - targetFatGrams * 9
    );
    return {
      configured: Boolean(customCalories || customProtein),
      isCustomTargets: Boolean(customCalories || customProtein),
      heightCm,
      weightKg,
      age,
      gender,
      fitnessGoal,
      maintenanceCalories: autoCalories,
      autoCalories,
      autoProteinGrams,
      targetCalories,
      targetProteinGrams,
      targetCarbsGrams: Math.round(remainingCal / 4),
      targetFatGrams,
    };
  }

  const effectiveAge = age ?? 25;
  const genderOffset =
    gender === 'MALE' ? 5 : gender === 'FEMALE' ? -161 : -78;
  // Mifflin-St Jeor BMR * 1.35 (realistic daily sedentary-to-light activity baseline).
  const bmr = 10 * weightKg + 6.25 * heightCm - 5 * effectiveAge + genderOffset;
  const maintenanceCalories = Math.max(1200, Math.round(bmr * 1.35));

  // Scale protein against healthy reference weight (BMI 24 cap) so overweight users
  // do not receive inflated protein targets based on excess body fat mass.
  const heightM = heightCm / 100;
  const healthyMaxWeightKg = 24.0 * heightM * heightM;
  const proteinRefWeightKg = Math.min(weightKg, Math.max(45, healthyMaxWeightKg));

  let autoCalories = maintenanceCalories;
  let proteinPerKg = 1.4;
  if (fitnessGoal === 'GAIN') {
    autoCalories = maintenanceCalories + 300;
    proteinPerKg = 1.6;
  } else if (fitnessGoal === 'LOSS') {
    autoCalories = Math.max(1200, maintenanceCalories - 450);
    proteinPerKg = 1.7;
  }

  const autoProteinGrams = Math.max(
    45,
    Math.round(proteinRefWeightKg * proteinPerKg)
  );
  const targetCalories = customCalories ?? autoCalories;
  const targetProteinGrams = customProtein ?? autoProteinGrams;
  const targetFatGrams = Math.max(35, Math.round((targetCalories * 0.25) / 9));
  const remainingCal = Math.max(
    0,
    targetCalories - targetProteinGrams * 4 - targetFatGrams * 9
  );
  const targetCarbsGrams = Math.round(remainingCal / 4);

  return {
    configured: true,
    isCustomTargets: Boolean(customCalories || customProtein),
    heightCm,
    weightKg,
    age,
    gender,
    fitnessGoal,
    maintenanceCalories,
    autoCalories,
    autoProteinGrams,
    targetCalories,
    targetProteinGrams,
    targetCarbsGrams,
    targetFatGrams,
  };
}

function roundOne(val) {
  return Math.round((Number(val) || 0) * 10) / 10;
}

function sumMacros(items) {
  let calories = 0;
  let proteinGrams = 0;
  let carbsGrams = 0;
  let fatGrams = 0;
  for (const item of items) {
    calories += Number(item.calories) || 0;
    proteinGrams += Number(item.proteinGrams) || 0;
    carbsGrams += Number(item.carbsGrams) || 0;
    fatGrams += Number(item.fatGrams) || 0;
  }
  return {
    calories: Math.round(calories),
    proteinGrams: roundOne(proteinGrams),
    carbsGrams: roundOne(carbsGrams),
    fatGrams: roundOne(fatGrams),
  };
}

function serializeFoodLog(log) {
  const mediaId = log.mediaId ? log.mediaId.toString() : null;
  return {
    id: log._id.toString(),
    localDate: log.localDate,
    name: log.name,
    notes: log.notes || '',
    calories: Math.round(log.calories || 0),
    proteinGrams: roundOne(log.proteinGrams || 0),
    carbsGrams: roundOne(log.carbsGrams || 0),
    fatGrams: roundOne(log.fatGrams || 0),
    mediaId,
    mediaContentPath: mediaId ? `/api/v1/media/${mediaId}/content` : null,
    source: log.source || 'MANUAL',
    loggedAt: log.loggedAt || log.createdAt,
  };
}

export const nutritionService = {
  async getDailyNutrition(userId, userTimezone, { date = null } = {}, now = new Date()) {
    const user = await userRepository.findById(userId);
    if (!user) throw new NotFoundError('User not found.');

    const tz = user.timezone || userTimezone;
    const todayLocalDate = getTodayLocalDate(tz, now);
    const targetDate = date || todayLocalDate;
    if (!isValidLocalDate(targetDate)) {
      throw new ValidationError('Invalid date.', [
        { field: 'date', message: 'Expected YYYY-MM-DD date format.' },
      ]);
    }

    const [completedDailyTasks, extraLogs] = await Promise.all([
      DailyTask.find({
        userId,
        localDate: targetDate,
        isCompleted: true,
        'taskSnapshot.category': TASK_CATEGORIES.FOOD,
      })
        .lean()
        .exec(),
      FoodLog.find({ userId, localDate: targetDate })
        .sort({ loggedAt: -1, createdAt: -1 })
        .lean()
        .exec(),
    ]);

    const taskItems = completedDailyTasks.map((dt) => {
      const n = dt.taskSnapshot?.nutrition || {};
      const mediaId = dt.taskSnapshot?.mediaId
        ? dt.taskSnapshot.mediaId.toString()
        : null;
      return {
        taskId: dt.taskId.toString(),
        name: dt.taskSnapshot?.name || 'Food Task',
        tag: dt.taskSnapshot?.tag || '',
        mediaId,
        mediaContentPath: mediaId ? `/api/v1/media/${mediaId}/content` : null,
        calories: Math.round(Number(n.calories) || 0),
        proteinGrams: roundOne(n.proteinGrams || 0),
        carbsGrams: roundOne(n.carbsGrams || 0),
        fatGrams: roundOne(n.fatGrams || 0),
        completedAt: dt.completedAt || null,
      };
    });

    const extraItems = extraLogs.map(serializeFoodLog);
    const taskTotals = sumMacros(taskItems);
    const extraTotals = sumMacros(extraItems);
    const totals = sumMacros([taskTotals, extraTotals]);
    const targets = calculateDailyNutritionTargets(user);

    return {
      localDate: targetDate,
      todayLocalDate,
      isToday: targetDate === todayLocalDate,
      targets,
      totals,
      fromTasks: {
        ...taskTotals,
        count: taskItems.length,
        items: taskItems,
      },
      extraLogs: {
        ...extraTotals,
        count: extraItems.length,
        items: extraItems,
      },
    };
  },

  async createFoodLog(userId, userTimezone, payload, now = new Date()) {
    const user = await userRepository.findById(userId);
    if (!user) throw new NotFoundError('User not found.');

    const tz = user.timezone || userTimezone;
    const todayLocalDate = getTodayLocalDate(tz, now);
    const targetDate = payload.localDate || todayLocalDate;

    if (!isValidLocalDate(targetDate)) {
      throw new ValidationError('Invalid date.', [
        { field: 'localDate', message: 'Expected YYYY-MM-DD date format.' },
      ]);
    }

    if (payload.mediaId) {
      await mediaService.assertMediaOwnership(payload.mediaId, userId);
    }

    const log = await FoodLog.create({
      userId,
      localDate: targetDate,
      name: payload.name.trim(),
      notes: payload.notes?.trim() || '',
      calories: Math.round(Number(payload.calories) || 0),
      proteinGrams: roundOne(payload.proteinGrams || 0),
      carbsGrams: roundOne(payload.carbsGrams || 0),
      fatGrams: roundOne(payload.fatGrams || 0),
      mediaId: payload.mediaId || null,
      source: payload.source || 'MANUAL',
      loggedAt: now,
    });

    return serializeFoodLog(log);
  },

  async deleteFoodLog(userId, logId) {
    const deleted = await FoodLog.findOneAndDelete({
      _id: logId,
      userId,
    }).exec();
    if (!deleted) {
      throw new NotFoundError('Food log not found.');
    }
    if (deleted.mediaId) {
      await mediaService.deleteMediaIfUnreferenced(deleted.mediaId, userId).catch(() => {});
    }
    return { id: logId, deleted: true };
  },

  async getNutritionCalendar(userId, userTimezone, { year, month }, now = new Date()) {
    const user = await userRepository.findById(userId);
    if (!user) throw new NotFoundError('User not found.');

    const tz = user.timezone || userTimezone;
    const todayLocalDate = getTodayLocalDate(tz, now);
    const { startDate, endDate, daysInMonth } = getMonthRange(year, month);
    const targets = calculateDailyNutritionTargets(user);

    const [completedTasks, foodLogs] = await Promise.all([
      DailyTask.find({
        userId,
        localDate: { $gte: startDate, $lte: endDate },
        isCompleted: true,
        'taskSnapshot.category': TASK_CATEGORIES.FOOD,
      })
        .select('localDate taskSnapshot.nutrition')
        .lean()
        .exec(),
      FoodLog.find({
        userId,
        localDate: { $gte: startDate, $lte: endDate },
      })
        .select('localDate calories proteinGrams carbsGrams fatGrams')
        .lean()
        .exec(),
    ]);

    const byDate = new Map();
    const ensureBucket = (d) => {
      if (!byDate.has(d)) {
        byDate.set(d, {
          calories: 0,
          proteinGrams: 0,
          carbsGrams: 0,
          fatGrams: 0,
          foodTaskCount: 0,
          extraLogCount: 0,
        });
      }
      return byDate.get(d);
    };

    for (const dt of completedTasks) {
      const b = ensureBucket(dt.localDate);
      const n = dt.taskSnapshot?.nutrition || {};
      b.calories += Number(n.calories) || 0;
      b.proteinGrams += Number(n.proteinGrams) || 0;
      b.carbsGrams += Number(n.carbsGrams) || 0;
      b.fatGrams += Number(n.fatGrams) || 0;
      b.foodTaskCount += 1;
    }

    for (const log of foodLogs) {
      const b = ensureBucket(log.localDate);
      b.calories += Number(log.calories) || 0;
      b.proteinGrams += Number(log.proteinGrams) || 0;
      b.carbsGrams += Number(log.carbsGrams) || 0;
      b.fatGrams += Number(log.fatGrams) || 0;
      b.extraLogCount += 1;
    }

    const days = enumerateLocalDates(startDate, endDate).map((localDate) => {
      const b = byDate.get(localDate);
      const calories = b ? Math.round(b.calories) : 0;
      const proteinGrams = b ? roundOne(b.proteinGrams) : 0;
      const carbsGrams = b ? roundOne(b.carbsGrams) : 0;
      const fatGrams = b ? roundOne(b.fatGrams) : 0;
      return {
        localDate,
        isToday: localDate === todayLocalDate,
        isFuture: localDate > todayLocalDate,
        calories,
        proteinGrams,
        carbsGrams,
        fatGrams,
        foodTaskCount: b?.foodTaskCount || 0,
        extraLogCount: b?.extraLogCount || 0,
        hasIntake: (b?.foodTaskCount || 0) + (b?.extraLogCount || 0) > 0,
      };
    });

    return {
      year,
      month,
      daysInMonth,
      todayLocalDate,
      targets,
      days,
    };
  },
};
