package com.terrastep.fyp.db

import android.content.Context
import androidx.room.Database
import androidx.room.Room
import androidx.room.RoomDatabase

@Database(
    entities = [WalkSessionEntity::class, TrackPointEntity::class],
    version = 5,
    exportSchema = false
)
abstract class TerrastepDatabase : RoomDatabase() {
    abstract fun walkDao(): WalkDao

    companion object {
        @Volatile
        private var INSTANCE: TerrastepDatabase? = null

        fun getInstance(context: Context): TerrastepDatabase {
            return INSTANCE ?: synchronized(this) {
                INSTANCE ?: Room.databaseBuilder(
                    context.applicationContext,
                    TerrastepDatabase::class.java,
                    "terrastep_local.db"
                ).addMigrations(object : androidx.room.migration.Migration(1, 2) {
                    override fun migrate(db: androidx.sqlite.db.SupportSQLiteDatabase) {
                        db.execSQL("ALTER TABLE track_points ADD COLUMN isMock INTEGER NOT NULL DEFAULT 1")
                    }
                }, object : androidx.room.migration.Migration(2, 3) {
                    override fun migrate(db: androidx.sqlite.db.SupportSQLiteDatabase) {
                        db.execSQL("ALTER TABLE walk_sessions ADD COLUMN ownerId TEXT DEFAULT NULL")
                    }
                }, object : androidx.room.migration.Migration(3, 4) {
                    override fun migrate(db: androidx.sqlite.db.SupportSQLiteDatabase) {
                        db.execSQL("ALTER TABLE walk_sessions ADD COLUMN observedMovingMs INTEGER NOT NULL DEFAULT 0")
                        db.execSQL("ALTER TABLE walk_sessions ADD COLUMN estimatedActiveKcal REAL DEFAULT NULL")
                        db.execSQL("ALTER TABLE walk_sessions ADD COLUMN calorieModel TEXT DEFAULT NULL")
                        db.execSQL("ALTER TABLE walk_sessions ADD COLUMN weightKg REAL DEFAULT NULL")
                    }
                }, object : androidx.room.migration.Migration(4, 5) {
                    override fun migrate(db: androidx.sqlite.db.SupportSQLiteDatabase) {
                        db.execSQL("ALTER TABLE track_points ADD COLUMN hasAltitude INTEGER NOT NULL DEFAULT 0")
                        db.execSQL("ALTER TABLE track_points ADD COLUMN hasSpeed INTEGER NOT NULL DEFAULT 0")
                    }
                }).build().also { INSTANCE = it }
            }
        }
    }
}
