package shop.plazapro.plaza

import android.app.NotificationChannel
import android.app.NotificationManager
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.core.content.FileProvider
import androidx.core.content.pm.PackageInfoCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

/** Hands out downloaded updates only. A class of its own, so it can't clash with a plugin's provider. */
class UpdateFiles : FileProvider()

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // The server sends alerts to this channel. Without it Android files them under "Miscellaneous", with no pop-up.
        if (Build.VERSION.SDK_INT >= 26) {
            getSystemService(NotificationManager::class.java).createNotificationChannel(
                NotificationChannel("plaza_default", "Messages and alerts", NotificationManager.IMPORTANCE_HIGH),
            )
        }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "plaza/update").setMethodCallHandler { call, result ->
            when (call.method) {
                "info" -> result.success(
                    mapOf(
                        "package" to packageName,
                        "name" to packageManager.getPackageInfo(packageName, 0).versionName,
                        "code" to PackageInfoCompat.getLongVersionCode(packageManager.getPackageInfo(packageName, 0)),
                        "abis" to Build.SUPPORTED_ABIS.toList(),
                        "folder" to File(cacheDir, "updates").path,
                    ),
                )
                "alertSettings" -> {
                    startActivity(
                        if (Build.VERSION.SDK_INT >= 26) {
                            Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
                        } else {
                            Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.fromParts("package", packageName, null))
                        },
                    )
                    result.success(null)
                }
                // Android shows its own question, and refuses a file signed by anyone but us.
                "install" -> try {
                    val uri = FileProvider.getUriForFile(this, "$packageName.updates", File(call.arguments as String))
                    startActivity(
                        Intent(Intent.ACTION_VIEW)
                            .setDataAndType(uri, "application/vnd.android.package-archive")
                            .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_ACTIVITY_NEW_TASK),
                    )
                    result.success(null)
                } catch (e: Exception) {
                    result.error("install", e.message, null)
                }
                else -> result.notImplemented()
            }
        }
    }
}
