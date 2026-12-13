package vn.tinker.toan_lop_5

import android.content.ComponentName
import android.content.Context
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.SystemClock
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
        // Khóa cứng khi làm bài (cơ chế Usage Access + Overlay, bỏ
        // Trợ năng vì app ngân hàng chặn): vào bài thì giữ màn hình
        // sáng + chạy foreground service gác cổng; enter trả về đã
        // đủ 2 quyền (vẽ trên ứng dụng khác + truy cập dữ liệu sử
        // dụng) hay chưa để app nhắc phụ huynh cấp trong Góc phụ
        // huynh. Không dùng ghim màn hình: bé bỏ ghim được.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "vn.tinker.toan_lop_5/focus_lock")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "enter" -> {
                        window.addFlags(
                            WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON
                        )
                        FocusLockState.active = true
                        try {
                            val intent = Intent(
                                this, FocusLockService::class.java)
                            if (Build.VERSION.SDK_INT >=
                                Build.VERSION_CODES.O
                            ) {
                                startForegroundService(intent)
                            } else {
                                startService(intent)
                            }
                        } catch (_: Exception) {
                            // Service không chạy được thì khóa mềm
                            // Back/PIN vẫn còn, app không crash.
                        }
                        result.success(isLockReady())
                    }
                    "exit" -> {
                        window.clearFlags(
                            WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON
                        )
                        FocusLockState.active = false
                        FocusLockState.hideOverlayRequest?.invoke()
                        try {
                            stopService(
                                Intent(this, FocusLockService::class.java))
                        } catch (_: Exception) {
                            // Service tự dừng ở vòng quét khi active tắt.
                        }
                        result.success(null)
                    }
                    // Chẩn đoán cho Góc phụ huynh: trạng thái từng
                    // quyền + app tiền cảnh cuối + số lần hiện màn che.
                    "lockStatus" -> result.success(
                        mapOf(
                            "overlayPermission" to
                                Settings.canDrawOverlays(this),
                            "usageAccess" to hasUsageAccess(),
                            "active" to FocusLockState.active,
                            "serviceRunning" to
                                FocusLockState.serviceRunning,
                            "lastForegroundPkg" to
                                FocusLockState.lastForegroundPkg,
                            "overlayShown" to FocusLockState.overlayShown,
                            "overlayCount" to FocusLockState.overlayCount,
                            "overlayHideCount" to
                                FocusLockState.overlayHideCount,
                            "lastOverlayHiddenAtMs" to
                                FocusLockState.lastOverlayHiddenAtMs,
                            "pullBackCount" to FocusLockState.pullBackCount
                        )
                    )
                    "openOverlaySettings" -> {
                        try {
                            startActivity(
                                Intent(
                                    Settings.ACTION_MANAGE_OVERLAY_PERMISSION,
                                    Uri.parse("package:$packageName")
                                )
                            )
                        } catch (_: Exception) {
                            // Không mở được Cài đặt thì bỏ qua.
                        }
                        result.success(null)
                    }
                    "openUsageAccessSettings" -> {
                        try {
                            startActivity(
                                Intent(Settings.ACTION_USAGE_ACCESS_SETTINGS)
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

    // App Toán tiền cảnh thật: báo cho gác cổng gỡ màn che ngay và
    // ân hạn ngắn, không để UsageStats cũ (còn báo gói lạ) làm màn
    // che hiện lại đè lên chính app Toán (lỗi anh gặp tối 13/12).
    override fun onResume() {
        super.onResume()
        FocusLockState.ownAppForeground = true
        FocusLockState.ownForegroundAtMs = SystemClock.elapsedRealtime()
        val grace = SystemClock.elapsedRealtime() + 1_500L
        if (grace > FocusLockState.graceUntilMs) {
            FocusLockState.graceUntilMs = grace
        }
        FocusLockState.hideOverlayRequest?.invoke()
    }

    override fun onPause() {
        FocusLockState.ownAppForeground = false
        super.onPause()
    }

    private fun isLockReady(): Boolean =
        Settings.canDrawOverlays(this) && hasUsageAccess()

    private fun hasUsageAccess(): Boolean = hasUsageAccess(this)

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
