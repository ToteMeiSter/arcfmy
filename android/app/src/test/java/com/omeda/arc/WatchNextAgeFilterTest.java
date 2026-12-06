package com.omeda.arc;

import static org.junit.Assert.assertEquals;
import static org.junit.Assert.assertFalse;
import static org.junit.Assert.assertTrue;

import org.junit.Test;

/** Per-package age limits of Watch Next rows (owner's rule: VK Video 5 days). */
public class WatchNextAgeFilterTest {

    private static final long HOUR = 3600_000L;
    private static final long DAY = 24 * HOUR;

    private static final long NOW = 1_796_558_400_000L; // 2026-12-06 12:00 UTC

    @Test
    public void rowFourDaysOldIsVisible() {
        assertFalse(WatchNextAgeFilter.isHidden("com.vk.tv", NOW - 4 * DAY, NOW));
    }

    @Test
    public void rowSixDaysOldIsHidden() {
        assertTrue(WatchNextAgeFilter.isHidden("com.vk.tv", NOW - 6 * DAY, NOW));
    }

    @Test
    public void rowWithoutTimestampIsHidden() {
        assertTrue(WatchNextAgeFilter.isHidden("com.vk.tv", null, NOW));
        assertTrue(WatchNextAgeFilter.isHidden("com.vk.tv", 0L, NOW));
        assertTrue(WatchNextAgeFilter.isHidden("com.vk.tv", -1L, NOW));
    }

    @Test
    public void otherPackageSameAgeIsVisible() {
        assertFalse(WatchNextAgeFilter.isHidden("ru.rtb", NOW - 30 * DAY, NOW));
        assertFalse(WatchNextAgeFilter.isHidden(null, NOW - 30 * DAY, NOW));
    }

    @Test
    public void limitIsFiveDaysExactly() {
        assertFalse(WatchNextAgeFilter.isHidden("com.vk.tv", NOW - 5 * DAY, NOW));
        assertTrue(WatchNextAgeFilter.isHidden("com.vk.tv", NOW - 5 * DAY - 1_000L, NOW));
    }
}
