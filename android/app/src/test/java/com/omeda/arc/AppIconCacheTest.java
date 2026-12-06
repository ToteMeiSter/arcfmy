package com.omeda.arc;

import static org.junit.Assert.assertEquals;
import static org.junit.Assert.assertNull;
import static org.junit.Assert.assertSame;

import org.junit.Test;

/** LRU eviction and byte budget of the icon/banner cache. */
public class AppIconCacheTest {

    private static byte[] bytes(int length, int fill) {
        byte[] value = new byte[length];
        java.util.Arrays.fill(value, (byte) fill);
        return value;
    }

    @Test
    public void returnsNullOnMiss() {
        AppIconCache cache = new AppIconCache(1024);
        assertNull(cache.get("icon:missing"));
    }

    @Test
    public void returnsPutValueOnHit() {
        AppIconCache cache = new AppIconCache(1024);
        byte[] value = bytes(10, 1);
        cache.put("icon:app", value);
        assertSame(value, cache.get("icon:app"));
        assertEquals(10, cache.sizeBytes());
        assertEquals(1, cache.entryCount());
    }

    @Test
    public void replacesSizeWhenSameKeyPutTwice() {
        AppIconCache cache = new AppIconCache(1024);
        cache.put("icon:app", bytes(100, 1));
        cache.put("icon:app", bytes(40, 2));
        assertEquals(40, cache.sizeBytes());
        assertEquals(1, cache.entryCount());
        assertEquals(40, cache.get("icon:app").length);
    }

    @Test
    public void evictsLeastRecentlyUsedWhenOverBudget() {
        AppIconCache cache = new AppIconCache(100);
        cache.put("icon:oldest", bytes(40, 1));
        cache.put("icon:middle", bytes(40, 2));
        cache.put("icon:newest", bytes(40, 3));
        // 120 bytes in a 100-byte budget: the oldest entry must go, the rest stay.
        assertNull(cache.get("icon:oldest"));
        assertEquals(40, cache.get("icon:middle").length);
        assertEquals(40, cache.get("icon:newest").length);
        assertEquals(80, cache.sizeBytes());
    }

    @Test
    public void getRefreshesRecency() {
        AppIconCache cache = new AppIconCache(100);
        cache.put("icon:oldest", bytes(40, 1));
        cache.put("icon:middle", bytes(40, 2));
        cache.get("icon:oldest"); // touched, so middle is now the least recently used
        cache.put("icon:newest", bytes(40, 3));
        assertNull(cache.get("icon:middle"));
        assertEquals(40, cache.get("icon:oldest").length);
        assertEquals(40, cache.get("icon:newest").length);
    }

    @Test
    public void neverEvictsTheOnlyEntry() {
        AppIconCache cache = new AppIconCache(10);
        cache.put("icon:big", bytes(10, 1));
        assertEquals(10, cache.get("icon:big").length);
    }

    @Test
    public void skipsEntriesLargerThanTheWholeBudget() {
        AppIconCache cache = new AppIconCache(50);
        cache.put("icon:huge", bytes(60, 1));
        assertNull(cache.get("icon:huge"));
        assertEquals(0, cache.sizeBytes());
    }

    @Test
    public void skipsNullValues() {
        AppIconCache cache = new AppIconCache(50);
        cache.put("icon:null", null);
        assertNull(cache.get("icon:null"));
        assertEquals(0, cache.entryCount());
    }
}
