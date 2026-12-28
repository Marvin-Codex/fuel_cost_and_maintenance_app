package com.example.fuel_cost_and_maintenance_app

import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "fuelapp/integrity")
            .setMethodCallHandler { call, result ->
                if (call.method == "rootReason") result.success(rootReason()) else result.notImplemented()
            }
    }

    /** Why this phone looks rooted, or null when nothing suspicious was found. */
    private fun rootReason(): String? {
        if (Build.TAGS?.contains("test-keys") == true) return "test-keys build"
        val paths = listOf(
            "/system/app/Superuser.apk", "/sbin/su", "/system/bin/su", "/system/xbin/su",
            "/data/local/xbin/su", "/data/local/bin/su", "/system/sd/xbin/su",
            "/system/bin/failsafe/su", "/data/local/su", "/su/bin/su", "/system/xbin/daemonsu",
            "/system/etc/init.d/99SuperSUDaemon", "/sbin/.magisk", "/data/adb/magisk",
            "/debug_ramdisk/.magisk"
        )
        paths.firstOrNull { File(it).exists() }?.let { return "su/magisk file: $it" }
        return try {
            val process = Runtime.getRuntime().exec(arrayOf("/system/xbin/which", "su"))
            val found = process.inputStream.bufferedReader().readLine()
            if (found != null) "su on PATH" else null
        } catch (e: Exception) {
            null
        }
    }
}
