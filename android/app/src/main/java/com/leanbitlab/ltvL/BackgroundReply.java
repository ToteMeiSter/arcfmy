package com.omeda.arc;

import java.util.concurrent.Callable;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.RejectedExecutionException;

/**
 * Runs a read on a background executor and posts the reply. Pure Java, so the
 * queue-full and permission-denied fallbacks are unit-testable without Android.
 */
public final class BackgroundReply {
    private BackgroundReply() {
    }

    /** Reply sink; mirrors the success/error calls the MethodChannel handlers make. */
    public interface Callback {
        void success(Object reply);

        void error(String errorCode, String message);
    }

    /** Marks the usage-stats permission failure so the reply keeps the PERMISSION_DENIED code. */
    public static final class PermissionDeniedException extends Exception {
    }

    public static void run(ExecutorService executor, Callback result, String errorCode, Callable<Object> read) {
        try {
            executor.execute(() -> {
                final Object data;
                try {
                    data = read.call();
                } catch (PermissionDeniedException error) {
                    result.error("PERMISSION_DENIED", "Usage stats permission not granted");
                    return;
                } catch (Exception error) {
                    android.util.Log.w("BackgroundReply", errorCode + " failed", error);
                    result.error(errorCode, "Background read failed");
                    return;
                }
                result.success(data);
            });
        } catch (RejectedExecutionException error) {
            result.error(errorCode + "_busy", "Background read queue is full");
        }
    }
}
