export const TASK_CATEGORIES = Object.freeze({
  FOOD: 'FOOD',
  DAILY_HABIT: 'DAILY_HABIT',
});

export const PLAN_STATUS = Object.freeze({
  ACTIVE: 'ACTIVE',
  UPCOMING: 'UPCOMING',
  COMPLETED: 'COMPLETED',
  ARCHIVED: 'ARCHIVED',
});

export const ACHIEVEMENT_STATUS = Object.freeze({
  ACHIEVED: 'ACHIEVED',
  MISSED: 'MISSED',
});

export const THEME_PREFERENCES = Object.freeze({
  LIGHT: 'LIGHT',
  DARK: 'DARK',
  SYSTEM: 'SYSTEM',
});

export const MEDIA_PURPOSES = Object.freeze({
  PROFILE: 'PROFILE',
  PLAN_COVER: 'PLAN_COVER',
  TASK: 'TASK',
  FOOD_SCAN: 'FOOD_SCAN',
});

export const MEDIA_LIFECYCLE = Object.freeze({
  ACTIVE: 'ACTIVE',
  ORPHANED: 'ORPHANED',
  DELETED: 'DELETED',
});

export const ALLOWED_IMAGE_MIME_TYPES = Object.freeze([
  'image/jpeg',
  'image/png',
  'image/webp',
]);

export const MAX_IMAGE_PIXELS = 40_000_000;

export const PRESET_PLAN_DURATIONS = Object.freeze([7, 15, 21, 30, 60, 90]);

export const SUPPORTED_FOOD_UNITS = Object.freeze([
  'piece',
  'pieces',
  'serving',
  'servings',
  'bowl',
  'bowls',
  'cup',
  'cups',
  'plate',
  'plates',
  'glass',
  'glasses',
  'slice',
  'slices',
  'tbsp',
  'tsp',
  'g',
  'kg',
  'ml',
  'l',
  'oz',
  'item',
  'items',
]);
