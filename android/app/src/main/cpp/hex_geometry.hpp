#pragma once
#include <stdexcept>
#include <cmath>
#include <sstream>
#include <iomanip>
#include <locale>
extern "C" {
#include "h3api.h"
}
inline std::string currentHexJson(double latitude, double longitude) {
    if (!std::isfinite(latitude) || !std::isfinite(longitude) || latitude < -90 || latitude > 90 || longitude < -180 || longitude > 180) {
        throw std::invalid_argument("Invalid location");
    }
    constexpr double radians = 0.017453292519943295;
    LatLng location{latitude * radians, longitude * radians};
    H3Index cell = 0;
    CellBoundary boundary{};
    if (latLngToCell(&location, 9, &cell) != E_SUCCESS || cellToBoundary(cell, &boundary) != E_SUCCESS || boundary.numVerts < 3) {
        throw std::runtime_error("Could not calculate current hex");
    }
    std::ostringstream out;
    out.imbue(std::locale::classic());
    out << std::setprecision(14) << "{\"type\":\"Feature\",\"properties\":{\"cell_id\":\"" << std::hex << cell << std::dec
        << "\",\"owned\":false,\"mine\":false,\"name\":\"\",\"color\":\"neutral\"},\"geometry\":{\"type\":\"Polygon\",\"coordinates\":[[";
    for (int i = 0; i <= boundary.numVerts; ++i) {
        if (i) out << ',';
        const auto &point = boundary.verts[i % boundary.numVerts];
        out << '[' << point.lng / radians << ',' << point.lat / radians << ']';
    }
    out << "]]}}";
    return out.str();
}
