package com.safespend.safe_spend

import android.app.Activity
import android.app.DownloadManager
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.core.content.FileProvider
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.io.File

class UpdateFileProvider : FileProvider()

/** GitHub build: downloads a new APK with Android's own downloader and opens the installer. */
object Updater {
    private const val FILE = "KaasuWise.apk"

    fun register(activity: Activity, messenger: BinaryMessenger) {
        val app = activity.applicationContext
        MethodChannel(messenger, "kaasuwise/updater").setMethodCallHandler { call, result ->
            try {
                when (call.method) {
                    "version" -> result.success(info(app).versionName)
                    "download" -> result.success(
                        download(app, call.argument<String>("url")!!, call.argument<String>("title")!!)
                    )
                    "status" -> result.success(status(app, (call.arguments as Number).toLong()))
                    "clear" -> {
                        clear(app, (call.arguments as Number).toLong())
                        result.success(null)
                    }
                    "install" -> result.success(install(activity))
                    else -> result.notImplemented()
                }
            } catch (e: Exception) {
                result.error("updater", e.message, null)
            }
        }
    }

    private fun info(c: Context) = c.packageManager.getPackageInfo(c.packageName, 0)

    private fun manager(c: Context) = c.getSystemService(Context.DOWNLOAD_SERVICE) as DownloadManager

    private fun file(c: Context) = File(c.getExternalFilesDir("updates"), FILE)

    private fun download(c: Context, url: String, title: String): Long {
        file(c).delete()
        return manager(c).enqueue(
            DownloadManager.Request(Uri.parse(url))
                .setTitle(title)
                .setMimeType("application/vnd.android.package-archive")
                .setNotificationVisibility(DownloadManager.Request.VISIBILITY_VISIBLE_NOTIFY_COMPLETED)
                .setDestinationInExternalFilesDir(c, "updates", FILE)
        )
    }

    private fun status(c: Context, id: Long): Map<String, Any> {
        manager(c).query(DownloadManager.Query().setFilterById(id))?.use {
            if (it.moveToFirst()) {
                fun long(name: String) = it.getLong(it.getColumnIndexOrThrow(name))
                val state = when (long(DownloadManager.COLUMN_STATUS).toInt()) {
                    DownloadManager.STATUS_SUCCESSFUL -> if (file(c).exists()) "done" else "gone"
                    DownloadManager.STATUS_FAILED -> "failed"
                    DownloadManager.STATUS_PAUSED -> "paused"
                    else -> "running"
                }
                return mapOf(
                    "state" to state,
                    "done" to long(DownloadManager.COLUMN_BYTES_DOWNLOADED_SO_FAR),
                    "total" to long(DownloadManager.COLUMN_TOTAL_SIZE_BYTES),
                )
            }
        }
        return mapOf("state" to "gone", "done" to 0L, "total" to 0L)
    }

    /** Stops the download if it is running, and deletes its file. */
    private fun clear(c: Context, id: Long) {
        manager(c).remove(id)
        file(c).delete()
    }

    private fun install(a: Activity): String {
        val apk = file(a)
        // Android itself refuses an update signed with another key; this catches
        // a broken, older or wrong file early, with a clearer message.
        val found = a.packageManager.getPackageArchiveInfo(apk.path, 0)
        if (found == null || found.packageName != a.packageName || code(found) <= code(info(a))) return "bad"

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O && !a.packageManager.canRequestPackageInstalls()) {
            a.startActivity(
                Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES, Uri.parse("package:${a.packageName}"))
            )
            return "permission"
        }
        a.startActivity(
            Intent(Intent.ACTION_VIEW)
                .setDataAndType(
                    FileProvider.getUriForFile(a, "${a.packageName}.updates", apk),
                    "application/vnd.android.package-archive",
                )
                .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        )
        return "opened"
    }

    @Suppress("DEPRECATION")
    private fun code(p: android.content.pm.PackageInfo): Long =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) p.longVersionCode else p.versionCode.toLong()
}
