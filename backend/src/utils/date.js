import { DateTime, IANAZone } from 'luxon';

const DATE_REGEX = /^\d{4}-\d{2}-\d{2}$/;

export function isValidTimezone(tz) {
  return typeof tz === 'string' && IANAZone.isValidZone(tz);
}

export function isValidLocalDate(dateStr) {
  if (typeof dateStr !== 'string' || !DATE_REGEX.test(dateStr)) {
    return false;
  }
  const dt = DateTime.fromISO(dateStr, { zone: 'UTC' });
  return dt.isValid && dt.toISODate() === dateStr;
}

export function getTodayLocalDate(timezone = 'Asia/Kolkata', now = new Date()) {
  const tz = isValidTimezone(timezone) ? timezone : 'Asia/Kolkata';
  return DateTime.fromJSDate(now, { zone: tz }).toISODate();
}

export function addDaysToLocalDate(dateStr, days) {
  const dt = DateTime.fromISO(dateStr, { zone: 'UTC' }).plus({ days });
  if (!dt.isValid) {
    throw new Error(`Invalid local date: ${dateStr}`);
  }
  return dt.toISODate();
}

export function calculateInclusiveEndDate(startDate, durationDays) {
  return addDaysToLocalDate(startDate, durationDays - 1);
}

export function diffDaysBetweenLocalDates(startDate, endDate) {
  const start = DateTime.fromISO(startDate, { zone: 'UTC' });
  const end = DateTime.fromISO(endDate, { zone: 'UTC' });
  return Math.round(end.diff(start, 'days').days);
}

export function enumerateLocalDates(startDate, endDate) {
  const dates = [];
  if (startDate > endDate) return dates;
  let current = startDate;
  while (current <= endDate) {
    dates.push(current);
    current = addDaysToLocalDate(current, 1);
  }
  return dates;
}

export function getMonthRange(year, month) {
  const start = DateTime.utc(year, month, 1);
  if (!start.isValid) {
    throw new Error(`Invalid year/month: ${year}-${month}`);
  }
  const end = start.endOf('month');
  return {
    startDate: start.toISODate(),
    endDate: end.toISODate(),
    daysInMonth: end.day,
  };
}

export function derivePlanStatus(plan, todayLocalDate) {
  if (plan.archivedAt) return 'ARCHIVED';
  if (todayLocalDate < plan.startDate) return 'UPCOMING';
  if (todayLocalDate > plan.endDate) return 'COMPLETED';
  return 'ACTIVE';
}

export function computeCurrentPlanDay(plan, todayLocalDate) {
  if (todayLocalDate < plan.startDate) return 0;
  if (todayLocalDate > plan.endDate) return plan.durationDays;
  return diffDaysBetweenLocalDates(plan.startDate, todayLocalDate) + 1;
}
