package com.terrastep.fyp.sync

import android.content.Context
import androidx.work.*
import com.terrastep.fyp.db.TerrastepDatabase
import com.terrastep.fyp.security.SessionVault
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import org.json.JSONArray
import org.json.JSONObject
import java.net.HttpURLConnection
import java.net.URL
import java.time.Instant
import java.util.concurrent.TimeUnit

/** Durable, network-constrained backup after notification Finish, even without
 * Flutter. Never adopts guest/other-account records and never awards locally.
 * Refresh remains in the foreground Auth client to avoid racing token rotation.
 */
class OutboxWorker(context: Context, params: WorkerParameters) : CoroutineWorker(context, params) {
    companion object {
        private const val ORIGIN = "https://iaoqwxcyjkpvpqwoszih.supabase.co"
        private const val KEY = "sb_publishable_sNduqq3F-AmpOI1olS2zkA_2zIouLeP"
        fun enqueue(context: Context, owner: String?) {
            if (owner == null) return
            val request = OneTimeWorkRequestBuilder<OutboxWorker>()
                .setInputData(workDataOf("owner" to owner))
                .setConstraints(Constraints.Builder().setRequiredNetworkType(NetworkType.CONNECTED).build())
                .setBackoffCriteria(BackoffPolicy.EXPONENTIAL,30,TimeUnit.SECONDS).build()
            WorkManager.getInstance(context).enqueueUniqueWork("terrastep-outbox-$owner",ExistingWorkPolicy.REPLACE,request)
        }
    }
    private fun session(): JSONObject? = SessionVault(applicationContext).read()?.let { JSONObject(it) }
    private fun request(path: String, token: String, payload: JSONObject, duplicateSafe: Boolean = false): String {
        val connection = URL(ORIGIN+path).openConnection() as HttpURLConnection
        try {
            connection.requestMethod="POST";connection.connectTimeout=15000;connection.readTimeout=30000
            connection.setRequestProperty("apikey",KEY)
            connection.setRequestProperty("Authorization","Bearer $token")
            connection.setRequestProperty("Content-Type","application/json")
            if(duplicateSafe)connection.setRequestProperty("Prefer","resolution=ignore-duplicates")
            connection.doOutput=true
            connection.outputStream.use { it.write(payload.toString().toByteArray(Charsets.UTF_8)) }
            check(connection.responseCode in 200..299) { "Backup pending; server response ${connection.responseCode}" }
            return connection.inputStream.bufferedReader().use { it.readText() }
        } finally {connection.disconnect()}
    }
    override suspend fun doWork(): Result = withContext(Dispatchers.IO) {
        try {
            val owner=inputData.getString("owner") ?: return@withContext Result.success()
            val auth=session() ?: return@withContext Result.success()
            if(auth.optJSONObject("user")?.optString("id")!=owner)return@withContext Result.success()
            // Keep the pending work for the next foreground refresh instead of
            // sharing/rotating a refresh token in two independent clients.
            if(auth.optLong("expires_at")<=System.currentTimeMillis()/1000+60)return@withContext Result.retry()
            val dao=TerrastepDatabase.getInstance(applicationContext).walkDao()
            val markers=applicationContext.getSharedPreferences("outbox_receipts",Context.MODE_PRIVATE)
            for(s in dao.getAllSessions().filter {it.ownerId==owner && it.status=="COMPLETED"}) {
                if(isStopped)return@withContext Result.retry()
                if(markers.getBoolean("$owner:${s.sessionId}",false))continue
                val current=session() ?: return@withContext Result.success()
                if(current.optJSONObject("user")?.optString("id")!=owner)return@withContext Result.success()
                val token=current.getString("access_token")
                val summary=JSONObject().put("user_id",owner).put("client_id",s.sessionId).put("title",s.title)
                    .put("started_at",Instant.ofEpochMilli(s.startTimeUtcMs).toString())
                    .put("ended_at",Instant.ofEpochMilli(s.endTimeUtcMs ?: s.startTimeUtcMs).toString())
                    .put("active_seconds",s.movingDurationMs/1000).put("distance_m",s.totalDistanceMeters).put("measured_steps",s.totalSteps)
                    .put("moving_seconds",s.observedMovingMs/1000)
                s.estimatedActiveKcal?.let {summary.put("estimated_active_kcal",it)}
                s.calorieModel?.let {summary.put("calorie_model",it)}
                s.weightKg?.let {summary.put("weight_kg_snapshot",it)}
                request("/rest/v1/activities?on_conflict=user_id,client_id",token,summary,true)
                val points=dao.getTrackPointsForSession(s.sessionId)
                val evidence=JSONArray()
                if(points.size>20000) { repeat(20001){evidence.put(JSONObject())} }
                else for(p in points)evidence.put(JSONObject().put("lat",p.latitude).put("lon",p.longitude)
                    .put("timestampUtcMs",p.timestampUtcMs).put("elapsedRealtimeMs",p.elapsedRealtimeMs)
                    .put("accuracy",p.horizontalAccuracyMeters.toDouble()).put("steps",p.cumulativeSessionSteps)
                    .put("segmentIndex",p.segmentIndex).put("mock",p.isMock))
                // Recheck ownership before the second stage as sign-out can occur
                // while the network is in flight. Old-owner responses never enter UI.
                if(session()?.optJSONObject("user")?.optString("id")!=owner)return@withContext Result.success()
                val receipt=JSONObject(request("/rest/v1/rpc/verify_walk",token,JSONObject().put("p_client_id",s.sessionId).put("p_points",evidence)))
                if(receipt.optString("status") !in listOf("verified","partially_verified","rejected"))return@withContext Result.retry()
                check(markers.edit().putBoolean("$owner:${s.sessionId}",true).commit())
            }
            Result.success()
        } catch (_: Exception) { Result.retry() }
    }
}
