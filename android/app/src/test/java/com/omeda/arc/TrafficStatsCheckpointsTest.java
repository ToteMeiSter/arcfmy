package com.omeda.arc;

import static org.junit.Assert.assertEquals;

import org.junit.Test;

import java.util.TimeZone;

/** Checkpoint-base delta logic of the TrafficStats fallback (card #5286, part 1, option Б). */
public class TrafficStatsCheckpointsTest {

    private static final long HOUR = 3600_000L;
    private static final long DAY = 24 * HOUR;

    /** Fixed period: start of the (UTC) day containing the time. */
    private static final TrafficStatsCheckpoints.PeriodStart UTC_DAY = time -> {
        java.util.Calendar c = java.util.Calendar.getInstance(TimeZone.getTimeZone("UTC"));
        c.setTimeInMillis(time);
        c.set(java.util.Calendar.HOUR_OF_DAY, 0);
        c.set(java.util.Calendar.MINUTE, 0);
        c.set(java.util.Calendar.SECOND, 0);
        c.set(java.util.Calendar.MILLISECOND, 0);
        return c.getTimeInMillis();
    };

    @Test
    public void firstQueryStoresBaseAndReportsZero() {
        TrafficStatsCheckpoints.MemoryStore store = new TrafficStatsCheckpoints.MemoryStore();
        assertEquals(0L, TrafficStatsCheckpoints.deltaFor(store, "total-day", 1000L, 5 * DAY, UTC_DAY));
        assertEquals(1000L, store.getBase("total-day"));
        assertEquals(5 * DAY, store.getBaseTime("total-day"));
    }

    @Test
    public void deltaGrowsWithCounterWithinOnePeriod() {
        TrafficStatsCheckpoints.MemoryStore store = new TrafficStatsCheckpoints.MemoryStore();
        TrafficStatsCheckpoints.deltaFor(store, "total-day", 1000L, 5 * DAY, UTC_DAY);
        assertEquals(400L, TrafficStatsCheckpoints.deltaFor(store, "total-day", 1400L, 5 * DAY + HOUR, UTC_DAY));
        assertEquals(1600L, TrafficStatsCheckpoints.deltaFor(store, "total-day", 2600L, 5 * DAY + 2 * HOUR, UTC_DAY));
    }

    @Test
    public void counterDecreaseRebasesAndResetsDelta() {
        TrafficStatsCheckpoints.MemoryStore store = new TrafficStatsCheckpoints.MemoryStore();
        TrafficStatsCheckpoints.deltaFor(store, "total-day", 1000L, 5 * DAY, UTC_DAY);
        TrafficStatsCheckpoints.deltaFor(store, "total-day", 1400L, 5 * DAY + HOUR, UTC_DAY);
        // Reboot: counters restart from a lower value.
        assertEquals(0L, TrafficStatsCheckpoints.deltaFor(store, "total-day", 300L, 5 * DAY + 2 * HOUR, UTC_DAY));
        assertEquals(300L, store.getBase("total-day"));
        assertEquals(500L, TrafficStatsCheckpoints.deltaFor(store, "total-day", 800L, 5 * DAY + 3 * HOUR, UTC_DAY));
    }

    @Test
    public void newDayRebasesOnFirstQuery() {
        TrafficStatsCheckpoints.MemoryStore store = new TrafficStatsCheckpoints.MemoryStore();
        TrafficStatsCheckpoints.deltaFor(store, "total-day", 1000L, 5 * DAY, UTC_DAY);
        TrafficStatsCheckpoints.deltaFor(store, "total-day", 2600L, 5 * DAY + HOUR, UTC_DAY);
        // Next day: the daily delta counts only traffic of the new day.
        assertEquals(0L, TrafficStatsCheckpoints.deltaFor(store, "total-day", 3000L, 6 * DAY + HOUR, UTC_DAY));
        assertEquals(3000L, store.getBase("total-day"));
        assertEquals(6 * DAY + HOUR, store.getBaseTime("total-day"));
    }

    @Test
    public void independentKeysForDifferentPeriods() {
        TrafficStatsCheckpoints.PeriodStart eternalPeriod = time -> 0L;
        TrafficStatsCheckpoints.MemoryStore store = new TrafficStatsCheckpoints.MemoryStore();
        TrafficStatsCheckpoints.deltaFor(store, "total-day", 1000L, 5 * DAY, UTC_DAY);
        TrafficStatsCheckpoints.deltaFor(store, "total-week", 1000L, 5 * DAY, eternalPeriod);
        // Day rebase on midnight leaves the week base untouched: week keeps counting.
        assertEquals(0L, TrafficStatsCheckpoints.deltaFor(store, "total-day", 3000L, 6 * DAY + HOUR, UTC_DAY));
        assertEquals(2500L, TrafficStatsCheckpoints.deltaFor(store, "total-week", 3500L, 6 * DAY + HOUR, eternalPeriod));
        assertEquals(1000L, store.getBase("total-week"));
    }

    @Test
    public void calendarDayStartMatchesChipSemantics() {
        TimeZone utc = TimeZone.getTimeZone("UTC");
        java.util.TimeZone.setDefault(utc);
        // 2026-12-06 12:00 UTC and 2026-12-06 00:00 UTC share a day; 2026-12-05 23:59 does not.
        long dec6Noon = 1796558400000L;
        assertEquals(dec6Noon - 12 * HOUR, TrafficStatsCheckpoints.CALENDAR_DAY.startOf(dec6Noon));
        assertEquals(TrafficStatsCheckpoints.CALENDAR_DAY.startOf(dec6Noon),
                TrafficStatsCheckpoints.CALENDAR_DAY.startOf(dec6Noon - 12 * HOUR));
    }
}
