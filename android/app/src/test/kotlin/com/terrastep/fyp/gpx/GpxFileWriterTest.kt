package com.terrastep.fyp.gpx

import com.terrastep.fyp.db.*
import org.junit.Assert.*
import org.junit.Test
import java.io.ByteArrayOutputStream
import javax.xml.parsers.DocumentBuilderFactory

class GpxFileWriterTest {
    private fun point(i: Int, segment: Int = 0) = TrackPointEntity(sessionId="s",segmentIndex=segment,sequenceNumber=i,
        latitude=34.16,longitude=73.22+i*0.001,altitudeMeters=0.0,horizontalAccuracyMeters=5f,speedMetersPerSec=0f,
        timestampUtcMs=i*10000L,elapsedRealtimeMs=i*10000L,cumulativeSessionSteps=i*12,isMock=false,hexCellId="")
    private val session = WalkSessionEntity(sessionId="s",title="Walk & Run <Morning>",startTimeUtcMs=0,endTimeUtcMs=100000,
        elapsedDurationMs=100000,movingDurationMs=100000,totalSteps=120,baselineStepsAtStart=null,totalDistanceMeters=1000.0,
        visitedHexIdsJson="[]",gpxFilePath=null,status="COMPLETED")
    private fun xml(points: List<TrackPointEntity>, privacy: Boolean = false): org.w3c.dom.Document {
        val out = ByteArrayOutputStream()
        GpxFileWriter.writeDocument(out,session,points,privacy)
        return DocumentBuilderFactory.newInstance().apply { isNamespaceAware=true }.newDocumentBuilder().parse(out.toByteArray().inputStream())
    }
    @Test fun emptyAndSinglePointAreValidXml() {
        assertEquals("gpx",xml(emptyList()).documentElement.localName)
        assertEquals("1.1",xml(emptyList()).documentElement.getAttribute("version"))
        assertEquals(1,xml(listOf(point(0))).getElementsByTagName("trkpt").length)
    }
    @Test fun escapesTitleAndOmitsUnmeasuredSensors() {
        val doc=xml(listOf(point(0)))
        assertEquals(session.title,doc.getElementsByTagName("name").item(0).textContent)
        assertEquals(0,doc.getElementsByTagName("ele").length)
        assertEquals(0,doc.getElementsByTagName("terrastep:speed_mps").length)
    }
    @Test fun preservesSegmentsAndMeasuredSensors() {
        val doc=xml(listOf(point(0).copy(hasAltitude=true,hasSpeed=true),point(1,1)))
        assertEquals(2,doc.getElementsByTagName("trkseg").length)
        assertTrue(doc.getElementsByTagName("ele").length>0)
        assertEquals(1,doc.getElementsByTagName("terrastep:speed_mps").length)
    }
    @Test fun privacyCopyHasNoWaypointsOrTimesOrOriginalTitle() {
        val doc=xml(listOf(point(4),point(5)),true)
        assertEquals(0,doc.getElementsByTagName("wpt").length)
        assertEquals(0,doc.getElementsByTagName("time").length)
        assertEquals("Shared walk",doc.getElementsByTagName("name").item(0).textContent)
    }
    @Test fun trimsEndpointsAndZonesWithoutMutatingOriginal() {
        val original=(0..20).map { point(it) }
        val zone=RoutePrivacy.Zone(34.16,73.23,150.0)
        val trimmed=RoutePrivacy.trim(original,listOf(zone))
        assertTrue(trimmed.isNotEmpty())
        assertTrue(trimmed.all { RoutePrivacy.meters(it.latitude,it.longitude,zone.latitude,zone.longitude)>zone.radius })
        assertTrue(trimmed.all { RoutePrivacy.meters(it.latitude,it.longitude,original.first().latitude,original.first().longitude)>200 })
        assertTrue(trimmed.all { RoutePrivacy.meters(it.latitude,it.longitude,original.last().latitude,original.last().longitude)>200 })
        assertTrue(trimmed.map { it.segmentIndex }.distinct().size>1)
        assertEquals(21,original.size)
        assertEquals(0,original.last().segmentIndex)
        assertTrue(RoutePrivacy.trim(listOf(point(0)),emptyList()).isEmpty())
    }
}
