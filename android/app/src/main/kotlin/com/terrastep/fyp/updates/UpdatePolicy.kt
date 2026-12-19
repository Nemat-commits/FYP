package com.terrastep.fyp.updates

import java.net.URI

object UpdatePolicy {
    const val REPOSITORY = "Nemat-commits/FYP"
    fun releaseTag(tag: String): Boolean = Regex("v[0-9]+\\.[0-9]+\\.[0-9]+").matches(tag)
    fun permitsDownload(url: String): Boolean = try {
        val u = URI(url)
        u.scheme == "https" && u.rawUserInfo == null && (u.port == -1 || u.port == 443) && (
            u.host == "github.com" && u.path.startsWith("/$REPOSITORY/releases/download/") ||
            u.host == "release-assets.githubusercontent.com" || u.host == "objects.githubusercontent.com"
        )
    } catch (_: Exception) { false }
    fun expectedChecksum(text: String): String = text.lineSequence().mapNotNull {
        Regex("^([0-9a-fA-F]{64})\\s+\\*?terrastep-latest-arm64\\.apk\\s*$").matchEntire(it)?.groupValues?.get(1)?.lowercase()
    }.toList().let { require(it.size == 1) { "Release checksum missing or ambiguous" }; it.single() }
}
