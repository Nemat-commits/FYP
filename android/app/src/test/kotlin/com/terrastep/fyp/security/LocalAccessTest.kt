package com.terrastep.fyp.security
import org.junit.Assert.*
import org.junit.Test
class LocalAccessTest {
    @Test fun guestIsNotWildcard() {
        assertTrue(LocalAccess.permits(null,null))
        assertFalse(LocalAccess.permits("A",null))
        assertFalse(LocalAccess.permits(null,"A"))
    }
    @Test fun accountsAreIsolated() {
        assertTrue(LocalAccess.permits("A","A"))
        assertFalse(LocalAccess.permits("A","B"))
        assertFalse(LocalAccess.permits("B","A"))
    }
}
