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
 @Test fun metadataMustMatchTagAndAndroidBuildRange() {
  assertEquals(46L,UpdatePolicy.releaseCode("v0.4.6","0.4.6+46"))
  for(version in listOf("0.4.5+46","0.4.6+0","0.4.6+2100000001","0.4.6+999999999999999999999999","0.4.6","../x")) {
   try { UpdatePolicy.releaseCode("v0.4.6",version);fail(version) } catch(_:IllegalArgumentException) {}
  }
 }
 @Test fun manualCheckBypassesThrottleAndClockRollbackRetries() {
  assertTrue(UpdatePolicy.shouldSkip(true,1000,999))
  assertFalse(UpdatePolicy.shouldSkip(false,1000,999))
  assertFalse(UpdatePolicy.shouldSkip(true,21601000,1000))
  assertFalse(UpdatePolicy.shouldSkip(true,999,1000))
 }
 @Test fun apkMustMatchExactlyWhatWasReviewed() {
  assertTrue(UpdatePolicy.matchesReviewedArtifact("0.4.6+46","0.4.6",46))
  assertFalse(UpdatePolicy.matchesReviewedArtifact("0.4.6+46","0.4.5",46))
  assertFalse(UpdatePolicy.matchesReviewedArtifact("0.4.6+46","0.4.6",47))
  assertFalse(UpdatePolicy.matchesReviewedArtifact("0.4.6+46",null,46))
 }
}
