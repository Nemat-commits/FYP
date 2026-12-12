package com.terrastep.fyp.security
import java.net.URI

/** Browser hand-off only; never accepts an arbitrary server-returned URL. */
object AuthBrowserPolicy {
    fun permits(url: String): Boolean = try {
        val uri = URI(url)
        uri.scheme == "https" && uri.rawUserInfo == null && (uri.port == -1 || uri.port == 443) && (
            uri.host == "iaoqwxcyjkpvpqwoszih.supabase.co" && uri.path.startsWith("/auth/v1/") ||
            uri.host == "accounts.google.com" && uri.path in listOf("/o/oauth2/v2/auth", "/o/oauth2/auth")
        )
    } catch (_: Exception) { false }
}
