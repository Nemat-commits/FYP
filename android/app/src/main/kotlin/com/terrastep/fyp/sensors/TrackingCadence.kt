package com.terrastep.fyp.sensors

object TrackingCadence {
    fun stationary(hasStepHardware: Boolean, idleMs: Long): Boolean = hasStepHardware && idleMs >= 30000
    fun intervalMs(stationary: Boolean): Long = if (stationary) 30000L else 5000L
    fun staleFeedMs(stationary: Boolean): Long = if (stationary) 45000L else 15000L
}
