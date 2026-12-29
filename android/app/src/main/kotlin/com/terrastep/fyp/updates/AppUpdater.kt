package com.terrastep.fyp.updates

import android.app.Activity
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.core.content.FileProvider
import org.json.JSONObject
import java.io.File
import java.net.HttpURLConnection
import java.net.URL
import java.security.MessageDigest
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext

/** Only GitHub release APKs; no arbitrary install URL or file from Flutter. */
class AppUpdater(private val activity: Activity) {
    private val prefs = activity.getSharedPreferences("app_updates", Activity.MODE_PRIVATE)
    private val apk get() = File(activity.cacheDir, "updates/latest.apk")
    private fun connection(url: String, api: Boolean = false): HttpURLConnection {
        require(if (api) url == "https://api.github.com/repos/${UpdatePolicy.REPOSITORY}/releases/latest" else UpdatePolicy.permitsDownload(url)) { "Untrusted update destination" }
        return (URL(url).openConnection() as HttpURLConnection).apply {
            instanceFollowRedirects = false
            connectTimeout = 15000; readTimeout = 30000
            setRequestProperty("User-Agent", "Terrastep-Android-Updater")
            setRequestProperty("Accept", if(api) "application/vnd.github+json" else "application/octet-stream")
        }
    }
    private fun <T> download(url: String, api: Boolean = false, read: (HttpURLConnection) -> T): T {
        var next = url
        var isApi = api
        repeat(6) {
            val c = connection(next, isApi)
            try {
                val code = c.responseCode
                if (code in listOf(301,302,303,307,308)) {
                    next = URL(URL(next), c.getHeaderField("Location") ?: error("Missing redirect")).toString()
                    isApi = false
                    require(UpdatePolicy.permitsDownload(next)) { "Untrusted update redirect" }
                } else {
                    check(code == 200) { if(code == 403 || code == 429) "Update checks are temporarily rate-limited. Retry later." else "Update server returned $code. Retry later." }
                    return read(c)
                }
            } finally { c.disconnect() }
        }
        error("Too many update redirects")
    }
    private fun text(url: String, api: Boolean = false): String = download(url, api) { c ->
        c.inputStream.use { input ->
            val bytes = input.readBytesLimited(1024 * 1024)
            String(bytes, Charsets.UTF_8)
        }
    }
    private fun java.io.InputStream.readBytesLimited(limit: Int): ByteArray {
        val out = java.io.ByteArrayOutputStream()
        val buffer = ByteArray(8192)
        while(true) {
            val n = read(buffer); if(n < 0) break
            require(out.size() + n <= limit) { "Update metadata too large" }
            out.write(buffer,0,n)
        }
        return out.toByteArray()
    }
    @Suppress("DEPRECATION")
    private fun installed() = activity.packageManager.getPackageInfo(activity.packageName, PackageManager.GET_SIGNATURES)
    @Suppress("DEPRECATION")
    private fun code(info: android.content.pm.PackageInfo): Long = if(Build.VERSION.SDK_INT >= 28) info.longVersionCode else info.versionCode.toLong()
    private data class Release(val tag: String, val version: String, val code: Long, val base: String, val notes: String)
    private fun latest(): Release {
        val release = JSONObject(text("https://api.github.com/repos/${UpdatePolicy.REPOSITORY}/releases/latest", true))
        check(!release.optBoolean("draft") && !release.optBoolean("prerelease")) { "No stable release available" }
        val tag = release.getString("tag_name")
        require(UpdatePolicy.releaseTag(tag)) { "Unsupported release tag" }
        val base = "https://github.com/${UpdatePolicy.REPOSITORY}/releases/download/$tag/"
        val metadata = JSONObject(text(base + "build-info.json"))
        val version = metadata.getString("version")
        val code = UpdatePolicy.releaseCode(tag, version)
        return Release(tag, version, code, base, release.optString("body").take(12000))
    }
    fun check(automatic: Boolean): Map<String, Any?> {
        val current = installed()
        val now = System.currentTimeMillis()
        if(UpdatePolicy.shouldSkip(automatic, now, prefs.getLong("last_attempt",0))) return mapOf("skipped" to true)
        prefs.edit().putLong("last_attempt",now).apply()
        val release = latest()
        return mapOf("currentVersion" to current.versionName, "currentCode" to code(current),
            "latestVersion" to release.version, "releaseNotes" to release.notes, "available" to (release.code > code(current)),
            "releaseUrl" to "https://github.com/${UpdatePolicy.REPOSITORY}/releases/tag/${release.tag}")
    }
    private fun digest(file: File): String {
        val md = MessageDigest.getInstance("SHA-256")
        file.inputStream().use { input -> val buffer=ByteArray(65536); while(true) {val n=input.read(buffer);if(n<0)break;md.update(buffer,0,n)} }
        return md.digest().joinToString("") { "%02x".format(it.toInt() and 255) }
    }
    @Suppress("DEPRECATION")
    private fun validate(file: File, expected: String, expectedVersion: String) {
        check(digest(file) == expected) { "APK checksum mismatch. Nothing was installed." }
        val archive = activity.packageManager.getPackageArchiveInfo(file.absolutePath, PackageManager.GET_SIGNATURES) ?: error("Invalid APK")
        val current = installed()
        check(UpdatePolicy.matchesReviewedArtifact(expectedVersion, archive.versionName, code(archive))) { "APK version does not match the reviewed release. Check for updates again." }
        check(archive.packageName == activity.packageName && code(archive) > code(current)) { "Not a newer Terrastep APK" }
        val old = current.signatures?.map { it.toCharsString() }?.toSet().orEmpty()
        val next = archive.signatures?.map { it.toCharsString() }?.toSet().orEmpty()
        check(old.isNotEmpty() && old == next) { "This APK uses a different signing key. Android cannot update it in place. Nothing was deleted. Export and confirm your GPX backups before considering any manual replacement; contact the pilot organiser." }
    }
    fun prepare(expectedVersion: String): Map<String, Any?> {
        val release = latest()
        check(release.version == expectedVersion) { "The release changed. Check for updates again before downloading." }
        check(release.code > code(installed())) { "You already have this build or a newer one" }
        val expected = UpdatePolicy.expectedChecksum(text(release.base + "SHA256SUMS"))
        apk.parentFile!!.mkdirs()
        if(apk.exists() && prefs.getString("sha256",null) == expected && prefs.getString("version",null) == release.version) {
            validate(apk,expected,release.version)
            return mapOf("ready" to true)
        }
        val temporary = File(apk.parentFile, "latest-${java.util.UUID.randomUUID()}.part")
        try {
            download(release.base + "terrastep-latest-arm64.apk") { c ->
                check(c.contentLengthLong <= 167772160L) { "APK exceeds update size limit" }
                var total = 0L
                val deadline = System.currentTimeMillis() + 600000L
                c.inputStream.use { input -> temporary.outputStream().use { out ->
                    val buffer = ByteArray(65536)
                    while(true) {
                        val n = input.read(buffer); if(n<0) break
                        total += n
                        check(total <= 167772160L && System.currentTimeMillis() < deadline) { "Download exceeded size/time limit. Retry on Wi-Fi." }
                        out.write(buffer,0,n)
                    }
                } }
            }
            validate(temporary,expected,release.version)
            check(temporary.renameTo(apk)) { "Could not save update" }
            check(prefs.edit().putString("sha256",expected).putString("version",release.version).commit())
            return mapOf("ready" to true)
        } finally { temporary.delete() }
    }
    suspend fun install(): Map<String,Any?> {
        check(apk.exists()) { "Download the update first" }
        withContext(Dispatchers.IO) { validate(apk,prefs.getString("sha256",null) ?: error("Download the update again"),prefs.getString("version",null) ?: error("Download the update again")) }
        check(!activity.isFinishing && !activity.isDestroyed) { "Reopen App updates to install" }
        check(com.terrastep.fyp.service.WalkRecorderService.instance?.buildTelemetryPayload()?.get("status") !in listOf("RECORDING", "PAUSED", "SAVING")) { "Finish and save your walk before updating." }
        if(Build.VERSION.SDK_INT >= 26 && !activity.packageManager.canRequestPackageInstalls()) {
            activity.startActivity(Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES, Uri.parse("package:${activity.packageName}")))
            return mapOf("permissionRequired" to true)
        }
        val uri = FileProvider.getUriForFile(activity, activity.packageName + ".fileprovider", apk)
        activity.startActivity(Intent(Intent.ACTION_VIEW).apply {
            setDataAndType(uri,"application/vnd.android.package-archive")
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        })
        return mapOf("installerOpened" to true)
    }
}
