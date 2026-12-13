package vn.tinker.toan_lop_5

import android.content.ComponentName
import android.content.Context
import android.content.pm.PackageManager
import android.os.Build
import android.content.Intent
import android.provider.Settings
import android.view.WindowManager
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
        // Đổi icon app theo event (1.27.13): bật bí danh launcher
        // mang icon Noel thì icon thường tắt, và ngược lại. Chỉ
        // đổi khi trạng thái khác lần trước để tránh gọi thừa.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "vn.tinker.toan_lop_5/app_icon")
            .setMethodCallHandler { call, result ->
                if (call.method == "setEventIcon") {
                    val eventActive = call.argument<Boolean>("eventActive") ?: false
                    setEventIcon(eventActive)
                    result.success(null)
                } else {
                    result.notImplemented()
                }
            }
        // Khóa cứng khi làm bài (13/12/2026): giữ màn hình sáng +
        // bật cờ gác cổng cho FocusGuardService (Trợ năng). Không
        // dùng ghim màn hình nữa: bé bỏ ghim được và mỗi lượt phải
        // bấm xác nhận. enter trả về dịch vụ gác cổng đã được phụ
        // huynh bật trong Cài đặt hay chưa.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "vn.tinker.toan_lop_5/focus_lock")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "enter" -> {
                        window.addFlags(
                            WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON
                        )
                        FocusGuardState.active = true
                        result.success(isFocusGuardEnabled())
                    }
                    "exit" -> {
                        window.clearFlags(
                            WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON
                        )
                        FocusGuardState.active = false
                        result.success(null)
                    }
                    "isGuardEnabled" -> result.success(isFocusGuardEnabled())
                    "openAccessibilitySettings" -> {
                        try {
                            startActivity(
                                Intent(Settings.ACTION_ACCESSIBILITY_SETTINGS)
                            )
                        } catch (_: Exception) {
                            // Không mở được Cài đặt thì bỏ qua.
                        }
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun isFocusGuardEnabled(): Boolean {
        return try {
            val enabled = Settings.Secure.getString(
                contentResolver,
                Settings.Secure.ENABLED_ACCESSIBILITY_SERVICES
            ) ?: return false
            val mine = ComponentName(this, FocusGuardService::class.java)
            enabled.split(':').any { entry ->
                ComponentName.unflattenFromString(entry) == mine
            }
        } catch (_: Exception) {
            false
        }
    }

    private var lastEventIcon: Boolean? = null

    private fun setEventIcon(eventActive: Boolean) {
        if (lastEventIcon == eventActive) return
        lastEventIcon = eventActive
        try {
            val pm = packageManager
            val main = ComponentName(this, MainActivity::class.java)
            val noel = ComponentName(this, "$packageName.MainActivityNoel")
            val mainState = if (eventActive)
                PackageManager.COMPONENT_ENABLED_STATE_DISABLED
            else
                PackageManager.COMPONENT_ENABLED_STATE_ENABLED
            val noelState = if (eventActive)
                PackageManager.COMPONENT_ENABLED_STATE_ENABLED
            else
                PackageManager.COMPONENT_ENABLED_STATE_DISABLED
            pm.setComponentEnabledSetting(
                main, mainState, PackageManager.DONT_KILL_APP)
            pm.setComponentEnabledSetting(
                noel, noelState, PackageManager.DONT_KILL_APP)
        } catch (_: Exception) {
            // Đổi icon lỗi thì giữ icon hiện tại, không crash app.
            lastEventIcon = null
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
