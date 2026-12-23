package shop.plazapro.plaza

import android.content.Intent
import android.os.Build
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
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "plaza/update").setMethodCallHandler { call, result ->
            when (call.method) {
                "info" -> result.success(
                    mapOf(
                        "package" to packageName,
                        "code" to PackageInfoCompat.getLongVersionCode(packageManager.getPackageInfo(packageName, 0)),
                        "abis" to Build.SUPPORTED_ABIS.toList(),
                        "folder" to File(cacheDir, "updates").path,
                    ),
                )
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
