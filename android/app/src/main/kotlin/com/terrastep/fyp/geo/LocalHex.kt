package com.terrastep.fyp.geo

/** Genuine H3 4.2.1 resolution-9 cell. Display only; awards stay server-side. */
object LocalHex {
    init { System.loadLibrary("terrastep_hex") }
    external fun current(latitude: Double, longitude: Double): String
}
