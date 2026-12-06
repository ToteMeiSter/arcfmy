package com.omeda.arc;

import android.net.ConnectivityManager;

/**
 * Sums device traffic across all data networks of the device (Wi-Fi, Ethernet).
 * A failed query for one network must not drop the contribution of the others.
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

    private NetworkUsageAggregator() {
    }

    /**
     * Returns the sum over all data networks. A network whose query fails or reports no data
     * (null) contributes 0.
     */
    public static long sumDataNetworks(NetworkTypeQuery query) {
        long totalBytes = 0;
        for (int networkType : DATA_NETWORK_TYPES) {
            try {
                Long bytes = query.query(networkType);
                if (bytes != null) {
                    totalBytes += bytes;
                }
            } catch (Exception e) {
                e.printStackTrace();
            }
        }
        return totalBytes;
    }
}
