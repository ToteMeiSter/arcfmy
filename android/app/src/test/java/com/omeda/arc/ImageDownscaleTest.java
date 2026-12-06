package com.omeda.arc;

import static org.junit.Assert.assertEquals;

import org.junit.Test;

/** inSampleSize selection from source and target sizes. */
public class ImageDownscaleTest {

    @Test
    public void returnsOneForSourcesAtOrBelowMaxSize() {
        assertEquals(1, ImageDownscale.sampleSize(640, 360, 640));
        assertEquals(1, ImageDownscale.sampleSize(320, 180, 1920));
    }

    @Test
    public void halvesWhenTheLargerSideMatchesMaxSizeAfterOneStep() {
        assertEquals(2, ImageDownscale.sampleSize(3840, 2160, 1920));
    }

    @Test
    public void stopsBeforeDroppingBelowMaxSize() {
        // 2000 -> sample 2 gives 1000 (>= 640); sample 4 would give 500 (< 640).
        assertEquals(2, ImageDownscale.sampleSize(2000, 1000, 640));
    }

    @Test
    public void keepsHalvingForVeryLargeSources() {
        // 8000 -> sample 4 gives 2000 (>= 1920); sample 8 would give 1000 (< 1920).
        assertEquals(4, ImageDownscale.sampleSize(8000, 4500, 1920));
    }

    @Test
    public void usesTheLargerSideOnly() {
        // Height 4000 drives the choice; width is ignored.
        assertEquals(2, ImageDownscale.sampleSize(600, 4000, 1920));
    }

    @Test
    public void returnsOneForInvalidInput() {
        assertEquals(1, ImageDownscale.sampleSize(0, 100, 640));
        assertEquals(1, ImageDownscale.sampleSize(100, -5, 640));
        assertEquals(1, ImageDownscale.sampleSize(100, 100, 0));
    }
}
