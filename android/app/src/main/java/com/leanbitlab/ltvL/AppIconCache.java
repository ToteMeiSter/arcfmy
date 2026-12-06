package com.omeda.arc;

import java.util.Iterator;
import java.util.LinkedHashMap;
import java.util.Map;

/**
 * Byte-array cache with an LRU eviction order and a byte budget. Pure Java so the
 * eviction policy is unit-testable; values are treated as immutable.
 */
public final class AppIconCache {
    private final LinkedHashMap<String, byte[]> entries;
    private final int maxBytes;
    private int sizeBytes;

    public AppIconCache(int maxBytes) {
        this.maxBytes = maxBytes;
        // accessOrder=true: get() refreshes recency, so the first iteration key is the LRU victim.
        this.entries = new LinkedHashMap<>(16, 0.75f, true);
    }

    /** Returns the cached bytes or null on a miss. */
    public synchronized byte[] get(String key) {
        return entries.get(key);
    }

    /** Caches the value unless it alone exceeds the whole budget. */
    public synchronized void put(String key, byte[] value) {
        if (value == null || value.length > maxBytes) {
            return;
        }
        byte[] previous = entries.put(key, value);
        if (previous != null) {
            sizeBytes -= previous.length;
        }
        sizeBytes += value.length;
        Iterator<Map.Entry<String, byte[]>> eldest = entries.entrySet().iterator();
        while (sizeBytes > maxBytes && entries.size() > 1 && eldest.hasNext()) {
            sizeBytes -= eldest.next().getValue().length;
            eldest.remove();
        }
    }

    public synchronized int sizeBytes() {
        return sizeBytes;
    }

    public synchronized int entryCount() {
        return entries.size();
    }
}
