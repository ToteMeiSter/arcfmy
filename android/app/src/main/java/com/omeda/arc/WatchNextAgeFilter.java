package com.omeda.arc;

import java.util.Map;

/**
 * Per-package age limits for Watch Next rows (card #5286, part 2, owner's rule):
 * recommendations of a listed package older than its limit are hidden, so stale
 * "watch next" entries stop resurfacing. Row age is its last engagement time;
 * a row without a usable timestamp counts as old and is hidden.
 */
public final class WatchNextAgeFilter {

    /** Package → maximum visible age in days. */
    static final Map<String, Long> PACKAGE_AGE_LIMIT_DAYS = Map.of("com.vk.tv", 5L);

    private static final long MILLIS_PER_DAY = 86_400_000L;

    private WatchNextAgeFilter() {
    }

    /**
     * True when the row must not be shown: its package has an age limit and the row is
     * older than the limit (or has no engagement timestamp at all).
     */
    public static boolean isHidden(String packageName, Long lastEngagementUtcMillis, long nowMillis) {
        if (packageName == null) {
            return false;
        }
        Long limitDays = PACKAGE_AGE_LIMIT_DAYS.get(packageName);
        if (limitDays == null) {
            return false;
        }
        if (lastEngagementUtcMillis == null || lastEngagementUtcMillis <= 0) {
            return true;
        }
        return nowMillis - lastEngagementUtcMillis > limitDays * MILLIS_PER_DAY;
    }
}
