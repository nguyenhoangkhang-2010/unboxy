package com.unboxy.app

import android.Manifest
import android.app.Activity
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.provider.DocumentsContract
import android.provider.OpenableColumns
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.IOException
import kotlin.concurrent.thread

/**
 * Hai việc cần tới Android: chép thư mục đã giải nén ra nơi người dùng chọn
 * (Storage Access Framework), và nhận file nén được mở từ app khác.
 */
class MainActivity : FlutterActivity() {
    private var pendingResult: MethodChannel.Result? = null
    private var pendingSource: File? = null

    private var channel: MethodChannel? = null
    private var visible = false
    private var incomingUris = emptyList<Uri>()
    private val incomingDir get() = File(cacheDir, "incoming")

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // Tiến trình có thể bị Android tắt khi nằm nền, để lại bản sao tạm.
        if (savedInstanceState == null || !cleanedThisProcess) {
            incomingDir.deleteRecursively()
            cleanedThisProcess = true
        }
        // Khi Activity được dựng lại, intent cũ đã xử lý rồi.
        if (savedInstanceState == null) receive(intent)
    }

    override fun onStart() {
        super.onStart()
        visible = true
        ExtractionService.clearResult(this)
    }

    override fun onStop() {
        visible = false
        super.onStop()
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        receive(intent)
    }

    private fun receive(intent: Intent) {
        // Mở lại từ danh sách app gần đây sẽ gửi lại intent cũ.
        if (intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY != 0) return
        val uris = when (intent.action) {
            Intent.ACTION_VIEW -> listOf(intent.data)
            Intent.ACTION_SEND -> listOf(stream(intent))
            Intent.ACTION_SEND_MULTIPLE -> streams(intent)
            else -> return
        }.filterNotNull().filter { it.scheme == "content" }
        if (uris.isEmpty()) return
        incomingUris = uris
        channel?.invokeMethod("incomingReady", null)
    }

    @Suppress("DEPRECATION")
    private fun stream(intent: Intent): Uri? =
        intent.getParcelableExtra(Intent.EXTRA_STREAM)

    @Suppress("DEPRECATION")
    private fun streams(intent: Intent): List<Uri?> =
        intent.getParcelableArrayListExtra<Uri>(Intent.EXTRA_STREAM) ?: emptyList<Uri>()

    /** Chép các file đang chờ vào vùng tạm. Trả về null nếu không có gì. */
    private fun takeIncoming(result: MethodChannel.Result) {
        val uris = incomingUris
        incomingUris = emptyList()
        if (uris.isEmpty()) {
            result.success(null)
            return
        }
        val dir = File(incomingDir, System.nanoTime().toString())
        thread {
            val outcome = runCatching {
                uris.mapIndexed { index, uri ->
                    // Mỗi file một thư mục, để file trùng tên không đè nhau.
                    val target = File(File(dir, "$index").apply { mkdirs() }, displayName(uri))
                    val input = contentResolver.openInputStream(uri)
                        ?: throw IOException(uri.toString())
                    input.use { source -> target.outputStream().use { source.copyTo(it) } }
                    target.path
                }
            }
            runOnUiThread {
                outcome.fold(
                    { result.success(mapOf("dir" to dir.path, "paths" to it)) },
                    {
                        dir.deleteRecursively()
                        result.error("open_failed", it.message, null)
                    },
                )
            }
        }
    }

    /** Tên do app khác cung cấp, nên chỉ giữ phần tên, bỏ mọi đường dẫn. */
    private fun displayName(uri: Uri): String {
        val name = runCatching {
            contentResolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)
                ?.use { if (it.moveToFirst()) it.getString(0) else null }
        }.getOrNull() ?: uri.lastPathSegment.orEmpty()
        return File(name).name.takeUnless { it.isBlank() || it == "." || it == ".." }
            ?: "file_nen"
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "unboxy/storage")
        channel?.setMethodCallHandler { call, result ->
            when (call.method) {
                "takeIncoming" -> takeIncoming(result)
                "exportFolder" -> exportFolder(File(call.arguments as String), result)
                "extractionStarted" -> {
                    // Android có thể từ chối khi app vừa bị đẩy xuống nền. Giải
                    // nén vẫn chạy, chỉ là không được bảo vệ.
                    runCatching { ExtractionService.start(this, call.arguments as String) }
                    result.success(null)
                }
                "extractionProgress" -> {
                    ExtractionService.update(this, call.arguments as Int)
                    result.success(null)
                }
                "extractionEnded" -> {
                    val title = call.argument<String>("title")
                    val text = call.argument<String>("text")
                    if (!visible && title != null && text != null) {
                        ExtractionService.showResult(this, title, text)
                    }
                    runCatching { ExtractionService.stop(this) }
                    result.success(null)
                }
                "askNotifications" -> {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                        requestPermissions(
                            arrayOf(Manifest.permission.POST_NOTIFICATIONS),
                            ASK_NOTIFICATIONS,
                        )
                    }
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    override fun onDestroy() {
        // Isolate giải nén chết theo Flutter engine, nên thông báo cũng phải tắt.
        runCatching { ExtractionService.stop(this) }
        super.onDestroy()
    }

    private fun exportFolder(source: File, result: MethodChannel.Result) {
        if (pendingResult != null) {
            result.error("busy", null, null)
            return
        }
        pendingResult = result
        pendingSource = source
        @Suppress("DEPRECATION")
        startActivityForResult(Intent(Intent.ACTION_OPEN_DOCUMENT_TREE), PICK_TREE)
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode != PICK_TREE) {
            @Suppress("DEPRECATION")
            super.onActivityResult(requestCode, resultCode, data)
            return
        }
        val result = pendingResult ?: return
        val source = pendingSource
        val tree = data?.data
        if (resultCode != Activity.RESULT_OK || tree == null || source == null) {
            pendingResult = null
            result.success(false)
            return
        }
        thread {
            val error = try {
                val root = DocumentsContract.buildDocumentUriUsingTree(
                    tree,
                    DocumentsContract.getTreeDocumentId(tree),
                )
                copy(source, root)
                null
            } catch (e: Exception) {
                e
            }
            runOnUiThread {
                pendingResult = null
                if (error == null) {
                    result.success(true)
                } else {
                    result.error("export_failed", error.message, null)
                }
            }
        }
    }

    private fun copy(source: File, parent: Uri) {
        val type = if (source.isDirectory) {
            DocumentsContract.Document.MIME_TYPE_DIR
        } else {
            "application/octet-stream"
        }
        val target = DocumentsContract.createDocument(contentResolver, parent, type, source.name)
            ?: throw IOException(source.name)
        if (source.isDirectory) {
            source.listFiles()?.forEach { copy(it, target) }
        } else {
            val output = contentResolver.openOutputStream(target)
                ?: throw IOException(source.name)
            output.use { out -> source.inputStream().use { it.copyTo(out) } }
        }
    }

    private companion object {
        const val PICK_TREE = 7301
        const val ASK_NOTIFICATIONS = 7302
        var cleanedThisProcess = false
    }
}
