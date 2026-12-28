import crypto from 'node:crypto';
import { env } from '../config/env.js';

const PREFIX = 'enc:v1:';
let cachedSeed = null;
let cachedKey = null;

function getEncryptionKey() {
  const seed =
    env.PASSWORD_ENCRYPTION_KEY ||
    env.JWT_ACCESS_SECRET ||
    env.JWT_REFRESH_SECRET ||
    'evolio-local-fallback-key';
  if (cachedKey && cachedSeed === seed) {
    return cachedKey;
  }
  cachedSeed = seed;
  cachedKey = crypto.createHash('sha256').update(seed, 'utf8').digest();
  return cachedKey;
}

export function isEncryptedPassword(value) {
  return typeof value === 'string' && value.startsWith(PREFIX);
}

export function encryptPassword(plainPassword) {
  if (typeof plainPassword !== 'string' || !plainPassword) {
    return '';
  }
  const key = getEncryptionKey();
  const iv = crypto.randomBytes(12);
  const cipher = crypto.createCipheriv('aes-256-gcm', key, iv);
  const encrypted = Buffer.concat([
    cipher.update(plainPassword, 'utf8'),
    cipher.final(),
  ]);
  const authTag = cipher.getAuthTag();
  return `${PREFIX}${iv.toString('base64')}:${authTag.toString('base64')}:${encrypted.toString('base64')}`;
}

export function decryptPassword(storedValue) {
  if (!isEncryptedPassword(storedValue)) {
    return null;
  }
  try {
    const body = storedValue.slice(PREFIX.length);
    const parts = body.split(':');
    if (parts.length !== 3) return null;
    const iv = Buffer.from(parts[0], 'base64');
    const authTag = Buffer.from(parts[1], 'base64');
    const ciphertext = Buffer.from(parts[2], 'base64');
    const key = getEncryptionKey();
    const decipher = crypto.createDecipheriv('aes-256-gcm', key, iv);
    decipher.setAuthTag(authTag);
    const decrypted = Buffer.concat([
      decipher.update(ciphertext),
      decipher.final(),
    ]);
    return decrypted.toString('utf8');
  } catch {
    return null;
  }
}

export function safeEqualString(a, b) {
  if (typeof a !== 'string' || typeof b !== 'string') return false;
  const bufA = Buffer.from(a, 'utf8');
  const bufB = Buffer.from(b, 'utf8');
  if (bufA.length !== bufB.length) return false;
  return crypto.timingSafeEqual(bufA, bufB);
}
