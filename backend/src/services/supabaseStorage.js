'use strict';

const path = require('path');
const fs = require('fs');
const { createClient } = require('@supabase/supabase-js');
const config = require('../config');

const UPLOAD_DIR = path.join(__dirname, '..', '..', 'uploads');
if (!fs.existsSync(UPLOAD_DIR)) {
  fs.mkdirSync(UPLOAD_DIR, { recursive: true });
}

let supabaseClient = null;
if (config.supabase.url && config.supabase.key) {
  try {
    supabaseClient = createClient(config.supabase.url, config.supabase.key, {
      auth: { persistSession: false },
    });
  } catch (e) {
    // eslint-disable-next-line no-console
    console.error('[supabaseStorage] Failed to initialize Supabase client:', e.message);
  }
}

/**
 * Uploads a food image buffer to the configured Supabase Storage bucket.
 * If Supabase is not configured or an error occurs, falls back to saving
 * locally in backend/uploads/ so uploads never fail.
 *
 * @param {Object} params
 * @param {Buffer} params.buffer - The binary image buffer
 * @param {string} params.originalname - Original name of the uploaded file
 * @param {string} params.mimetype - MIME type (e.g. image/jpeg, image/png)
 * @returns {Promise<string>} The public URL (or relative URL fallback) to store in the database
 */
async function uploadFoodImage({ buffer, originalname, mimetype }) {
  const ext = path.extname(originalname || '').toLowerCase() || '.jpg';
  const cleanExt = ext.startsWith('.') ? ext : `.${ext}`;
  const filename = `menu-${Date.now()}-${Math.round(Math.random() * 1e9)}${cleanExt}`;
  const bucket = config.supabase.bucket || 'menu-images';

  if (supabaseClient) {
    try {
      const { error: uploadError } = await supabaseClient.storage
        .from(bucket)
        .upload(filename, buffer, {
          contentType: mimetype || 'image/jpeg',
          upsert: true,
        });

      if (!uploadError) {
        const { data } = supabaseClient.storage.from(bucket).getPublicUrl(filename);
        if (data && data.publicUrl) {
          return data.publicUrl;
        }
      }

      // If bucket didn't exist, try creating the public bucket once and retrying
      if (uploadError && (uploadError.message?.includes('not found') || uploadError.statusCode === '404' || uploadError.status === 404)) {
        try {
          await supabaseClient.storage.createBucket(bucket, { public: true });
          const { error: retryErr } = await supabaseClient.storage
            .from(bucket)
            .upload(filename, buffer, {
              contentType: mimetype || 'image/jpeg',
              upsert: true,
            });
          if (!retryErr) {
            const { data } = supabaseClient.storage.from(bucket).getPublicUrl(filename);
            if (data && data.publicUrl) return data.publicUrl;
          }
        } catch (bucketErr) {
          // eslint-disable-next-line no-console
          console.warn('[supabaseStorage] Bucket creation error:', bucketErr.message);
        }
      }

      // eslint-disable-next-line no-console
      console.warn('[supabaseStorage] Supabase upload failed, using local storage:', uploadError?.message);
    } catch (err) {
      // eslint-disable-next-line no-console
      console.warn('[supabaseStorage] Exception during Supabase upload:', err.message);
    }
  }

  // Fallback: save to local disk
  const localPath = path.join(UPLOAD_DIR, filename);
  await fs.promises.writeFile(localPath, buffer);
  return `/uploads/${filename}`;
}

module.exports = {
  uploadFoodImage,
};
