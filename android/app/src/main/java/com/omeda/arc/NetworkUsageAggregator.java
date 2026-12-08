package com.omeda.arc;

import android.net.ConnectivityManager;

/**
 * Sums device traffic across all data networks of the device (Wi-Fi, Ethernet).
 * A network the platform reports no data for (null bucket, e.g. TYPE_ETHERNET on
 * Android 11) or whose query failed contributes the remainder of the checkpointed
 * device total (TrafficStats.getTotalRx/TxBytes deltas) minus the networks already
 * counted, never below zero — so no network is counted twice and the fallback never
 * pushes the sum above the device total.
 */
public final class NetworkUsageAggregator {

    /**
     * ConnectivityManager network types counted as data networks.
     * Values are network types (TYPE_WIFI = 1, TYPE_ETHERNET = 9),
     * not NetworkCapabilities transports (TRANSPORT_ETHERNET = 3):
     * NetworkStatsManager.querySummaryForDevice takes a network type.
     */
    static final int[] DATA_NETWORK_TYPES = {
            ConnectivityManager.TYPE_WIFI,
            ConnectivityManager.TYPE_ETHERNET,
    };

    /** Traffic query for one network type; wraps NetworkStatsManager.querySummaryForDevice. */
    public interface NetworkTypeQuery {
        /** Returns the traffic in bytes, or null when the platform reports no data for the type. */
        Long query(int networkType) throws Exception;
    }

    /** Checkpointed delta of the device-wide TrafficStats totals for the same period. */
    public interface DeviceTotalDelta {
        /** Total rx+tx delta of the device since the period checkpoint base. */
        long delta();
    }

    private NetworkUsageAggregator() {
    }

    /**
     * Returns the sum over all data networks. Networks with data contribute their own
     * bytes; everything the platform could not report is covered by one remainder
     * (device total delta minus counted networks, never below zero).
     */
    public static long sumDataNetworks(NetworkTypeQuery query, DeviceTotalDelta deviceTotal) {
        long counted = 0;
        boolean anyNetworkWithoutData = false;
        for (int networkType : DATA_NETWORK_TYPES) {
            Long bytes = queryOrNull(query, networkType);
            if (bytes != null) {
                counted += bytes;
            } else {
                anyNetworkWithoutData = true;
            }
        }
        // All counted networks reported data: nothing is missing, the device total
        // (whose checkpoint interval differs from the NetworkStats interval) stays out.
        if (!anyNetworkWithoutData) {
            return counted;
        }
        long remainder = Math.max(0, deviceTotal.delta() - counted);
        return counted + remainder;
    }

    private static Long queryOrNull(NetworkTypeQuery query, int networkType) {
        try {
            return query.query(networkType);
        } catch (Exception e) {
            e.printStackTrace();
            return null;
        }
    }
}
