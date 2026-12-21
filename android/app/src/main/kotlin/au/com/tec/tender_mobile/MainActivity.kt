package au.com.tec.tender_mobile

import android.content.ActivityNotFoundException
import android.content.ClipData
import android.content.Intent
import android.net.Uri
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.UUID
import java.util.concurrent.Executors

class MainActivity : FlutterActivity() {
    private val writer = Executors.newSingleThreadExecutor()
    private val shares get() = File(cacheDir, "tender-share")

    private fun prune() {
        val cutoff = System.currentTimeMillis() - 3600000L
        shares.listFiles()?.filter { it.lastModified() < cutoff }?.forEach { it.delete() }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        writer.execute { prune() }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "au.com.tec.tender_mobile/png")
            .setMethodCallHandler { call, result ->
                if (call.method != "share") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                val pages = call.arguments as? List<*>
                if (pages.isNullOrEmpty() || pages.any { it !is ByteArray }) {
                    result.error("invalid", "No images available", null)
                    return@setMethodCallHandler
                }
                writer.execute {
                    try {
                        shares.mkdirs()
                        prune()
                        val batch = UUID.randomUUID().toString()
                        val uris = ArrayList<Uri>()
                        pages.forEachIndexed { i, bytes ->
                            val file = File(shares, "Tender-${batch}-${i+1}.png")
                            file.writeBytes(bytes as ByteArray)
                            uris.add(FileProvider.getUriForFile(this, "$packageName.tenders", file))
                        }
                        runOnUiThread {
                            try {
                                launchShare(uris)
                                result.success(null)
                            } catch (_: Exception) {
                                result.error("share", "No sharing app available", null)
                            }
                        }
                    } catch (_: Exception) {
                        runOnUiThread { result.error("write", "Could not prepare images", null) }
                    }
                }
            }
    }

    private fun launchShare(uris: ArrayList<Uri>) {
        val send = Intent(if (uris.size == 1) Intent.ACTION_SEND else Intent.ACTION_SEND_MULTIPLE)
        send.type = "image/png"
        if (uris.size == 1) send.putExtra(Intent.EXTRA_STREAM, uris.first())
        else send.putParcelableArrayListExtra(Intent.EXTRA_STREAM, uris)
        val clips = ClipData.newUri(contentResolver, "Tender Mate", uris.first())
        uris.drop(1).forEach { clips.addItem(ClipData.Item(it)) }
        send.clipData = clips
        send.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        for (target in listOf("com.whatsapp", "com.whatsapp.w4b")) {
            try {
                startActivity(Intent(send).setPackage(target))
                return
            } catch (_: ActivityNotFoundException) {
                continue
            }
        }
        startActivity(Intent.createChooser(send, "Share tender PNG"))
    }

    override fun onDestroy() {
        writer.shutdown()
        super.onDestroy()
    }
}
