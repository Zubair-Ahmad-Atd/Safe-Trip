package pk.nigehban.app

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.os.BatteryManager
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

// Safar ke dauran: koi phone band karne ke liye power menu khole ya screen band kare,
// to Flutter ko khabar bhej di jati hai, taake wo saboot lena shuru kar de.
class MainActivity : FlutterActivity() {
    private var events: EventChannel.EventSink? = null
    private var receiver: BroadcastReceiver? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "nigehban/battery").setMethodCallHandler { call, result ->
            if (call.method == "level") {
                val bm = getSystemService(Context.BATTERY_SERVICE) as BatteryManager
                result.success(bm.getIntProperty(BatteryManager.BATTERY_PROPERTY_CAPACITY))
            } else result.notImplemented()
        }
        EventChannel(flutterEngine.dartExecutor.binaryMessenger, "nigehban/power")
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(args: Any?, sink: EventChannel.EventSink?) {
                    events = sink
                    receiver = object : BroadcastReceiver() {
                        override fun onReceive(c: Context?, i: Intent?) {
                            when (i?.action) {
                                Intent.ACTION_CLOSE_SYSTEM_DIALOGS -> {
                                    if (i.getStringExtra("reason") == "globalactions") events?.success("power_menu")
                                }
                                Intent.ACTION_SCREEN_OFF -> events?.success("screen_off")
                            }
                        }
                    }
                    val filter = IntentFilter().apply {
                        addAction(Intent.ACTION_CLOSE_SYSTEM_DIALOGS)
                        addAction(Intent.ACTION_SCREEN_OFF)
                    }
                    // Android 14+: flag zaroori hai. Ye sirf system ki khabrein sunta hai.
                    ContextCompat.registerReceiver(this@MainActivity, receiver, filter, ContextCompat.RECEIVER_EXPORTED)
                }
                override fun onCancel(args: Any?) {
                    receiver?.let { runCatching { unregisterReceiver(it) } }
                    receiver = null; events = null
                }
            })
    }
}
