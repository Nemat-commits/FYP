package com.terrastep.fyp

import android.content.Intent
import android.os.Build
import android.os.Bundle
import androidx.lifecycle.lifecycleScope
import com.terrastep.fyp.db.TerrastepDatabase
import com.terrastep.fyp.gpx.GpxFileWriter
import com.terrastep.fyp.service.WalkRecorderService
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import java.io.File

class MainActivity : FlutterActivity() {
    private var authChannel: MethodChannel? = null
    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        intent.dataString?.let { authChannel?.invokeMethod("authCallback", it) }
    }

    private val METHOD_CHANNEL = "com.terrastep.fyp/methods"
    private val EVENT_CHANNEL = "com.terrastep.fyp/telemetry"

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val serviceIntent = Intent(this, WalkRecorderService::class.java)
        startService(serviceIntent)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        EventChannel(flutterEngine.dartExecutor.binaryMessenger, EVENT_CHANNEL)
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    WalkRecorderService.telemetryListener = { payload ->
                        events?.success(payload)
                    }
                    WalkRecorderService.instance?.let {
                        events?.success(it.buildTelemetryPayload())
                    }
                }

                override fun onCancel(arguments: Any?) {
                    WalkRecorderService.telemetryListener = null
                }
            })

        authChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, METHOD_CHANNEL)
        authChannel!!.setMethodCallHandler { call, result ->
                val svc = WalkRecorderService.instance
                when (call.method) {
                    "consumeAuthLink" -> {
                        val link = intent?.dataString
                        intent?.data = null
                        result.success(link)
                    }
                    "prepareGoogleAuth" -> {
                        try {
                            val bytes = ByteArray(32).also { java.security.SecureRandom().nextBytes(it) }
                            val flags = android.util.Base64.URL_SAFE or android.util.Base64.NO_WRAP or android.util.Base64.NO_PADDING
                            val verifier = android.util.Base64.encodeToString(bytes, flags)
                            val challenge = android.util.Base64.encodeToString(java.security.MessageDigest.getInstance("SHA-256").digest(verifier.toByteArray(Charsets.US_ASCII)), flags)
                            val pending = org.json.JSONObject().put("verifier", verifier).put("created", System.currentTimeMillis()).put("owner", call.argument<String>("owner"))
                            com.terrastep.fyp.security.SessionVault(this, "oauth_pending").write(pending.toString())
                            result.success(challenge)
                        } catch (_: Exception) { result.error("OAUTH", "Could not secure Google sign-in", null) }
                    }
                    "readGoogleAuth" -> result.success(com.terrastep.fyp.security.SessionVault(this, "oauth_pending").read())
                    "clearGoogleAuth" -> { com.terrastep.fyp.security.SessionVault(this, "oauth_pending").write(null); result.success(null) }
                    "openGoogleAuth" -> {
                        try {
                            val uri = android.net.Uri.parse(call.argument<String>("url") ?: "")
                            require(uri.scheme == "https" && uri.host == "iaoqwxcyjkpvpqwoszih.supabase.co" && uri.path?.startsWith("/auth/v1/") == true)
                            startActivity(Intent(Intent.ACTION_VIEW, uri).addCategory(Intent.CATEGORY_BROWSABLE))
                            result.success(null)
                        } catch (_: Exception) { result.error("OAUTH", "Could not open a browser for Google sign-in", null) }
                    }
                    "readAuthSession" -> result.success(com.terrastep.fyp.security.SessionVault(this).read())
                    "writeAuthSession" -> {
                        try {
                            com.terrastep.fyp.security.SessionVault(this).write(call.argument<String>("value"))
                            result.success(null)
                        } catch (_: Exception) { result.error("VAULT", "Could not securely save session", null) }
                    }
                    "writeAccountExport" -> {
                        try {
                            val directory = File(cacheDir, "exports").apply { mkdirs() }
                            val file = File(directory, "terrastep-private-account.json")
                            file.writeText(call.argument<String>("json") ?: "{}")
                            result.success(file.absolutePath)
                        } catch (e: Exception) { result.error("EXPORT", "Could not create private export", null) }
                    }
                    "deleteLocalHistory" -> {
                        lifecycleScope.launch {
                            svc?.finishWalk()
                            svc?.stopLocationPreview()
                            withContext(Dispatchers.IO) {
                                File(cacheDir, "exports").deleteRecursively()
                                File(filesDir, "gpx").deleteRecursively()
                                getExternalFilesDir(null)?.let { File(it, "gpx").deleteRecursively() }
                                val dao = TerrastepDatabase.getInstance(this@MainActivity).walkDao()
                                dao.getAllSessions().forEach { s ->
                                    s.gpxFilePath?.let { File(it).delete() }
                                    dao.deleteTrackPoints(s.sessionId)
                                    dao.deleteSession(s.sessionId)
                                }
                                TerrastepDatabase.getInstance(this@MainActivity).clearAllTables()
                            }
                            result.success(null)
                        }
                    }
                    "startLocationPreview" -> {
                        result.success(svc?.startLocationPreview() ?: emptyMap<String, Any?>())
                    }
                    "stopLocationPreview" -> {
                        svc?.stopLocationPreview()
                        result.success(null)
                    }
                    "getDiagnostics" -> {
                        result.success(svc?.getDiagnostics() ?: emptyMap<String, Any?>())
                    }
                    "startWalk" -> {
                        lifecycleScope.launch {
                            try {
                                checkNotNull(svc) { "Tracker is starting. Retry in a moment." }
                                result.success(svc.startWalk(call.argument<String>("ownerId"), call.argument<Number>("weightKg")?.toDouble()))
                            } catch (e: Exception) { result.error("START_WALK", e.message, null) }
                        }
                    }
                    "pauseWalk" -> {
                        result.success(svc?.pauseWalk() ?: emptyMap<String, Any?>())
                    }
                    "resumeWalk" -> {
                        result.success(svc?.resumeWalk() ?: emptyMap<String, Any?>())
                    }
                    "finishWalk" -> {
                        lifecycleScope.launch {
                            try {
                                val summary = svc?.finishWalk() ?: emptyMap()
                                result.success(summary)
                            } catch (e: Exception) { result.error("FINISH_WALK", e.message, null) }
                        }
                    }
                    "getSavedSessions" -> {
                        lifecycleScope.launch {
                            val list = withContext(Dispatchers.IO) {
                                val db = TerrastepDatabase.getInstance(this@MainActivity)
                                db.walkDao().getAllSessions()
                                    .filterNot { it.title.startsWith("Abbottabad Pilot Trail") }
                                    .map { s ->
                                    mapOf(
                                        "sessionId" to s.sessionId,
                                        "title" to s.title,
                                        "startTimeUtcMs" to s.startTimeUtcMs,
                                        "endTimeUtcMs" to s.endTimeUtcMs,
                                        "elapsedDurationMs" to s.elapsedDurationMs,
                                        "movingDurationMs" to s.movingDurationMs,
                                        "totalSteps" to s.totalSteps,
                                        "totalDistanceMeters" to s.totalDistanceMeters,
                                        "gpxFilePath" to s.gpxFilePath,
                                        "observedMovingMs" to s.observedMovingMs,
                                        "estimatedActiveKcal" to s.estimatedActiveKcal,
                                        "calorieModel" to s.calorieModel,
                                        "weightKg" to s.weightKg,
                                        "ownerId" to s.ownerId,
                                        "status" to s.status
                                    )
                                }
                            }
                            result.success(list)
                        }
                    }
                    "getSessionDetail" -> {
                        val sessionId = call.argument<String>("sessionId") ?: ""
                        lifecycleScope.launch {
                            val detail = withContext(Dispatchers.IO) {
                                val db = TerrastepDatabase.getInstance(this@MainActivity)
                                val session = db.walkDao().getSession(sessionId)
                                val points = db.walkDao().getTrackPointsForSession(sessionId)
                                val gpxFile = session?.gpxFilePath?.let { File(it) }
                                val gpxContent = if (gpxFile != null && gpxFile.exists()) {
                                    gpxFile.readText()
                                } else if (session != null) {
                                    val generated = GpxFileWriter.writeSessionGpx(this@MainActivity, session, points)
                                    generated.readText()
                                } else ""

                                mapOf(
                                    "sessionId" to sessionId,
                                    "gpxXml" to gpxContent,
                                    "gpxFilePath" to (session?.gpxFilePath ?: ""),
                                    "pointCount" to points.size,
                                    "points" to points.map { pt ->
                                        mapOf(
                                            "lat" to pt.latitude,
                                            "lon" to pt.longitude,
                                            "ele" to if (pt.hasAltitude) pt.altitudeMeters else null,
                                            "steps" to pt.cumulativeSessionSteps,
                                            "segmentIndex" to pt.segmentIndex,
                                            "timestampUtcMs" to pt.timestampUtcMs,
                                            "elapsedRealtimeMs" to pt.elapsedRealtimeMs,
                                            "accuracy" to pt.horizontalAccuracyMeters.toDouble(),
                                            "mock" to pt.isMock
                                        )
                                    }
                                )
                            }
                            result.success(detail)
                        }
                    }
                    "exportToDownloads" -> {
                        val sessionId = call.argument<String>("sessionId") ?: ""
                        lifecycleScope.launch {
                            try {
                                val savedPath = withContext(Dispatchers.IO) {
                                    val db = TerrastepDatabase.getInstance(this@MainActivity)
                                    val session = db.walkDao().getSession(sessionId)
                                        ?: throw IllegalStateException("Session not found")
                                    val points = db.walkDao().getTrackPointsForSession(sessionId)
                                    val file = session.gpxFilePath?.let { File(it) }?.takeIf { it.exists() }
                                        ?: GpxFileWriter.writeSessionGpx(this@MainActivity, session, points)
                                    GpxFileWriter.copyToPublicDownloads(this@MainActivity, file)
                                }
                                result.success(savedPath)
                            } catch (e: Exception) {
                                result.error("EXPORT_ERR", e.message, null)
                            }
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }

}
