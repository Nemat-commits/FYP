package com.terrastep.fyp.gpx

import android.content.Context
import com.terrastep.fyp.db.TrackPointEntity
import com.terrastep.fyp.db.WalkSessionEntity
import java.io.File
import java.text.SimpleDateFormat
import java.util.*

object GpxFileWriter {
    private val isoFormat = SimpleDateFormat("yyyy-MM-dd'T'HH:mm:ss.SSS'Z'", Locale.US).apply {
        timeZone = TimeZone.getTimeZone("UTC")
    }
    private val fileTimestampFormat = SimpleDateFormat("yyyyMMdd_HHmmss", Locale.US)

    @Synchronized
    fun writeSessionGpx(
        context: Context,
        session: WalkSessionEntity,
        points: List<TrackPointEntity>,
        privacyCopy: Boolean = false
    ): File {
        val gpxDir = if (privacyCopy) File(context.cacheDir, "exports") else File(context.filesDir, "gpx/${session.ownerId ?: "guest"}")
        if (!gpxDir.exists()) gpxDir.mkdirs()

        val shortId = session.sessionId.filter { it.isLetterOrDigit() || it == '-' }.take(64)
        val ts = fileTimestampFormat.format(Date(session.startTimeUtcMs))
        val outFile = File(gpxDir, if (privacyCopy) "terrastep_trimmed_${shortId}.gpx" else "terrastep_${ts}_${shortId}.gpx")

        val atomic = android.util.AtomicFile(outFile)
        val fos = atomic.startWrite()
        try {
            writeDocument(fos, session, points, privacyCopy)
            atomic.finishWrite(fos)
        } catch (e: Exception) {
            atomic.failWrite(fos)
            throw e
        }
        return outFile
    }

    @Synchronized
    internal fun writeDocument(output: java.io.OutputStream, session: WalkSessionEntity, points: List<TrackPointEntity>, privacyCopy: Boolean = false) {
            val serializer = org.xmlpull.v1.XmlPullParserFactory.newInstance().newSerializer()
            serializer.setOutput(output, "UTF-8")
            serializer.startDocument("UTF-8", true)
            serializer.setFeature("http://xmlpull.org/v1/doc/features.html#indent-output", true)

            serializer.startTag(null, "gpx")
            serializer.attribute(null, "version", "1.1")
            serializer.attribute(null, "creator", "Terrastep Android Walking Pilot")
            serializer.attribute(null, "xmlns", "http://www.topografix.com/GPX/1/1")
            serializer.attribute(null, "xmlns:xsi", "http://www.w3.org/2001/XMLSchema-instance")
            serializer.attribute(null, "xmlns:terrastep", "https://terrastep.fyp/schema/gpx/v1")
            serializer.attribute(
                null,
                "xsi:schemaLocation",
                "http://www.topografix.com/GPX/1/1 http://www.topografix.com/GPX/1/1/gpx.xsd"
            )

            // <metadata>
            serializer.startTag(null, "metadata")
            serializer.startTag(null, "name")
            serializer.text(if (privacyCopy) "Shared walk" else session.title)
            serializer.endTag(null, "name")

            serializer.startTag(null, "desc")
            val distKm = String.format(Locale.US, "%.2f", session.totalDistanceMeters / 1000.0)
            serializer.text("Steps: ${session.totalSteps} | Distance: ${distKm} km | Points: ${points.size}")
            serializer.endTag(null, "desc")

            if (!privacyCopy) {
                serializer.startTag(null, "time")
                serializer.text(isoFormat.format(Date(session.startTimeUtcMs)))
                serializer.endTag(null, "time")
            }

            if (points.isNotEmpty()) {
                val minLat = points.minOf { it.latitude }
                val maxLat = points.maxOf { it.latitude }
                val minLon = points.minOf { it.longitude }
                val maxLon = points.maxOf { it.longitude }
                serializer.startTag(null, "bounds")
                serializer.attribute(null, "minlat", String.format(Locale.US, "%.7f", minLat))
                serializer.attribute(null, "minlon", String.format(Locale.US, "%.7f", minLon))
                serializer.attribute(null, "maxlat", String.format(Locale.US, "%.7f", maxLat))
                serializer.attribute(null, "maxlon", String.format(Locale.US, "%.7f", maxLon))
                serializer.endTag(null, "bounds")
            }
            serializer.endTag(null, "metadata")

            // Originals only: endpoint waypoints can expose a home/work address.
            if (!privacyCopy && points.isNotEmpty()) {
                val first = points.first()
                writeWaypoint(serializer, first.latitude, first.longitude, first.altitudeMeters.takeIf { first.hasAltitude }, first.timestampUtcMs, "START")
                if (points.size > 1) {
                    val last = points.last()
                    writeWaypoint(serializer, last.latitude, last.longitude, last.altitudeMeters.takeIf { last.hasAltitude }, last.timestampUtcMs, "FINISH")
                }
            }

            // <trk>
            serializer.startTag(null, "trk")
            serializer.startTag(null, "name")
            serializer.text(if (privacyCopy) "Shared walk" else session.title)
            serializer.endTag(null, "name")

            serializer.startTag(null, "type")
            serializer.text("walking")
            serializer.endTag(null, "type")
            val groupedBySegment = points.groupBy { it.segmentIndex }.toSortedMap()
            for ((_, segPoints) in groupedBySegment) {
                serializer.startTag(null, "trkseg")
                for (pt in segPoints) {
                    serializer.startTag(null, "trkpt")
                    serializer.attribute(null, "lat", String.format(Locale.US, "%.7f", pt.latitude))
                    serializer.attribute(null, "lon", String.format(Locale.US, "%.7f", pt.longitude))

                    if (pt.hasAltitude) {
                        serializer.startTag(null, "ele")
                        serializer.text(String.format(Locale.US, "%.1f", pt.altitudeMeters))
                        serializer.endTag(null, "ele")
                    }

                    if (!privacyCopy) {
                    serializer.startTag(null, "time")
                    serializer.text(isoFormat.format(Date(pt.timestampUtcMs)))
                    serializer.endTag(null, "time")

                    serializer.startTag(null, "extensions")
                    serializer.startTag(null, "terrastep:accuracy_m")
                    serializer.text(String.format(Locale.US, "%.1f", pt.horizontalAccuracyMeters))
                    serializer.endTag(null, "terrastep:accuracy_m")
                    serializer.startTag(null, "terrastep:steps")
                    serializer.text(pt.cumulativeSessionSteps.toString())
                    serializer.endTag(null, "terrastep:steps")

                    if (pt.hasSpeed) {
                        serializer.startTag(null, "terrastep:speed_mps")
                        serializer.text(String.format(Locale.US, "%.2f", pt.speedMetersPerSec))
                        serializer.endTag(null, "terrastep:speed_mps")
                    }

                    serializer.endTag(null, "extensions")
                    }

                    serializer.endTag(null, "trkpt")
                }
                serializer.endTag(null, "trkseg")
            }

            serializer.endTag(null, "trk")
            serializer.endTag(null, "gpx")
            serializer.endDocument()
            serializer.flush()
    }

    private fun writeWaypoint(
        serializer: org.xmlpull.v1.XmlSerializer,
        lat: Double,
        lon: Double,
        ele: Double?,
        timeMs: Long,
        label: String
    ) {
        serializer.startTag(null, "wpt")
        serializer.attribute(null, "lat", String.format(Locale.US, "%.7f", lat))
        serializer.attribute(null, "lon", String.format(Locale.US, "%.7f", lon))
        if (ele != null) {
            serializer.startTag(null, "ele")
            serializer.text(String.format(Locale.US, "%.1f", ele))
            serializer.endTag(null, "ele")
        }
        serializer.startTag(null, "time")
        serializer.text(isoFormat.format(Date(timeMs)))
        serializer.endTag(null, "time")
        serializer.startTag(null, "name")
        serializer.text(label)
        serializer.endTag(null, "name")
        serializer.endTag(null, "wpt")
    }

}
