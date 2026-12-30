package com.example.mix_juice

import android.app.Activity
import android.content.Intent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val documentRequest = 4071
    private var pending: MethodChannel.Result? = null
    private var contents: ByteArray? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "mixjuice/documents")
            .setMethodCallHandler { call, result ->
                if (pending != null) {
                    result.error("busy", "Picker active", null)
                    return@setMethodCallHandler
                }
                val intent = when (call.method) {
                    "read" -> Intent(Intent.ACTION_OPEN_DOCUMENT).apply { type = "*/*" }
                    "save" -> Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
                        val name = call.argument<String>("name")!!
                        type = when (name.substringAfterLast('.')) {
                            "json" -> "application/json"
                            "cs" -> "text/x-csharp"
                            "html" -> "text/html"
                            "js" -> "text/javascript"
                            else -> "text/markdown"
                        }
                        putExtra(Intent.EXTRA_TITLE, name)
                        contents = call.argument<ByteArray>("bytes")
                    }
                    else -> { result.notImplemented(); return@setMethodCallHandler }
                }
                pending = result
                try {
                    startActivityForResult(intent.addCategory(Intent.CATEGORY_OPENABLE), documentRequest)
                } catch (error: Exception) {
                    pending = null
                    contents = null
                    result.error("picker", error.message, null)
                }
            }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode != documentRequest) {
            super.onActivityResult(requestCode, resultCode, data)
            return
        }
        val result = pending ?: return
        val bytes = contents
        pending = null
        contents = null
        val uri = data?.data
        if (resultCode != Activity.RESULT_OK) {
            result.success(null)
            return
        }
        if (uri == null) {
            result.error("uri", "Missing document", null)
            return
        }
        Thread {
            try {
                val value: Any = if (bytes == null) {
                    checkNotNull(contentResolver.openInputStream(uri)).use { it.readBytes() }
                } else {
                    checkNotNull(contentResolver.openOutputStream(uri, "wt")).use {
                        it.write(bytes)
                        it.flush()
                    }
                    true
                }
                runOnUiThread { result.success(value) }
            } catch (error: Exception) {
                runOnUiThread { result.error("io", error.message, null) }
            }
        }.start()
    }
}
