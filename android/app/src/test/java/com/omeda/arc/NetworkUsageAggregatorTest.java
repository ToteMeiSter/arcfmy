package com.omeda.arc;

import static org.junit.Assert.assertEquals;

import org.junit.Test;

/** Device traffic aggregation across data networks (Wi-Fi, Ethernet) with a device-total fallback. */
public class NetworkUsageAggregatorTest {

    private static final int TYPE_WIFI = 1;     // ConnectivityManager.TYPE_WIFI
    private static final int TYPE_ETHERNET = 9; // ConnectivityManager.TYPE_ETHERNET

    private static NetworkUsageAggregator.DeviceTotalDelta fixedTotal(long bytes) {
        return () -> bytes;
    }

    @Test
    public void dataNetworkTypesAreWifiAndEthernet() {
        org.junit.Assert.assertArrayEquals(
                new int[]{TYPE_WIFI, TYPE_ETHERNET},
                NetworkUsageAggregator.DATA_NETWORK_TYPES);
    }

    @Test
    public void sumsWifiAndEthernet() {
        // Both queries return data: the sum is their own bytes, independent of the total.
        long total = NetworkUsageAggregator.sumDataNetworks(networkType -> {
            if (networkType == TYPE_WIFI) {
                return 100L;
            }
            if (networkType == TYPE_ETHERNET) {
                return 20L;
            }
            throw new IllegalArgumentException("unexpected network type " + networkType);
        }, fixedTotal(500L));
        assertEquals(120L, total);
    }

    @Test
    public void ethernetOnlyIsDeviceTotalDelta() {
        // Wi-Fi bucket is null (no Wi-Fi traffic reported): the whole device total delta
        // belongs to the unknown network (Ethernet on the target device).
        long total = NetworkUsageAggregator.sumDataNetworks(networkType ->
                networkType == TYPE_ETHERNET ? null : 0L, fixedTotal(700L));
        assertEquals(700L, total);
    }

    @Test
    public void fallbackEthernetKeepsWifiFromNetworkStats() {
        // Wi-Fi 100 from NetworkStats, Ethernet bucket null, device total delta 800:
        // Ethernet contribution = 800 - 100, no double counting.
        long total = NetworkUsageAggregator.sumDataNetworks(networkType -> {
            if (networkType == TYPE_ETHERNET) {
                return null;
            }
            return 100L;
        }, fixedTotal(800L));
        assertEquals(800L, total);
    }

    @Test
    public void failedEthernetQueryCountsAsNoData() {
        long total = NetworkUsageAggregator.sumDataNetworks(networkType -> {
            if (networkType == TYPE_ETHERNET) {
                throw new IllegalStateException("no ethernet stats");
            }
            return 100L;
        }, fixedTotal(107L));
        assertEquals(107L, total);
    }

    @Test
    public void remainderNeverBelowZero() {
        // NetworkStats counted more than the device total delta (interval skew):
        // the fallback contributes nothing instead of a negative remainder.
        long total = NetworkUsageAggregator.sumDataNetworks(networkType -> {
            if (networkType == TYPE_ETHERNET) {
                return null;
            }
            return 300L;
        }, fixedTotal(120L));
        assertEquals(300L, total);
    }

    @Test
    public void bothNetworksUnavailableCoveredByDeviceTotal() {
        long total = NetworkUsageAggregator.sumDataNetworks(networkType ->
                networkType == TYPE_WIFI ? null : null, fixedTotal(7L));
        assertEquals(7L, total);
    }

    @Test
    public void counterDecreaseAfterRebootReportsZeroFallback() {
        // Reboot resets TrafficStats counters: the checkpoint re-bases and the delta is 0,
        // so the unknown network contributes nothing (traffic of the dead counter is lost).
        long total = NetworkUsageAggregator.sumDataNetworks(networkType ->
                networkType == TYPE_ETHERNET ? null : 50L, fixedTotal(0L));
        assertEquals(50L, total);
    }
}
