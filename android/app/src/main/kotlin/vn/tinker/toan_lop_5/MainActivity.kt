package vn.tinker.toan_lop_5

import android.content.Context
import android.os.Build
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // Rung native: HapticFeedback của Flutter bị cài đặt "rung chạm"
        // của máy chi phối nên nhiều máy không rung. Gọi Vibrator trực
        // tiếp với biên độ rõ ràng (cần quyền VIBRATE trong manifest).
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "vn.tinker.toan_lop_5/haptics")
            .setMethodCallHandler { call, result ->
                if (call.method == "vibrate") {
                    val durationMs = (call.argument<Int>("durationMs") ?: 25).toLong()
                    val amplitude = call.argument<Int>("amplitude") ?: 130
                    vibrate(durationMs, amplitude)
                    result.success(null)
                } else {
                    result.notImplemented()
                }
            }
    }

    private fun vibrate(durationMs: Long, amplitude: Int) {
        try {
            val vibrator: Vibrator? = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                (getSystemService(Context.VIBRATOR_MANAGER_SERVICE) as? VibratorManager)?.defaultVibrator
            } else {
                @Suppress("DEPRECATION")
                getSystemService(Context.VIBRATOR_SERVICE) as? Vibrator
            }
            if (vibrator == null || !vibrator.hasVibrator()) return
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                vibrator.vibrate(
                    VibrationEffect.createOneShot(durationMs, amplitude.coerceIn(1, 255))
                )
            } else {
                @Suppress("DEPRECATION")
                vibrator.vibrate(durationMs)
            }
        } catch (_: Exception) {
            // Rung lỗi thì bỏ qua, không làm crash app.
        }
    }
}
