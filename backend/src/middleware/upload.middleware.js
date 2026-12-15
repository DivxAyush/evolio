import multer from 'multer';
import { env } from '../config/env.js';
import { ALLOWED_IMAGE_MIME_TYPES } from '../constants/index.js';
import { ValidationError } from '../utils/errors.js';

const maxBytes = env.MAX_IMAGE_SIZE_MB * 1024 * 1024;

const upload = multer({
  storage: multer.memoryStorage(),
  limits: {
    fileSize: maxBytes,
    files: 1,
    fields: 10,
  },
  fileFilter: (_req, file, cb) => {
    if (!ALLOWED_IMAGE_MIME_TYPES.includes(file.mimetype)) {
      return cb(
        new ValidationError('Unsupported image format.', [
          {
            field: 'image',
            message: 'Only JPEG, PNG, and WebP images are supported.',
          },
        ])
      );
    }
    return cb(null, true);
  },
});

export function uploadSingleImage(fieldName = 'image') {
  return (req, res, next) => {
    upload.single(fieldName)(req, res, (err) => {
      if (!err) return next();
      if (err instanceof multer.MulterError) {
        if (err.code === 'LIMIT_FILE_SIZE') {
          return next(
            new ValidationError('Image file is too large.', [
              {
                field: fieldName,
                message: `Image size must not exceed ${env.MAX_IMAGE_SIZE_MB} MB.`,
              },
            ])
          );
        }
        return next(
          new ValidationError('Invalid file upload.', [
            { field: fieldName, message: err.message },
          ])
        );
      }
      return next(err);
    });
  };
}
