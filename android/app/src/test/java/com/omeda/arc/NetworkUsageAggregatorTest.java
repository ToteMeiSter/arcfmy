package com.omeda.arc;

import static org.junit.Assert.assertArrayEquals;
import static org.junit.Assert.assertEquals;

import android.net.ConnectivityManager;

import org.junit.Test;

/** Device traffic aggregation across data networks (Wi-Fi, Ethernet). */
public class NetworkUsageAggregatorTest {

    private static final int TYPE_WIFI = 1;     // ConnectivityManager.TYPE_WIFI
    private static final int TYPE_ETHERNET = 9; // ConnectivityManager.TYPE_ETHERNET

    @Test
    public void dataNetworkTypesAreWifiAndEthernet() {
        // querySummaryForDevice takes ConnectivityManager network types; a
        // NetworkCapabilities transport (TRANSPORT_ETHERNET = 3) must never appear here.
        assertArrayEquals(
                new int[]{TYPE_WIFI, TYPE_ETHERNET},
                NetworkUsageAggregator.DATA_NETWORK_TYPES);
    }

    @Test
    public void sumsWifiAndEthernet() throws Exception {
        long total = NetworkUsageAggregator.sumDataNetworks(networkType -> {
            if (networkType == TYPE_WIFI) {
                return 100L;
            }
            if (networkType == TYPE_ETHERNET) {
                return 20L;
            }
            throw new IllegalArgumentException("unexpected network type " + networkType);
        });
        assertEquals(120L, total);
    }

    @Test
    public void keepsWifiWhenEthernetQueryFails() throws Exception {
        long total = NetworkUsageAggregator.sumDataNetworks(networkType -> {
            if (networkType == TYPE_ETHERNET) {
                throw new IllegalStateException("no ethernet stats");
            }
            return 100L;
        });
        assertEquals(100L, total);
    }

    @Test
    public void keepsEthernetWhenWifiQueryFails() throws Exception {
        long total = NetworkUsageAggregator.sumDataNetworks(networkType -> {
            if (networkType == TYPE_WIFI) {
                throw new IllegalStateException("no wifi stats");
            }
            return 20L;
        });
        assertEquals(20L, total);
    }

    @Test
    public void returnsZeroWhenAllQueriesFail() {
        long total = NetworkUsageAggregator.sumDataNetworks(networkType -> {
            throw new IllegalStateException("stats unavailable for " + networkType);
        });
        assertEquals(0L, total);
    }

    @Test
    public void treatsNullBucketAsNoData() throws Exception {
        long total = NetworkUsageAggregator.sumDataNetworks(networkType -> {
            // Android 11 and older return a null bucket for unsupported types (Ethernet).
            if (networkType == TYPE_ETHERNET) {
                return null;
            }
            return 100L;
        });
        assertEquals(100L, total);
    }
}
