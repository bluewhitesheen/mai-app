package dev.yajusenpai.maiapp

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : FlutterActivity() {
    private var shareChannel: ShareChannel? = null
    private var imageExportChannel: ImageExportChannel? = null
    private var screenChannel: ScreenChannel? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        shareChannel = ShareChannel(this, messenger)
        imageExportChannel = ImageExportChannel(this, messenger)
        screenChannel = ScreenChannel(this, messenger)
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        shareChannel?.close()
        shareChannel = null
        imageExportChannel?.close()
        imageExportChannel = null
        screenChannel?.close()
        screenChannel = null
        super.cleanUpFlutterEngine(flutterEngine)
    }
}
