package com.omeda.arc;

import java.util.HashMap;
import java.util.Map;

/**
 * Fallback traffic accounting for platforms whose NetworkStatsManager returns no data for a
 * network type (Android 11 and TYPE_ETHERNET): per-period deltas of a byte counter against a
 * stored checkpoint base.
 *
 * <p>Rules (card #5286, part 1, option Б):
 * <ul>
 *   <li>a counter decrease (reboot, counter reset) re-bases and the delta restarts from 0;</li>
 *   <li>a period boundary (new day / week / month) re-bases on the first Arc query after it,
 *       so the daily delta counts only traffic of the current day;</li>
 *   <li>the first query ever stores the base and reports 0.</li>
 * </ul>
 */
public final class TrafficStatsCheckpoints {

    /** Start of the period containing a timestamp (day / week / month, same rules as the chip). */
    public interface PeriodStart {
        long startOf(long timeMillis);
    }

    /** Persistent storage of checkpoint bases; one key per counter per period. */
    public interface Store {
        /** Stored base counter value, or -1 when absent. */
        long getBase(String key);

        /** Stored wall-clock time of the base, or 0 when absent. */
        long getBaseTime(String key);

        void putBase(String key, long base, long baseTimeMillis);

        void remove(String key);
    }

    /** In-memory {@link Store} for tests. */
    public static final class MemoryStore implements Store {
        private final Map<String, long[]> values = new HashMap<>();

        @Override
        public long getBase(String key) {
            long[] v = values.get(key);
            return v == null ? -1 : v[0];
        }

        @Override
        public long getBaseTime(String key) {
            long[] v = values.get(key);
            return v == null ? 0 : v[1];
        }

        @Override
        public void putBase(String key, long base, long baseTimeMillis) {
            values.put(key, new long[]{base, baseTimeMillis});
        }

        @Override
        public void remove(String key) {
            values.remove(key);
        }
    }

    private TrafficStatsCheckpoints() {
    }

    /** Start of the local calendar day containing {@code timeMillis} (same rule as the chip). */
    public static final PeriodStart CALENDAR_DAY = time -> {
        java.util.Calendar c = java.util.Calendar.getInstance();
        c.setTimeInMillis(time);
        c.set(java.util.Calendar.HOUR_OF_DAY, 0);
        c.set(java.util.Calendar.MINUTE, 0);
        c.set(java.util.Calendar.SECOND, 0);
        c.set(java.util.Calendar.MILLISECOND, 0);
        return c.getTimeInMillis();
    };

    /** Start of the local calendar week (first day of week per device locale) containing the time. */
    public static final PeriodStart CALENDAR_WEEK = time -> {
        java.util.Calendar c = java.util.Calendar.getInstance();
        c.setTimeInMillis(time);
        c.set(java.util.Calendar.DAY_OF_WEEK, c.getFirstDayOfWeek());
        c.set(java.util.Calendar.HOUR_OF_DAY, 0);
        c.set(java.util.Calendar.MINUTE, 0);
        c.set(java.util.Calendar.SECOND, 0);
        c.set(java.util.Calendar.MILLISECOND, 0);
        return c.getTimeInMillis();
    };

    /** Start of the local calendar month containing {@code timeMillis}. */
    public static final PeriodStart CALENDAR_MONTH = time -> {
        java.util.Calendar c = java.util.Calendar.getInstance();
        c.setTimeInMillis(time);
        c.set(java.util.Calendar.DAY_OF_MONTH, 1);
        c.set(java.util.Calendar.HOUR_OF_DAY, 0);
        c.set(java.util.Calendar.MINUTE, 0);
        c.set(java.util.Calendar.SECOND, 0);
        c.set(java.util.Calendar.MILLISECOND, 0);
        return c.getTimeInMillis();
    };

    /**
     * Traffic since the checkpoint base for {@code key} (counter + period, e.g. "eth-day").
     * Re-bases on counter decrease, period change or first use and returns 0 for that query.
     */
    public static long deltaFor(Store store, String key, long currentBytes, long nowMillis,
                                PeriodStart periodStart) {
        long base = store.getBase(key);
        long baseTime = store.getBaseTime(key);

        if (base < 0 || currentBytes < base || periodStart.startOf(baseTime) != periodStart.startOf(nowMillis)) {
            store.putBase(key, currentBytes, nowMillis);
            return 0;
        }
        return currentBytes - base;
    }
}
