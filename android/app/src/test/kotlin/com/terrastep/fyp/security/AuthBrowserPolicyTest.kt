package com.terrastep.fyp.security
import org.junit.Assert.*
import org.junit.Test
class AuthBrowserPolicyTest {
    @Test fun acceptsOnlyExpectedProviderHandoffs() {
        assertTrue(AuthBrowserPolicy.permits("https://iaoqwxcyjkpvpqwoszih.supabase.co/auth/v1/authorize?provider=google"))
        assertTrue(AuthBrowserPolicy.permits("https://accounts.google.com/o/oauth2/v2/auth?client_id=test"))
        assertFalse(AuthBrowserPolicy.permits("https://accounts.google.com.evil.invalid/o/oauth2/v2/auth"))
        assertFalse(AuthBrowserPolicy.permits("https://attacker@accounts.google.com/o/oauth2/v2/auth"))
        assertFalse(AuthBrowserPolicy.permits("http://accounts.google.com/o/oauth2/v2/auth"))
        assertFalse(AuthBrowserPolicy.permits("https://accounts.google.com:8443/o/oauth2/v2/auth"))
        assertFalse(AuthBrowserPolicy.permits("https://accounts.google.com/unrelated"))
    }
}
