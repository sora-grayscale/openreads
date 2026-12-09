package software.mdev.bookstracker

import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.util.concurrent.Executors

class MainActivity : FlutterActivity() {
    // a reading card opened or shared with the app, until Dart takes it
    private var pendingCard: Uri? = null

    // a file shared with the app that it doesn't read, to tell why
    private var pendingRefused = false
    private var channel: MethodChannel? = null

    // one read stuck on a slow provider doesn't hold up the next
    private val reader = Executors.newCachedThreadPool()

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // not again when the app is opened from the recent apps
        val fromHistory =
            intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY != 0
        if (savedInstanceState == null && !fromHistory) setPending(intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        if (setPending(intent)) channel?.invokeMethod("cardAvailable", null)
    }

    override fun onDestroy() {
        reader.shutdown()
        super.onDestroy()
    }

    // false for an intent without a file, e.g. from the launcher
    private fun setPending(intent: Intent?): Boolean {
        val uri = sharedUri(intent) ?: return false
        if (isReadable(uri)) {
            pendingCard = uri
            pendingRefused = false
        } else {
            pendingCard = null
            pendingRefused = true
        }
        return true
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        channel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "openreads_ja/cards",
        ).apply {
            setMethodCallHandler { call, result ->
                when (call.method) {
                    "takeCard" -> {
                        val uri = pendingCard
                        val refused = pendingRefused
                        pendingCard = null
                        pendingRefused = false
                        when {
                            uri != null -> read(uri, result)
                            refused -> result.error("not_readable", null, null)
                            else -> result.success(null)
                        }
                    }
                    "readUri" -> {
                        val text = call.argument<String>("uri")
                        if (text == null) result.success(null)
                        else read(Uri.parse(text), result)
                    }
                    else -> result.notImplemented()
                }
            }
        }
    }

    private fun sharedUri(intent: Intent?): Uri? =
        when (intent?.action) {
            Intent.ACTION_VIEW -> intent.data
            Intent.ACTION_SEND ->
                // the typed one has a bug on API 33
                if (Build.VERSION.SDK_INT >= 34) {
                    intent.getParcelableExtra(Intent.EXTRA_STREAM, Uri::class.java)
                } else {
                    @Suppress("DEPRECATION")
                    intent.getParcelableExtra(Intent.EXTRA_STREAM)
                }
            else -> null
        }

    // the activity is exported, so it doesn't read files of this app for
    // other apps. "0@authority" is the same provider for another user.
    private fun isReadable(uri: Uri): Boolean {
        if (uri.scheme != "content") return false
        val authority = uri.authority?.substringAfterLast('@') ?: return false
        val provider = packageManager.resolveContentProvider(authority, 0)
        return provider?.packageName != packageName
    }

    // cards are small, a big file is not read
    private fun read(uri: Uri, result: MethodChannel.Result) {
        if (!isReadable(uri)) {
            result.error("not_readable", null, null)
            return
        }
        reader.execute {
            try {
                val bytes = contentResolver.openInputStream(uri)?.use { input ->
                    val out = ByteArrayOutputStream()
                    val buffer = ByteArray(64 * 1024)
                    while (true) {
                        val count = input.read(buffer)
                        if (count < 0) break
                        out.write(buffer, 0, count)
                        if (out.size() > MAX_CARD_BYTES) throw TooBigException()
                    }
                    out.toByteArray()
                }
                runOnUiThread {
                    if (bytes == null) result.error("not_readable", null, null)
                    else result.success(bytes)
                }
            } catch (e: TooBigException) {
                runOnUiThread { result.error("too_big", null, null) }
            } catch (e: Exception) {
                runOnUiThread { result.error("not_readable", e.message, null) }
            }
        }
    }

    private class TooBigException : Exception()

    companion object {
        // maxSealedBytes in lib/core/helpers/sealed_card.dart
        const val MAX_CARD_BYTES = 8 * 1024 * 1024
    }
}
