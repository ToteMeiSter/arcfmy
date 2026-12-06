package com.omeda.arc;

import static org.junit.Assert.assertEquals;

import org.junit.Test;

import java.util.concurrent.ArrayBlockingQueue;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.RejectedExecutionException;
import java.util.concurrent.ThreadPoolExecutor;
import java.util.concurrent.TimeUnit;

/** Reply routing of the background read helper: success, failures, permission, queue overflow. */
public class BackgroundReplyTest {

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
        String message;

        @Override
        public void success(Object reply) {
            this.reply = reply;
        }

        @Override
        public void error(String errorCode, String message) {
            this.errorCode = errorCode;
            this.message = message;
        }
    }

    @Test
    public void postsTheReadResult() {
        RecordingCallback callback = new RecordingCallback();
        BackgroundReply.run(directExecutor(), callback, "app_list", () -> "data");
        assertEquals("data", callback.reply);
        assertEquals(null, callback.errorCode);
    }

    @Test
    public void reportsReadFailuresWithTheGivenCode() {
        RecordingCallback callback = new RecordingCallback();
        BackgroundReply.run(directExecutor(), callback, "app_icon", () -> {
            throw new IllegalStateException("boom");
        });
        assertEquals("app_icon", callback.errorCode);
    }

    @Test
    public void keepsPermissionDeniedForTheUsageStatsGate() {
        RecordingCallback callback = new RecordingCallback();
        BackgroundReply.run(directExecutor(), callback, "network_usage", () -> {
            throw new BackgroundReply.PermissionDeniedException();
        });
        assertEquals("PERMISSION_DENIED", callback.errorCode);
        assertEquals("Usage stats permission not granted", callback.message);
    }

    @Test
    public void reportsQueueOverflowWithTheBusySuffix() {
        RecordingCallback callback = new RecordingCallback();
        BackgroundReply.run(rejectingExecutor(), callback, "app_banner", () -> "data");
        assertEquals("app_banner_busy", callback.errorCode);
        assertEquals(null, callback.reply);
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
