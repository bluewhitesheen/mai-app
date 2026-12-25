package dev.yajusenpai.maiapp

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : FlutterActivity() {
    private var shareChannel: ShareChannel? = null
    private var imageExportChannel: ImageExportChannel? = null
    private var screenChannel: ScreenChannel? = null
    private var locationChannel: LocationChannel? = null
    private var networkChannel: NetworkChannel? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        shareChannel = ShareChannel(this, messenger)
        imageExportChannel = ImageExportChannel(this, messenger)
        screenChannel = ScreenChannel(this, messenger)
        locationChannel = LocationChannel(this, messenger)
        networkChannel = NetworkChannel(this, messenger)
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        locationChannel?.onPermissionsResult(requestCode)
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        shareChannel?.close()
        shareChannel = null
        imageExportChannel?.close()
        imageExportChannel = null
        screenChannel?.close()
        screenChannel = null
        locationChannel?.close()
        locationChannel = null
        networkChannel?.close()
        networkChannel = null
        super.cleanUpFlutterEngine(flutterEngine)
    }
}
