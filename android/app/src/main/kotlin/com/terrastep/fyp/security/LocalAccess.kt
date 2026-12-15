package com.terrastep.fyp.security

/** Null denotes guest, never a wildcard. No automatic account adoption. */
object LocalAccess {
    fun permits(recordOwner: String?, currentOwner: String?): Boolean = recordOwner == currentOwner
}
