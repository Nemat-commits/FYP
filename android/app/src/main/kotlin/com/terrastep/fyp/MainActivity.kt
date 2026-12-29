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
    companion object { private val updateBusy = java.util.concurrent.atomic.AtomicBoolean(false) }
    private var documentResult: MethodChannel.Result? = null
    private var documentFile: File? = null
    private var documentOwner: String? = null
    private fun currentOwner(): String? = com.terrastep.fyp.security.SessionVault(this).read()?.let {
        org.json.JSONObject(it).optJSONObject("user")?.optString("id")?.takeIf { id -> id.isNotBlank() }
    }
    private fun requireOwner(owner: String?) {
        check(com.terrastep.fyp.security.LocalAccess.permits(owner, currentOwner())) { "This walk belongs to another account. Sign in to its owner to open it." }
    }
    @Deprecated("Android document activity result bridge")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != 7401) return
        val pending = documentResult ?: return
        val source = documentFile
        val owner = documentOwner
        documentResult = null; documentFile = null; documentOwner = null
        if (resultCode != RESULT_OK || data?.data == null || source == null) {
            pending.error("CANCELLED", "Save cancelled. Your original remains on this phone.", null); return
        }
        lifecycleScope.launch {
            try {
                requireOwner(owner)
                withContext(Dispatchers.IO) {
                    val output = contentResolver.openOutputStream(data.data!!, "w") ?: error("Could not open selected document")
                    output.use { out -> source.inputStream().use { it.copyTo(out) } }
                }
                pending.success("selected document")
            } catch (e: Exception) { pending.error("EXPORT_ERR", e.message, null) }
        }
    }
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
        // Export cache is ephemeral; shared copies outside the app are user-controlled.
        File(cacheDir, "exports").listFiles()?.filter { System.currentTimeMillis() - it.lastModified() > 3600000 }?.forEach { it.delete() }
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
                    "getCurrentHex" -> {
                        try {
                            val lat = call.argument<Number>("latitude")?.toDouble() ?: error("Missing latitude")
                            val lon = call.argument<Number>("longitude")?.toDouble() ?: error("Missing longitude")
                            result.success(com.terrastep.fyp.geo.LocalHex.current(lat,lon))
                        } catch (e: Throwable) { result.error("HEX", "Could not load current hex", null) }
                    }
                    "checkAppUpdate", "prepareAppUpdate", "installAppUpdate" -> {
                        if (!updateBusy.compareAndSet(false, true)) {
                            result.error("APP_UPDATE", "Another update operation is running. Please wait.", null)
                            return@setMethodCallHandler
                        }
                        lifecycleScope.launch {
                            try {
                                val updater = com.terrastep.fyp.updates.AppUpdater(this@MainActivity)
                                if (call.method != "checkAppUpdate") {
                                    check(svc?.buildTelemetryPayload()?.get("status") !in listOf("RECORDING", "PAUSED", "SAVING")) { "Finish and save your walk before updating." }
                                }
                                val response = when(call.method) {
                                    "checkAppUpdate" -> withContext(Dispatchers.IO) { updater.check(call.argument<Boolean>("automatic") == true) }
                                    "prepareAppUpdate" -> withContext(Dispatchers.IO) { updater.prepare(call.argument<String>("expectedVersion") ?: error("Check for updates first")) }
                                    else -> updater.install()
                                }
                                result.success(response)
                            } catch (e: Exception) { result.error("APP_UPDATE", e.message ?: "Could not update. Retry later.", null) }
                            finally { updateBusy.set(false) }
                        }
                    }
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
                            val pending = org.json.JSONObject().put("verifier", verifier).put("created", System.currentTimeMillis()).put("owner", call.argument<String>("owner")).put("sessionOwner", currentOwner()).put("purpose", call.argument<String>("purpose") ?: "google")
                            com.terrastep.fyp.security.SessionVault(this, "oauth_pending").write(pending.toString())
                            result.success(challenge)
                        } catch (_: Exception) { result.error("OAUTH", "Could not secure Google sign-in", null) }
                    }
                    "readGoogleAuth" -> {
                        try { result.success(com.terrastep.fyp.security.SessionVault(this, "oauth_pending").read()) }
                        catch (e: Exception) { result.error("VAULT", e.message, null) }
                    }
                    "clearGoogleAuth" -> { com.terrastep.fyp.security.SessionVault(this, "oauth_pending").write(null); result.success(null) }
                    "openGoogleAuth" -> {
                        try {
                            val uri = android.net.Uri.parse(call.argument<String>("url") ?: "")
                            require(com.terrastep.fyp.security.AuthBrowserPolicy.permits(uri.toString()))
                            startActivity(Intent(Intent.ACTION_VIEW, uri).addCategory(Intent.CATEGORY_BROWSABLE))
                            result.success(null)
                        } catch (_: Exception) { result.error("OAUTH", "Could not open a browser for Google sign-in", null) }
                    }
                    "readAuthSession" -> {
                        try { result.success(com.terrastep.fyp.security.SessionVault(this).read()) }
                        catch (e: Exception) { result.error("VAULT", e.message, null) }
                    }
                    "assertAccountChangeAllowed" -> {
                        if (svc?.buildTelemetryPayload()?.get("status") in listOf("RECORDING", "PAUSED", "SAVING")) result.error("ACTIVE_WALK", "Finish the current walk before changing accounts.", null)
                        else result.success(null)
                    }
                    "writeAuthSession" -> {
                        try {
                            val value = call.argument<String>("value")
                            val nextOwner = value?.let { org.json.JSONObject(it).optJSONObject("user")?.optString("id") }
                            val tracking = svc?.buildTelemetryPayload()?.get("status")
                            check(tracking !in listOf("RECORDING", "PAUSED") || nextOwner == currentOwner()) { "Finish your walk before changing accounts." }
                            com.terrastep.fyp.security.SessionVault(this).write(value)
                            com.terrastep.fyp.sync.OutboxWorker.enqueue(this, nextOwner)
                            result.success(null)
                        } catch (_: Exception) { result.error("VAULT", "Could not securely save session", null) }
                    }
                    "cacheRestoredGpx" -> {
                        try {
                            val owner = currentOwner()
                            check(owner != null && owner == call.argument<String>("owner")) { "Account changed. Retry." }
                            val xml = call.argument<String>("xml") ?: error("Missing GPX")
                            require(xml.toByteArray(Charsets.UTF_8).size <= 8388608) { "GPX exceeds backup size limit" }
                            val directory = File(cacheDir, "exports").apply { mkdirs() }
                            val file = File(directory, "restored-${java.util.UUID.randomUUID()}.gpx")
                            file.writeText(xml)
                            result.success(file.absolutePath)
                        } catch (e: Exception) { result.error("RESTORE", e.message, null) }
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
                                val dao = TerrastepDatabase.getInstance(this@MainActivity).walkDao()
                                dao.getAllSessions().filter { com.terrastep.fyp.security.LocalAccess.permits(it.ownerId, currentOwner()) }.forEach { s ->
                                    s.gpxFilePath?.let { File(it).delete() }
                                    dao.deleteTrackPoints(s.sessionId)
                                    dao.deleteSession(s.sessionId)
                                }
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
                                result.success(svc.startWalk(currentOwner(), call.argument<Number>("weightKg")?.toDouble()))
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
                            try {
                            val owner = currentOwner()
                            val list = withContext(Dispatchers.IO) {
                                val db = TerrastepDatabase.getInstance(this@MainActivity)
                                db.walkDao().getAllSessions()
                                    .filter { com.terrastep.fyp.security.LocalAccess.permits(it.ownerId, owner) }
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
                            requireOwner(owner)
                            result.success(list)
                            } catch (e: Exception) { result.error("HISTORY_ERR", e.message, null) }
                        }
                    }
                    "getSessionDetail" -> {
                        val sessionId = call.argument<String>("sessionId") ?: ""
                        lifecycleScope.launch {
                            try {
                            val owner = currentOwner()
                            val detail = withContext(Dispatchers.IO) {
                                val db = TerrastepDatabase.getInstance(this@MainActivity)
                                val session = db.walkDao().getSession(sessionId) ?: error("Session not found")
                                requireOwner(session.ownerId)
                                val points = db.walkDao().getTrackPointsForSession(sessionId)
                                val gpxFile = session?.gpxFilePath?.let { File(it) }
                                val gpxContent = if (gpxFile != null && gpxFile.exists()) {
                                    gpxFile.readText()
                                } else if (session != null) {
                                    val generated = GpxFileWriter.writeSessionGpx(this@MainActivity, session, points)
                                    db.walkDao().setGpxPath(sessionId, generated.absolutePath)
                                    generated.readText()
                                } else ""

                                mapOf(
                                    "sessionId" to sessionId,
                                    "gpxXml" to gpxContent,
                                    "gpxFilePath" to (db.walkDao().getSession(sessionId)?.gpxFilePath ?: ""),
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
                            requireOwner(owner)
                            result.success(detail)
                            } catch (e: Exception) { result.error("DETAIL_ERR", e.message, null) }
                        }
                    }
                    "exportToDownloads", "prepareShareGpx" -> {
                        val sessionId = call.argument<String>("sessionId") ?: ""
                        lifecycleScope.launch {
                            try {
                                check(documentResult == null) { "Finish the current save dialog first." }
                                val owner = currentOwner()
                                val file = withContext(Dispatchers.IO) {
                                    val db = TerrastepDatabase.getInstance(this@MainActivity)
                                    val session = db.walkDao().getSession(sessionId)
                                        ?: throw IllegalStateException("Session not found")
                                    requireOwner(session.ownerId)
                                    val points = db.walkDao().getTrackPointsForSession(sessionId)
                                    if (call.method == "prepareShareGpx" && call.argument<Boolean>("trimmed") != false) {
                                        val zones = (call.argument<List<Map<String, Any?>>>("zones") ?: emptyList()).map { z ->
                                            com.terrastep.fyp.gpx.RoutePrivacy.Zone((z["latitude"] as Number).toDouble(), (z["longitude"] as Number).toDouble(), (z["radius_m"] as Number).toDouble())
                                        }
                                        val trimmed = com.terrastep.fyp.gpx.RoutePrivacy.trim(points, zones)
                                        check(trimmed.isNotEmpty()) { "No route remains after privacy trimming. Share stats only instead." }
                                        return@withContext GpxFileWriter.writeSessionGpx(this@MainActivity, session, trimmed, privacyCopy = true)
                                    }
                                    val file = session.gpxFilePath?.let { File(it) }?.takeIf { it.exists() }
                                        ?: GpxFileWriter.writeSessionGpx(this@MainActivity, session, points)
                                    db.walkDao().setGpxPath(sessionId, file.absolutePath)
                                    file
                                }
                                requireOwner(owner)
                                if (call.method == "prepareShareGpx") {
                                    val dir = File(cacheDir, "exports").apply { mkdirs() }
                                    val shared = File(dir, file.name)
                                    if (file.canonicalPath != shared.canonicalPath) file.copyTo(shared, overwrite = true)
                                    result.success(shared.absolutePath)
                                } else {
                                    documentResult = result; documentFile = file; documentOwner = owner
                                    try {
                                        startActivityForResult(Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
                                            addCategory(Intent.CATEGORY_OPENABLE)
                                            type = "application/gpx+xml"
                                            putExtra(Intent.EXTRA_TITLE, file.name)
                                        }, 7401)
                                    } catch (e: Exception) {
                                        documentResult = null; documentFile = null; throw e
                                    }
                                }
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
