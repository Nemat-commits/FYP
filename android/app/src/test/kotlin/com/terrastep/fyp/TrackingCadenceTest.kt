package com.terrastep.fyp
import com.terrastep.fyp.sensors.TrackingCadence
import org.junit.Assert.*
import org.junit.Test
class TrackingCadenceTest {
    @Test fun conservativelyBacksOffOnlyWithStepHardware() {
        assertFalse(TrackingCadence.stationary(true,29999))
        assertTrue(TrackingCadence.stationary(true,30000))
        assertFalse(TrackingCadence.stationary(false,60000))
        assertEquals(5000L,TrackingCadence.intervalMs(false))
        assertEquals(30000L,TrackingCadence.intervalMs(true))
        assertTrue(TrackingCadence.staleFeedMs(true)>TrackingCadence.intervalMs(true))
    }
}
