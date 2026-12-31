import { describe, it, mock, afterEach } from 'node:test';
import assert from 'node:assert/strict';
import sharp from 'sharp';
import mongoose from 'mongoose';
import { validateAndOptimizeImageBuffer } from '../src/services/media.service.js';
import {
  calculateNutritionTotals,
  foodAnalysisService,
  validateAndComputeGroqFoodResult,
} from '../src/services/food-analysis.service.js';
import { AiUsage } from '../src/models/AiUsage.js';
import { env } from '../src/config/env.js';
import { RateLimitError, ServiceUnavailableError, ValidationError } from '../src/utils/errors.js';

describe('Image Validation & Sharp Optimization', () => {
  it('optimizes and resizes oversized valid PNG buffers to <= 1280px', async () => {
    const rawPng = await sharp({
      create: {
        width: 1600,
        height: 1200,
        channels: 3,
        background: { r: 197, g: 250, b: 120 },
      },
    })
      .png()
      .toBuffer();

    const result = await validateAndOptimizeImageBuffer(rawPng);
    assert.equal(result.format, 'png');
    assert.ok(result.width <= 1280);
    assert.ok(result.height <= 1280);
    assert.ok(result.bytes > 0);
  });

  it('rejects corrupted or non-image buffers', async () => {
    await assert.rejects(
      () => validateAndOptimizeImageBuffer(Buffer.from('not-an-image-file')),
      ValidationError
    );
    await assert.rejects(
      () => validateAndOptimizeImageBuffer(Buffer.alloc(0)),
      ValidationError
    );
  });
});

describe('Groq Food Analysis Validation & Quotas', () => {
  afterEach(() => {
    mock.restoreAll();
  });

  it('validates Groq JSON and computes authoritative totals on backend', () => {
    const raw = JSON.stringify({
      isFood: true,
      isEstimated: true,
      mealName: 'Boiled Eggs',
      foodItems: [
        {
          name: 'Boiled Egg',
          quantity: 5,
          unit: 'piece',
          weightGrams: 250,
          calories: 390,
          proteinGrams: 32,
          carbsGrams: 3,
          fatGrams: 26,
        },
      ],
      notes: ['Portion size is estimated.'],
    });

    const parsed = validateAndComputeGroqFoodResult(raw);
    assert.equal(parsed.mealName, 'Boiled Eggs');
    assert.equal(parsed.totals.calories, 390);
    assert.equal(parsed.totals.proteinGrams, 32);
    assert.equal(parsed.totals.weightGrams, 250);
  });

  it('rejects non-food images and invalid Groq payloads', () => {
    assert.throws(
      () =>
        validateAndComputeGroqFoodResult(
          JSON.stringify({
            isFood: false,
            isEstimated: true,
            mealName: '',
            foodItems: [],
            notes: [],
          })
        ),
      ValidationError
    );

    assert.throws(
      () => validateAndComputeGroqFoodResult('{broken-json'),
      ServiceUnavailableError
    );

    assert.throws(
      () =>
        validateAndComputeGroqFoodResult(
          JSON.stringify({
            isFood: true,
            mealName: 'Eggs',
            foodItems: [
              {
                name: 'Egg',
                quantity: 1,
                unit: 'piece',
                weightGrams: 50,
                calories: -100,
                proteinGrams: 6,
                carbsGrams: 1,
                fatGrams: 5,
              },
            ],
          })
        ),
      ServiceUnavailableError
    );
  });

  it('reserves quota atomically and calls Groq Vision client', async () => {
    const jpeg = await sharp({
      create: { width: 200, height: 200, channels: 3, background: { r: 240, g: 240, b: 240 } },
    })
      .jpeg()
      .toBuffer();

    const userId = new mongoose.Types.ObjectId().toString();

    mock.method(AiUsage, 'findOneAndUpdate', () => ({
      exec: async () => ({ requestCount: 1 }),
    }));

    const fakeGroq = {
      chat: {
        completions: {
          create: async () => ({
            choices: [
              {
                message: {
                  content: JSON.stringify({
                    isFood: true,
                    isEstimated: true,
                    mealName: 'Masala Dosa',
                    foodItems: [
                      {
                        name: 'Masala Dosa',
                        quantity: 1,
                        unit: 'piece',
                        weightGrams: 180,
                        calories: 320,
                        proteinGrams: 7,
                        carbsGrams: 46,
                        fatGrams: 12,
                      },
                    ],
                    notes: ['Estimated cooking oil.'],
                  }),
                },
              },
            ],
          }),
        },
      },
    };

    const result = await foodAnalysisService.analyzeFoodImage(
      { userId, userTimezone: 'Asia/Kolkata', buffer: jpeg },
      { isGroqConfigured: () => true, getGroqClient: () => fakeGroq }
    );

    assert.equal(result.mealName, 'Masala Dosa');
    assert.equal(result.totals.calories, 320);
    assert.equal(result.quota.usedToday, 1);
  });

  it('rejects with RateLimitError when free (2/day) or pro (20/day) daily quota is exceeded', async () => {
    const jpeg = await sharp({
      create: { width: 100, height: 100, channels: 3, background: { r: 200, g: 200, b: 200 } },
    })
      .jpeg()
      .toBuffer();

    const userId = new mongoose.Types.ObjectId().toString();

    mock.method(AiUsage, 'findOneAndUpdate', () => ({
      exec: async () => null,
    }));
    mock.method(AiUsage, 'findOne', () => ({
      exec: async () => ({ requestCount: env.AI_FREE_DAILY_LIMIT }),
    }));

    await assert.rejects(
      () =>
        foodAnalysisService.analyzeFoodImage(
          { userId, userTimezone: 'Asia/Kolkata', isPro: false, buffer: jpeg },
          { isGroqConfigured: () => true, getGroqClient: () => ({}) }
        ),
      (err) => err instanceof RateLimitError && err.message.includes('10x')
    );

    mock.restoreAll();
    mock.method(AiUsage, 'findOne', () => ({
      lean: () => ({
        exec: async () => ({ requestCount: 15 }),
      }),
    }));
    const quotaPro = await foodAnalysisService.getQuotaStatus(userId, 'Asia/Kolkata', true);
    assert.equal(quotaPro.dailyLimit, 20);
    assert.equal(quotaPro.remainingToday, 5);
  });

  it('calculates totals cleanly for proportional edits', () => {
    const totals = calculateNutritionTotals([
      { calories: 155.4, proteinGrams: 12.6, carbsGrams: 1.1, fatGrams: 10.6, weightGrams: 100 },
      { calories: 80.2, proteinGrams: 2.3, carbsGrams: 15.2, fatGrams: 1.1, weightGrams: 60 },
    ]);
    assert.equal(totals.calories, 236);
    assert.equal(totals.proteinGrams, 14.9);
    assert.equal(totals.carbsGrams, 16.3);
    assert.equal(totals.fatGrams, 11.7);
    assert.equal(totals.weightGrams, 160);
  });

  it('releases both USER and GLOBAL quota counters when Groq API throws', async () => {
    const jpeg = await sharp({
      create: { width: 100, height: 100, channels: 3, background: { r: 220, g: 220, b: 220 } },
    })
      .jpeg()
      .toBuffer();

    const userId = new mongoose.Types.ObjectId().toString();

    mock.method(AiUsage, 'findOneAndUpdate', () => ({
      exec: async () => ({ requestCount: 1 }),
    }));
    const releasedScopes = [];
    mock.method(AiUsage, 'updateOne', (filter) => ({
      exec: async () => {
        releasedScopes.push(filter.scope);
        return { modifiedCount: 1 };
      },
    }));

    const failingGroq = {
      chat: {
        completions: {
          create: async () => {
            const err = new Error('upstream timeout');
            err.code = 'ETIMEDOUT';
            throw err;
          },
        },
      },
    };

    await assert.rejects(
      () =>
        foodAnalysisService.analyzeFoodImage(
          { userId, userTimezone: 'Asia/Kolkata', buffer: jpeg },
          { isGroqConfigured: () => true, getGroqClient: () => failingGroq }
        ),
      ServiceUnavailableError
    );

    assert.deepEqual(releasedScopes.sort(), ['GLOBAL', 'USER']);
  });

  it('releases quota when Groq returns invalid JSON payload', async () => {
    const jpeg = await sharp({
      create: { width: 100, height: 100, channels: 3, background: { r: 220, g: 220, b: 220 } },
    })
      .jpeg()
      .toBuffer();

    const userId = new mongoose.Types.ObjectId().toString();

    mock.method(AiUsage, 'findOneAndUpdate', () => ({
      exec: async () => ({ requestCount: 1 }),
    }));
    const releasedScopes = [];
    mock.method(AiUsage, 'updateOne', (filter) => ({
      exec: async () => {
        releasedScopes.push(filter.scope);
        return { modifiedCount: 1 };
      },
    }));

    const invalidJsonGroq = {
      chat: {
        completions: {
          create: async () => ({
            choices: [{ message: { content: 'not valid json' } }],
          }),
        },
      },
    };

    await assert.rejects(
      () =>
        foodAnalysisService.analyzeFoodImage(
          { userId, userTimezone: 'Asia/Kolkata', buffer: jpeg },
          { isGroqConfigured: () => true, getGroqClient: () => invalidJsonGroq }
        ),
      ServiceUnavailableError
    );

    assert.deepEqual(releasedScopes.sort(), ['GLOBAL', 'USER']);
  });

  it('releases both USER and GLOBAL quota counters when image has no food (isFood: false)', async () => {
    const jpeg = await sharp({
      create: { width: 100, height: 100, channels: 3, background: { r: 180, g: 180, b: 180 } },
    })
      .jpeg()
      .toBuffer();

    const userId = new mongoose.Types.ObjectId().toString();

    mock.method(AiUsage, 'findOneAndUpdate', () => ({
      exec: async () => ({ requestCount: 1 }),
    }));
    const releasedScopes = [];
    mock.method(AiUsage, 'updateOne', (filter) => ({
      exec: async () => {
        releasedScopes.push(filter.scope);
        return { modifiedCount: 1 };
      },
    }));

    const nonFoodGroq = {
      chat: {
        completions: {
          create: async () => ({
            choices: [
              {
                message: {
                  content: JSON.stringify({
                    isFood: false,
                    isEstimated: true,
                    mealName: '',
                    foodItems: [],
                    notes: ['No food detected in this image.'],
                  }),
                },
              },
            ],
          }),
        },
      },
    };

    await assert.rejects(
      () =>
        foodAnalysisService.analyzeFoodImage(
          { userId, userTimezone: 'Asia/Kolkata', buffer: jpeg },
          { isGroqConfigured: () => true, getGroqClient: () => nonFoodGroq }
        ),
      ValidationError
    );

    assert.deepEqual(releasedScopes.sort(), ['GLOBAL', 'USER']);
  });
});
