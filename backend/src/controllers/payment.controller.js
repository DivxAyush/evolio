import { paymentService } from '../services/payment.service.js';
import { sendSuccess } from '../utils/response.js';
import { recordMetric, trackServerEvent } from '../utils/telemetry.js';

export const paymentController = {
  async getConfig(req, res, next) {
    try {
      const config = await paymentService.getConfigAndStatus(req.user.id);
      return sendSuccess(res, {
        message: 'Payment configuration fetched.',
        data: config,
      });
    } catch (err) {
      return next(err);
    }
  },

  async submitUpiRequest(req, res, next) {
    try {
      const request = await paymentService.submitUpiRequest(
        req.user.id,
        req.body
      );
      const app = request?.paymentApp || 'UPI';
      recordMetric('payment.upi_request', 1, { app, outcome: 'pending' });
      trackServerEvent('upi_payment_submitted', { app }, req);
      return sendSuccess(res, {
        statusCode: 201,
        message: 'Payment submitted for verification.',
        data: { paymentRequest: request },
      });
    } catch (err) {
      recordMetric('payment.upi_request', 1, { outcome: 'error' });
      return next(err);
    }
  },
};
