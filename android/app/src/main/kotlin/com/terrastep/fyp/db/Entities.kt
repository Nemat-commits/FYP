package com.terrastep.fyp.db

import androidx.room.ColumnInfo
import androidx.room.Entity
import androidx.room.Index
import androidx.room.PrimaryKey

@Entity(tableName = "walk_sessions")
data class WalkSessionEntity(
    @PrimaryKey val sessionId: String,
    val title: String,
    val startTimeUtcMs: Long,
    val endTimeUtcMs: Long?,
    val elapsedDurationMs: Long,
    val movingDurationMs: Long,
    val totalSteps: Int,
    val baselineStepsAtStart: Long?,
    val totalDistanceMeters: Double,
    val visitedHexIdsJson: String, // Inert legacy column; kept to preserve existing Room v1 data.
    val gpxFilePath: String?,
    @ColumnInfo(defaultValue = "0") val observedMovingMs: Long = 0,
    @ColumnInfo(defaultValue = "NULL") val estimatedActiveKcal: Double? = null,
    @ColumnInfo(defaultValue = "NULL") val calorieModel: String? = null,
    @ColumnInfo(defaultValue = "NULL") val weightKg: Double? = null,
    @ColumnInfo(defaultValue = "NULL") val ownerId: String? = null,
    val status: String // RECORDING, PAUSED, COMPLETED
)

@Entity(
    tableName = "track_points",
    indices = [Index(value = ["sessionId", "segmentIndex", "sequenceNumber"])]
)
data class TrackPointEntity(
    @PrimaryKey(autoGenerate = true) val pointId: Long = 0,
    val sessionId: String,
    val segmentIndex: Int,
    val sequenceNumber: Int,
    val latitude: Double,
    val longitude: Double,
    @ColumnInfo(defaultValue = "0") val hasAltitude: Boolean = false,
    @ColumnInfo(defaultValue = "0") val hasSpeed: Boolean = false,
    val altitudeMeters: Double,
    val horizontalAccuracyMeters: Float,
    val speedMetersPerSec: Float,
    val timestampUtcMs: Long,
    val elapsedRealtimeMs: Long,
    val cumulativeSessionSteps: Int,
    @ColumnInfo(defaultValue = "1") val isMock: Boolean = true, // Legacy evidence is untrusted.
    val hexCellId: String // Inert legacy column; new points store an empty string.
)
