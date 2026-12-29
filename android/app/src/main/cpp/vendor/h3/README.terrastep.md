# H3 native geometry

Unmodified `src/h3lib/include`, `src/h3lib/lib`, LICENSE, NOTICE and VERSION from
Uber H3 **v4.2.1**, https://github.com/uber/h3/tree/v4.2.1.
Only the core library is vendored; tests/apps/docs/build tooling are omitted.
Terrastep's parent CMake config generates `h3api.h` from the upstream template.

Used for local resolution-9 display geometry, not client-side scoring or awards.
The existing canonical server uses h3-js 4.2.1. Host regression fixtures compare
IDs against that version, and compile the same geometry helper used by JNI.
No user data or district dataset is embedded here.
