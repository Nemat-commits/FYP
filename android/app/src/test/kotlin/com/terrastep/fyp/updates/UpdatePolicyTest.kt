package com.terrastep.fyp.updates
import org.junit.Assert.*
import org.junit.Test
class UpdatePolicyTest {
 @Test fun fixedReleaseAndSignedAssetHostsOnly() {
  assertTrue(UpdatePolicy.permitsDownload("https://github.com/Nemat-commits/FYP/releases/download/v0.4.4/terrastep-latest-arm64.apk"))
  assertTrue(UpdatePolicy.permitsDownload("https://release-assets.githubusercontent.com/github-production-release-asset/test"))
  for(url in listOf("http://github.com/Nemat-commits/FYP/releases/download/v1/x","https://github.com/attacker/FYP/releases/download/v1/x","https://github.com.evil.invalid/x","https://user@github.com/Nemat-commits/FYP/releases/download/v1/x","https://github.com:444/Nemat-commits/FYP/releases/download/v1/x","file:///tmp/x.apk")) assertFalse(url,UpdatePolicy.permitsDownload(url))
 }
 @Test fun oneExactApkChecksumRequired() {
  val sha="a".repeat(64)
  assertEquals(sha,UpdatePolicy.expectedChecksum("$sha  terrastep-latest-arm64.apk\n"))
  for(value in listOf("$sha other.apk","bad terrastep-latest-arm64.apk","$sha  terrastep-latest-arm64.apk\n$sha  terrastep-latest-arm64.apk")) {
   try { UpdatePolicy.expectedChecksum(value);fail("Accepted missing/ambiguous checksum") } catch(_:IllegalArgumentException) {}
  }
 }
 @Test fun releaseTagCannotChangeRepositoryOrUrl() {
  assertTrue(UpdatePolicy.releaseTag("v0.4.4"))
  assertFalse(UpdatePolicy.releaseTag("v1/../../evil"))
  assertFalse(UpdatePolicy.releaseTag("https://evil.invalid"))
 }
}
