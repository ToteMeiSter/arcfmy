package com.omeda.arc;

/** Pure helpers for choosing a BitmapFactory inSampleSize; no Android dependencies. */
public final class ImageDownscale {
    private ImageDownscale() {
    }

    /**
     * Largest power of two whose halved larger side still stays at or above maxSize
     * (a smaller sample would shrink the image below the target). Powers of two are
     * the only values BitmapFactory accepts, so the result can overshoot maxSize
     * by up to a factor of two; anything above that is handled by the JPEG re-encode.
     */
    public static int sampleSize(int width, int height, int maxSize) {
        int sampleSize = 1;
        if (width <= 0 || height <= 0 || maxSize <= 0) {
            return sampleSize;
        }
        int largerSide = Math.max(width, height);
        while (largerSide / (sampleSize * 2) >= maxSize) {
            sampleSize *= 2;
        }
        return sampleSize;
    }
}
