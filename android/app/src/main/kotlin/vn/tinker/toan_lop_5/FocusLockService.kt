package vn.tinker.toan_lop_5

import android.app.ActivityManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.Service
import android.app.usage.UsageEvents
import android.app.usage.UsageStatsManager
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.graphics.Color
import android.graphics.PixelFormat
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.SystemClock
import android.provider.Settings
import android.util.Log
import android.view.Gravity
import android.view.View
import android.view.WindowManager
import android.widget.Button
import android.widget.LinearLayout
import android.widget.TextView
import android.widget.Toast

/// Trạng thái khóa cứng dùng chung giữa MainActivity (bật/tắt khi
/// vào/ra màn làm bài, đọc chẩn đoán cho Góc phụ huynh) và
/// FocusLockService (gác cổng).
object FocusLockState {
    @Volatile
    var active: Boolean = false

    /// Foreground service gác cổng đang chạy hay không.
    @Volatile
    var serviceRunning: Boolean = false

    /// Gói tiền cảnh gần nhất do vòng quét UsageStats nhận diện.
    @Volatile
    var lastForegroundPkg: String = ""

    /// Màn che toàn màn hình đang hiện hay không.
    @Volatile
    var overlayShown: Boolean = false

    /// Tổng số lần đã hiện màn che từ khi service chạy.
    @Volatile
    var overlayCount: Int = 0

    /// Tổng số lần thử kéo app về tự động.
    @Volatile
    var pullBackCount: Int = 0
}

/// Gác cổng khóa cứng khi bé đang làm bài (cơ chế mới anh chốt
/// 13/12/2026, bỏ Trợ năng vì app ngân hàng chặn máy có dịch vụ
/// Trợ năng): foreground service quét app tiền cảnh mỗi 500ms bằng
/// UsageStats; app lạ lên tiền cảnh (máy tính, màn hình chính, đa
/// nhiệm...) thì hiện màn che toàn màn hình TYPE_APPLICATION_OVERLAY
/// — lớp chặn chính, app lạ không dùng được — đồng thời thử kéo
/// app Toán về tự động (bị máy chặn cũng không sao, màn che đã che).
/// Bé bấm nút trên màn che (thao tác người dùng) là mở lại app Toán.
/// Hết bài/PIN đúng (active tắt) hoặc service dừng là màn che gỡ
/// ngay, không kẹt màn hình của phụ huynh. Cần phụ huynh cấp 2
/// quyền một lần: vẽ trên ứng dụng khác + truy cập dữ liệu sử dụng.
class FocusLockService : Service() {

    private val handler = Handler(Looper.getMainLooper())
    private var overlayView: View? = null
    private var lastPullBackAt: Long = 0
    private var lastToastAt: Long = 0

    private val poll = object : Runnable {
        override fun run() {
            try {
                if (!FocusLockState.active) {
                    // Fail-safe: hết bài/PIN đúng là gỡ màn che và
                    // dừng service, không kẹt màn hình phụ huynh.
                    hideOverlay()
                    stopSelf()
                    return
                }
                val foreground = detectForegroundPackage()
                if (foreground != null) {
                    FocusLockState.lastForegroundPkg = foreground
                }
                when {
                    foreground == null -> {
                        // Chưa nhận diện được (thiếu quyền Usage
                        // Access?): giữ nguyên trạng thái màn che.
                    }
                    foreground == packageName ||
                        isHardAllowedPackage(foreground) -> hideOverlay()
                    isSoftAllowedPackage(foreground) -> {
                        // Bàn phím/panel âm lượng: không tự nó là vi
                        // phạm; app phía sau đã được xét ở vòng quét
                        // trước/sau qua sự kiện tiền cảnh của nó.
                    }
                    else -> {
                        showOverlay()
                        pullBack(foreground)
                    }
                }
            } catch (e: Exception) {
                Log.e(TAG, "poll failed", e)
            }
            handler.postDelayed(this, POLL_MS)
        }
    }

    override fun onCreate() {
        super.onCreate()
        FocusLockState.serviceRunning = true
        startForegroundWithNotification()
        handler.removeCallbacks(poll)
        handler.post(poll)
        Log.d(TAG, "service created")
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        // Hệ thống giết rồi dựng lại: còn đang khóa thì chạy tiếp,
        // hết khóa thì vòng quét tự dừng service.
        return START_STICKY
    }

    override fun onDestroy() {
        hideOverlay()
        handler.removeCallbacks(poll)
        FocusLockState.serviceRunning = false
        Log.d(TAG, "service destroyed")
        super.onDestroy()
    }

    override fun onBind(intent: Intent?): IBinder? = null

    private fun startForegroundWithNotification() {
        val channelId = "focus_lock"
        val nm = getSystemService(NotificationManager::class.java)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            nm?.createNotificationChannel(
                NotificationChannel(
                    channelId,
                    "Khóa khi làm bài",
                    NotificationManager.IMPORTANCE_LOW
                )
            )
        }
        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(this, channelId)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(this)
        }
        val notification = builder
            .setContentTitle("Đang khóa khi làm bài")
            .setContentText("Đảo toán học đang giữ bé trong bài học 🦊")
            .setSmallIcon(R.mipmap.ic_launcher)
            .setOngoing(true)
            .build()
        try {
            if (Build.VERSION.SDK_INT >= 34) {
                startForeground(
                    NOTIFICATION_ID,
                    notification,
                    ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE
                )
            } else {
                startForeground(NOTIFICATION_ID, notification)
            }
        } catch (e: Exception) {
            Log.e(TAG, "startForeground failed", e)
        }
    }

    /// App tiền cảnh hiện tại qua UsageStats: sự kiện
    /// MOVE_TO_FOREGROUND gần nhất trong cửa sổ ngắn; không có sự
    /// kiện mới thì giữ gói đã biết, dự phòng queryUsageStats.
    /// Thiếu quyền Usage Access thì trả null (không đoán bừa).
    private fun detectForegroundPackage(): String? {
        val usm = getSystemService(Context.USAGE_STATS_SERVICE)
            as? UsageStatsManager ?: return null
        val now = System.currentTimeMillis()
        try {
            val events = usm.queryEvents(now - EVENT_WINDOW_MS, now)
            val event = UsageEvents.Event()
            var latestPkg: String? = null
            var latestTime = 0L
            while (events.hasNextEvent()) {
                events.getNextEvent(event)
                if (event.eventType == UsageEvents.Event.MOVE_TO_FOREGROUND &&
                    event.timeStamp >= latestTime
                ) {
                    latestTime = event.timeStamp
                    latestPkg = event.packageName
                }
            }
            if (latestPkg != null) return latestPkg
        } catch (e: Exception) {
            Log.w(TAG, "queryEvents failed", e)
        }
        if (FocusLockState.lastForegroundPkg.isNotEmpty()) {
            return FocusLockState.lastForegroundPkg
        }
        return try {
            val stats = usm.queryUsageStats(
                UsageStatsManager.INTERVAL_DAILY,
                now - EVENT_WINDOW_MS,
                now
            )
            stats?.maxByOrNull { it.lastTimeUsed }?.packageName
        } catch (e: Exception) {
            Log.w(TAG, "queryUsageStats failed", e)
            null
        }
    }

    /// Thử kéo app Toán về tự động (moveTaskToFront + startActivity).
    /// Máy có thể chặn startActivity từ nền — màn che mới là lớp
    /// chặn chính, kéo về được thì bé khỏi phải bấm nút.
    private fun pullBack(foreignPkg: String) {
        val now = SystemClock.elapsedRealtime()
        if (now - lastPullBackAt < PULL_THROTTLE_MS) return
        lastPullBackAt = now
        FocusLockState.pullBackCount++
        Log.d(TAG, "pullBack from=$foreignPkg " +
            "count=${FocusLockState.pullBackCount}")
        try {
            val am = getSystemService(Context.ACTIVITY_SERVICE)
                as? ActivityManager
            am?.appTasks?.firstOrNull()?.moveToFront()
        } catch (e: Exception) {
            Log.w(TAG, "moveTaskToFront failed", e)
        }
        try {
            val intent = Intent(this, MainActivity::class.java).apply {
                addFlags(
                    Intent.FLAG_ACTIVITY_NEW_TASK or
                        Intent.FLAG_ACTIVITY_CLEAR_TOP or
                        Intent.FLAG_ACTIVITY_SINGLE_TOP
                )
            }
            startActivity(intent)
        } catch (e: Exception) {
            Log.w(TAG, "startActivity failed", e)
        }
        if (now - lastToastAt > TOAST_THROTTLE_MS) {
            lastToastAt = now
            try {
                Toast.makeText(
                    this,
                    "Đang làm bài mà! Làm hết bài đã nhé 🦊",
                    Toast.LENGTH_SHORT
                ).show()
            } catch (_: Exception) {
                // Toast lỗi thì bỏ qua.
            }
        }
    }

    /// Màn che toàn màn hình TYPE_APPLICATION_OVERLAY: che kín app
    /// lạ, bé bấm nút (thao tác người dùng nên mở app được) để quay
    /// lại bài. Cần quyền "vẽ trên ứng dụng khác" do phụ huynh cấp.
    private fun showOverlay() {
        if (overlayView != null) return
        if (!Settings.canDrawOverlays(this)) {
            Log.w(TAG, "showOverlay: chua co quyen ve tren ung dung khac")
            return
        }
        try {
            val density = resources.displayMetrics.density
            fun dp(v: Int) = (v * density).toInt()
            val root = LinearLayout(this).apply {
                orientation = LinearLayout.VERTICAL
                gravity = Gravity.CENTER
                setBackgroundColor(Color.rgb(244, 251, 247))
                setPadding(dp(32), dp(32), dp(32), dp(32))
                isClickable = true // nuốt chạm, không lọt xuống app dưới
            }
            root.addView(TextView(this).apply {
                text = "🦊"
                textSize = 72f
                gravity = Gravity.CENTER
            })
            root.addView(TextView(this).apply {
                text = "Đang làm bài mà!"
                textSize = 30f
                setTextColor(Color.rgb(27, 94, 32))
                gravity = Gravity.CENTER
                setPadding(0, dp(16), 0, dp(8))
            })
            root.addView(TextView(this).apply {
                text = "Làm hết bài đã nhé, rồi mình chơi tiếp."
                textSize = 18f
                setTextColor(Color.rgb(55, 71, 79))
                gravity = Gravity.CENTER
                setPadding(0, 0, 0, dp(28))
            })
            root.addView(Button(this).apply {
                text = "Quay lại làm bài"
                textSize = 20f
                minHeight = dp(60)
                setOnClickListener {
                    Log.d(TAG, "overlay button tapped")
                    hideOverlay()
                    lastPullBackAt = 0
                    pullBack(FocusLockState.lastForegroundPkg)
                }
            })
            val params = WindowManager.LayoutParams(
                WindowManager.LayoutParams.MATCH_PARENT,
                WindowManager.LayoutParams.MATCH_PARENT,
                WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY,
                WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or
                    WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN,
                PixelFormat.TRANSLUCENT
            )
            params.gravity = Gravity.TOP or Gravity.START
            val wm = getSystemService(WINDOW_SERVICE) as WindowManager
            wm.addView(root, params)
            overlayView = root
            FocusLockState.overlayShown = true
            FocusLockState.overlayCount++
            Log.d(TAG, "overlay shown count=${FocusLockState.overlayCount}")
        } catch (e: Exception) {
            Log.e(TAG, "showOverlay failed", e)
            overlayView = null
            FocusLockState.overlayShown = false
        }
    }

    private fun hideOverlay() {
        val view = overlayView ?: return
        overlayView = null
        FocusLockState.overlayShown = false
        try {
            val wm = getSystemService(WINDOW_SERVICE) as WindowManager
            wm.removeView(view)
            Log.d(TAG, "overlay hidden")
        } catch (_: Exception) {
            // View đã bị hệ thống gỡ: bỏ qua.
        }
    }

    /// Được phép tuyệt đối: cuộc gọi đến/trình gọi điện, hộp thoại
    /// cấp quyền hệ thống. Không bao giờ che khi các app này ở
    /// tiền cảnh.
    private fun isHardAllowedPackage(pkg: String): Boolean {
        if (pkg.contains("incallui") || pkg.contains("telecom") ||
            pkg.contains("dialer")
        ) return true
        if (pkg.contains("permissioncontroller")) return true
        return false
    }

    /// Được phép mềm: bàn phím. Hiện bàn phím không tự nó là vi
    /// phạm (bé nhập đáp án trong app Toán cũng cần bàn phím).
    private fun isSoftAllowedPackage(pkg: String): Boolean {
        return pkg.contains("inputmethod") || pkg.contains("keyboard") ||
            pkg.contains("honeykey") || pkg.contains("swiftkey") ||
            pkg.contains("gboard")
    }

    companion object {
        private const val TAG = "FocusGuard"
        private const val POLL_MS = 500L
        private const val PULL_THROTTLE_MS = 1000L
        private const val TOAST_THROTTLE_MS = 3000L
        private const val EVENT_WINDOW_MS = 60_000L
        private const val NOTIFICATION_ID = 20261213
    }
}
