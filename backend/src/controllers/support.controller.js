import { supportService } from '../services/support.service.js';
import { sendSuccess } from '../utils/response.js';

export const supportController = {
  async createMessage(req, res, next) {
    try {
      const message = await supportService.createMessage(req.user.id, req.body);
      return sendSuccess(res, {
        statusCode: 201,
        message: 'Message sent to Evolio team.',
        data: { supportMessage: message },
      });
    } catch (err) {
      return next(err);
    }
  },

  async listMyMessages(req, res, next) {
    try {
      const messages = await supportService.listUserMessages(req.user.id);
      return sendSuccess(res, {
        message: 'Support messages fetched.',
        data: { messages },
      });
    } catch (err) {
      return next(err);
    }
  },
};
