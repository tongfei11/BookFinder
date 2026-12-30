package com.tongfei11.bookfinder

import android.content.Intent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : FlutterActivity() {
    private val channels by lazy { PlatformChannels(this) { this } }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        channels.register(flutterEngine)
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        channels.onActivityResult(requestCode, resultCode, data)
    }

    override fun onStop() {
        channels.transfer.close()
        super.onStop()
    }

    override fun onDestroy() {
        channels.cancelPicker()
        super.onDestroy()
    }
}
