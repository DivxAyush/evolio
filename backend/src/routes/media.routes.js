import { Router } from 'express';
import { z } from 'zod';
import { mediaController } from '../controllers/media.controller.js';
import { requireAuth } from '../middleware/auth.middleware.js';
import { uploadSingleImage } from '../middleware/upload.middleware.js';
import { validate } from '../middleware/validate.middleware.js';
import { objectIdSchema } from '../validators/common.validator.js';
import { mediaUploadBodySchema } from '../validators/food.validator.js';

const router = Router();
const mediaIdParam = z.object({ mediaId: objectIdSchema });

router.use(requireAuth);

router.post(
  '/upload',
  uploadSingleImage('image'),
  validate({ body: mediaUploadBodySchema }),
  mediaController.upload
);
router.get('/:mediaId/access', validate({ params: mediaIdParam }), mediaController.getAccess);
router.get('/:mediaId/content', validate({ params: mediaIdParam }), mediaController.getContent);
router.delete('/:mediaId', validate({ params: mediaIdParam }), mediaController.remove);

export default router;
