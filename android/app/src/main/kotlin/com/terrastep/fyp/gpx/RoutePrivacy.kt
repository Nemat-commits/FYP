package com.terrastep.fyp.gpx

import com.terrastep.fyp.db.TrackPointEntity
import kotlin.math.*

/** Conservative export-only filtering. Never edits the recorded original. */
object RoutePrivacy {
    data class Zone(val latitude: Double, val longitude: Double, val radius: Double)
    fun meters(a: Double, b: Double, c: Double, d: Double): Double {
        val lat = Math.toRadians(c-a); val lon = Math.toRadians(d-b)
        val h = sin(lat/2).pow(2) + cos(Math.toRadians(a))*cos(Math.toRadians(c))*sin(lon/2).pow(2)
        return 6371000 * 2 * asin(sqrt(h.coerceIn(0.0, 1.0)))
    }
    fun trim(points: List<TrackPointEntity>, zones: List<Zone>, endpointRadius: Double = 200.0): List<TrackPointEntity> {
        if (points.isEmpty()) return emptyList()
        val circles = zones + listOf(Zone(points.first().latitude,points.first().longitude,endpointRadius), Zone(points.last().latitude,points.last().longitude,endpointRadius))
        val output = mutableListOf<TrackPointEntity>()
        var previous: TrackPointEntity? = null
        var segment = 0
        for (p in points) {
            if (circles.any { meters(p.latitude,p.longitude,it.latitude,it.longitude) <= it.radius }) {
                previous = null; segment++; continue
            }
            val prev = previous
            if (prev != null) {
                val length = meters(prev.latitude,prev.longitude,p.latitude,p.longitude)
                // A line cannot intersect a circle if the endpoint is further
                // than radius + entire edge length. Otherwise split, fail-safe.
                if (prev.segmentIndex != p.segmentIndex || circles.any { meters(p.latitude,p.longitude,it.latitude,it.longitude) <= it.radius + length }) segment++
            }
            output.add(p.copy(segmentIndex=segment))
            previous = p
        }
        return output
    }
}
