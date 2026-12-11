package com.harshit.mediconnect

import android.content.ActivityNotFoundException
import android.content.Intent
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

/**
 * MediConnect: sends a PDF straight into one patient's WhatsApp chat.
 *
 * Flutter calls "sendFile" on the "mediconnect/whatsapp" channel with the PDF
 * bytes, a file name, the patient's number (e.g. 919876543210) and a message.
 * The file is saved in the app's cache and shared through FileProvider, so no
 * storage permission is needed.
 */
class MainActivity : FlutterActivity() {

    private val channelName = "mediconnect/whatsapp"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                if (call.method != "sendFile") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                try {
                    val bytes = call.argument<ByteArray>("bytes")
                    val fileName = call.argument<String>("fileName") ?: "MediConnect.pdf"
                    val phone = call.argument<String>("phone") ?: ""
                    val message = call.argument<String>("message") ?: ""
                    val mimeType = call.argument<String>("mimeType") ?: "application/pdf"

                    if (bytes == null || phone.isEmpty()) {
                        result.success(false)
                        return@setMethodCallHandler
                    }

                    // 1. Save to cache/shared/<fileName>
                    val dir = File(cacheDir, "shared").apply { mkdirs() }
                    val file = File(dir, fileName.replace(Regex("[^A-Za-z0-9._-]"), "_"))
                    file.writeBytes(bytes)

                    val uri = FileProvider.getUriForFile(
                        this, "$packageName.mediconnect.fileprovider", file
                    )

                    // 2. Open WhatsApp on that number with file + message.
                    //    Tries normal WhatsApp first, then WhatsApp Business.
                    var opened = false
                    for (pkg in listOf("com.whatsapp", "com.whatsapp.w4b")) {
                        val intent = Intent(Intent.ACTION_SEND).apply {
                            type = mimeType
                            setPackage(pkg)
                            putExtra(Intent.EXTRA_STREAM, uri)
                            putExtra(Intent.EXTRA_TEXT, message)
                            putExtra("jid", "$phone@s.whatsapp.net")
                            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                        }
                        try {
                            startActivity(intent)
                            opened = true
                            break
                        } catch (e: ActivityNotFoundException) {
                            // not installed, try the next one
                        }
                    }
                    result.success(opened)
                } catch (e: Exception) {
                    result.error("SEND_FAILED", e.message, null)
                }
            }
    }
}
