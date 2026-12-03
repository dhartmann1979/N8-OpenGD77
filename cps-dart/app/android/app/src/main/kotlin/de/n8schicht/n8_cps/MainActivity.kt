package de.n8schicht.n8_cps

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var usb: UsbBridge? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val bridge = UsbBridge(this)
        usb = bridge
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "de.n8schicht.cps/usb")
            .setMethodCallHandler(bridge)
    }

    override fun onDestroy() {
        usb?.closeAll()
        super.onDestroy()
    }
}
