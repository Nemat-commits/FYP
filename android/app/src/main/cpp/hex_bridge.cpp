#include <jni.h>
#include "hex_geometry.hpp"
extern "C" JNIEXPORT jstring JNICALL
Java_com_terrastep_fyp_geo_LocalHex_current(JNIEnv *env, jobject, jdouble latitude, jdouble longitude) {
    try { return env->NewStringUTF(currentHexJson(latitude,longitude).c_str()); }
    catch (const std::exception &e) {
        env->ThrowNew(env->FindClass("java/lang/IllegalArgumentException"),e.what());
        return nullptr;
    }
}
