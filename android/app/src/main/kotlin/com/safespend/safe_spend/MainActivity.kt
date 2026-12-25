package com.safespend.safe_spend

import android.content.Intent
import android.net.Uri
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        Updater.register(this, flutterEngine.dartExecutor.binaryMessenger)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "kaasuwise/upi")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "list" -> result.success(upiApps())
                    "open" -> result.success(openApp(call.arguments as String))
                    else -> result.notImplemented()
                }
            }
    }

    /** Installed apps that accept UPI payments and can be opened from the launcher. */
    private fun upiApps(): List<Map<String, String>> =
        packageManager
            .queryIntentActivities(Intent(Intent.ACTION_VIEW, Uri.parse("upi://pay")), 0)
            .map { it.activityInfo.applicationInfo }
            .distinctBy { it.packageName }
            .filter { packageManager.getLaunchIntentForPackage(it.packageName) != null }
            .map { mapOf("id" to it.packageName, "label" to packageManager.getApplicationLabel(it).toString()) }

    private fun openApp(id: String): Boolean {
        val intent = packageManager.getLaunchIntentForPackage(id) ?: return false
        return try {
            startActivity(intent)
            true
        } catch (e: Exception) {
            false
        }
    }
}
