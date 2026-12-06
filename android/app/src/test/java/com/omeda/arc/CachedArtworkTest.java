package com.omeda.arc;

import static org.junit.Assert.assertEquals;
import static org.junit.Assert.assertNull;
import static org.junit.Assert.assertSame;

import org.junit.Test;

import java.util.concurrent.ArrayBlockingQueue;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.RejectedExecutionException;
import java.util.concurrent.ThreadPoolExecutor;
import java.util.concurrent.TimeUnit;
import java.util.concurrent.atomic.AtomicInteger;

/**
 * The focus-change path: the first banner/icon read loads on the executor and fills
 * the cache; a repeat focus on the same tile must be served from the cache only.
 */
public class CachedArtworkTest {

    /** Runs tasks on the calling thread; only execute() is used by the code under test. */
    private static ExecutorService directExecutor() {
        return new ThreadPoolExecutor(1, 1, 0L, TimeUnit.SECONDS, new ArrayBlockingQueue<>(1)) {
            @Override
            public void execute(Runnable command) {
                command.run();
            }
        };
    }

    private static final class RecordingCallback implements BackgroundReply.Callback {
        Object reply;
        String errorCode;

        @Override
        public void success(Object reply) {
            this.reply = reply;
        }

        @Override
        public void error(String errorCode, String message) {
            this.errorCode = errorCode;
        }
    }

    @Test
    public void loadsOnMissAndFillsTheCache() throws Exception {
        AppIconCache cache = new AppIconCache(1024);
        AtomicInteger loads = new AtomicInteger();
        RecordingCallback callback = new RecordingCallback();
        CachedArtwork.fetch(cache, directExecutor(), callback, "app_banner", "banner:app", () -> {
            loads.incrementAndGet();
            return new byte[]{1, 2};
        });
        assertEquals(1, loads.get());
        assertSame(cache.get("banner:app"), callback.reply);
    }

    @Test
    public void secondRequestIsServedFromTheCacheWithoutALoad() throws Exception {
        AppIconCache cache = new AppIconCache(1024);
        AtomicInteger loads = new AtomicInteger();
        RecordingCallback first = new RecordingCallback();
        CachedArtwork.fetch(cache, directExecutor(), first, "app_icon", "icon:app", () -> {
            loads.incrementAndGet();
            return new byte[]{7};
        });

        RecordingCallback second = new RecordingCallback();
        CachedArtwork.fetch(cache, directExecutor(), second, "app_icon", "icon:app", () -> {
            loads.incrementAndGet();
            return new byte[]{7};
        });
        assertEquals(1, loads.get());
        assertSame(first.reply, second.reply);
        assertNull(second.errorCode);
    }

    @Test
    public void hitRepliesSynchronouslyWithoutTouchingTheExecutor() throws Exception {
        AppIconCache cache = new AppIconCache(1024);
        cache.put("icon:app", new byte[]{7});
        RecordingCallback callback = new RecordingCallback();
        // A rejecting executor proves the load never reaches it: a miss would end in an error reply.
        CachedArtwork.fetch(cache, rejectingExecutor(), callback, "app_icon", "icon:app", () -> new byte[0]);
        assertEquals(7, ((byte[]) callback.reply)[0]);
        assertNull(callback.errorCode);
    }

    // An empty read (missing banner, transient NameNotFound) must not poison the cache:
    // the next request for the same key retries the load, so it runs twice.
    @Test
    public void emptyResultIsNotCachedAndIsLoadedAgain() throws Exception {
        AppIconCache cache = new AppIconCache(1024);
        AtomicInteger loads = new AtomicInteger();
        RecordingCallback callback = new RecordingCallback();
        for (int i = 0; i < 2; i++) {
            CachedArtwork.fetch(cache, directExecutor(), callback, "app_icon", "icon:gone", () -> {
                loads.incrementAndGet();
                return new byte[0];
            });
        }
        assertEquals(2, loads.get());
        assertEquals(0, ((byte[]) callback.reply).length);
        assertNull(cache.get("icon:gone"));
    }
    private static ExecutorService rejectingExecutor() {
        return new ThreadPoolExecutor(1, 1, 0L, TimeUnit.SECONDS, new ArrayBlockingQueue<>(1)) {
            @Override
            public void execute(Runnable command) {
                throw new RejectedExecutionException("queue is full");
            }
        };
    }
}
