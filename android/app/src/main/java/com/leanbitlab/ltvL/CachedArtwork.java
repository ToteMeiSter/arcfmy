package com.omeda.arc;

import java.util.concurrent.Callable;
import java.util.concurrent.ExecutorService;

/**
 * Cache-first artwork read: a hit replies right away (cheap even on the main thread),
 * a miss loads on the executor and fills the cache. Pure Java, unit-testable.
 */
public final class CachedArtwork {
    private CachedArtwork() {
    }

    public static void fetch(AppIconCache cache, ExecutorService executor, BackgroundReply.Callback result,
                             String errorCode, String key, Callable<byte[]> load) {
        byte[] cached = cache.get(key);
        if (cached != null) {
            result.success(cached);
            return;
        }
        BackgroundReply.run(executor, result, errorCode, () -> {
            byte[] bytes = load.call();
            // An empty read (missing banner, transient NameNotFound) must not poison the
            // cache for the whole process life: leave it uncached so the next request
            // retries the load.
            if (bytes.length > 0) {
                cache.put(key, bytes);
            }
            return bytes;
        });
    }
}
