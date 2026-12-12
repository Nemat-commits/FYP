package com.terrastep.fyp.db

import androidx.room.Dao
import androidx.room.Insert
import androidx.room.OnConflictStrategy
import androidx.room.Query

@Dao
interface WalkDao {
    @Insert(onConflict = OnConflictStrategy.REPLACE)
    suspend fun upsertSession(session: WalkSessionEntity)

    @Insert(onConflict = OnConflictStrategy.REPLACE)
    suspend fun insertTrackPoint(point: TrackPointEntity): Long

    @Query("SELECT * FROM walk_sessions WHERE sessionId = :sessionId LIMIT 1")
    suspend fun getSession(sessionId: String): WalkSessionEntity?

    @Query("SELECT * FROM walk_sessions ORDER BY startTimeUtcMs DESC")
    suspend fun getAllSessions(): List<WalkSessionEntity>

    @Query("SELECT * FROM track_points WHERE sessionId = :sessionId ORDER BY segmentIndex ASC, sequenceNumber ASC")
    suspend fun getTrackPointsForSession(sessionId: String): List<TrackPointEntity>

    @Query("UPDATE walk_sessions SET elapsedDurationMs=:elapsed, movingDurationMs=:moving, totalSteps=:steps, totalDistanceMeters=:distance, status=:state, observedMovingMs=:observed, estimatedActiveKcal=:calories WHERE sessionId=:id AND status!='COMPLETED' AND elapsedDurationMs<=:elapsed")
    suspend fun checkpoint(id: String, elapsed: Long, moving: Long, steps: Int, distance: Double, state: String, observed: Long, calories: Double?)

    @Query("UPDATE walk_sessions SET gpxFilePath=:path WHERE sessionId=:id")
    suspend fun setGpxPath(id: String, path: String)

    @Query("DELETE FROM walk_sessions WHERE sessionId = :sessionId")
    suspend fun deleteSession(sessionId: String)

    @Query("DELETE FROM track_points WHERE sessionId = :sessionId")
    suspend fun deleteTrackPoints(sessionId: String)
}
