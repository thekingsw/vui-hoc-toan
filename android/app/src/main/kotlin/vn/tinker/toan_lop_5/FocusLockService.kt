package vn.tinker.toan_lop_5

import android.app.ActivityManager
import android.app.AppOpsManager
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
import android.os.Process
import android.os.SystemClock
import android.provider.Settings
import android.util.Log
import android.view.Gravity
import android.view.MotionEvent
import android.view.View
import android.view.WindowManager
import android.widget.Button
import android.widget.LinearLayout
import android.widget.TextView
import android.widget.Toast

/// Trạng thái khóa cứng dùng chung giữa MainActivity (bật/tắt khi
/// vào/ra màn làm bài, báo app mình tiền cảnh, đọc chẩn đoán cho
/// Góc phụ huynh) và FocusLockService (gác cổng).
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

    /// Tổng số lần đã gỡ màn che.
    @Volatile
    var overlayHideCount: Int = 0

    /// Thời điểm gỡ màn che gần nhất (epoch ms, 0 = chưa gỡ lần nào).
    @Volatile
    var lastOverlayHiddenAtMs: Long = 0

    /// Tổng số lần thử kéo app về tự động.
    @Volatile
    var pullBackCount: Int = 0

    /// MainActivity đang resumed: app Toán tiền cảnh thật, tin cậy
    /// hơn UsageStats (vốn cập nhật chậm trên máy Samsung).
    @Volatile
    var ownAppForeground: Boolean = false

    /// Thời điểm (elapsedRealtime) MainActivity resume gần nhất.
    @Volatile
    var ownForegroundAtMs: Long = 0

    /// Thời điểm (elapsedRealtime) sự kiện gói lạ lên tiền cảnh
    /// gần nhất; so với ownForegroundAtMs để phân biệt sự kiện cũ.
    @Volatile
    var latestForeignAtMs: Long = 0

    /// Thời điểm bấm nút "Quay lại làm bài" gần nhất
    /// (elapsedRealtime): chỉ chờ kéo app về đối với sự kiện gói
    /// lạ cũ trước mốc này, sự kiện lạ mới che ngay.
    @Volatile
    var buttonTapAtMs: Long = 0

    /// Mốc hết ân hạn thoát khẩn của phụ huynh (elapsedRealtime).
    @Volatile
    var emergencyUntilMs: Long = 0

    /// Nhật ký chẩn đoán khóa (anh bảo bổ sung 25/12/2026 để
    /// biết gói nào sinh sự kiện tiền cảnh khi màn che hiện sai):
    /// 40 dòng gần nhất, mỗi dòng giờ + sự kiện. Góc phụ huynh
    /// hiện + sao chép gửi đi được.
    private val logLines = ArrayDeque<String>()

    @Synchronized
    fun logEvent(text: String) {
        val t = java.text.SimpleDateFormat(
            "HH:mm:ss", java.util.Locale.US
        ).format(java.util.Date())
        logLines.addLast("$t $text")
        while (logLines.size > 40) logLines.removeFirst()
    }

    @Synchronized
    fun logText(): String = logLines.joinToString("\n")

    /// Service đăng ký để MainActivity yêu cầu gỡ màn che ngay
    /// (onResume / exit) thay vì chờ vòng quét 500ms.
    @Volatile
    var hideOverlayRequest: (() -> Unit)? = null
}

/// Đã có quyền truy cập dữ liệu sử dụng (Usage Access) chưa.
internal fun hasUsageAccess(context: Context): Boolean {
    return try {
        val appOps = context.getSystemService(Context.APP_OPS_SERVICE)
            as? AppOpsManager ?: return false
        val mode = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            appOps.unsafeCheckOpNoThrow(
                AppOpsManager.OPSTR_GET_USAGE_STATS,
                Process.myUid(),
                context.packageName
            )
        } else {
            @Suppress("DEPRECATION")
            appOps.checkOpNoThrow(
                AppOpsManager.OPSTR_GET_USAGE_STATS,
                Process.myUid(),
                context.packageName
            )
        }
        mode == AppOpsManager.MODE_ALLOWED
    } catch (_: Exception) {
        false
    }
}

/// Gác cổng khóa cứng khi bé đang làm bài (cơ chế anh chốt
/// 13/12/2026, bỏ Trợ năng vì app ngân hàng chặn máy có dịch vụ
/// Trợ năng): foreground service quét app tiền cảnh mỗi 500ms bằng
/// UsageStats; app lạ lên tiền cảnh (máy tính, màn hình chính, đa
/// nhiệm...) thì hiện màn che toàn màn hình TYPE_APPLICATION_OVERLAY
/// — lớp chặn chính, app lạ không dùng được — đồng thời thử kéo
/// app Toán về tự động (bị máy chặn cũng không sao, màn che đã che).
/// Bé bấm nút trên màn che (thao tác người dùng) là mở lại app Toán.
///
/// Độ tin cậy (anh test thật tối 13/12: màn che lúc hiện mãi không
/// đóng được): quyết định hiện/gỡ nằm ở OverlayDecision (thuần,
/// có unit test) — ân hạn sau khi bấm nút, cờ app-mình-tiền-cảnh
/// từ MainActivity.onResume thắng dữ liệu UsageStats cũ, chỉ một
/// màn che duy nhất, thiếu 1 trong 2 quyền thì không che. Thoát
/// khẩn cho phụ huynh: nhấn giữ màn che 5 giây. Hết bài/PIN đúng
/// (active tắt) hoặc service dừng là màn che gỡ ngay.
class FocusLockService : Service() {

    private val handler = Handler(Looper.getMainLooper())
    private var overlayView: View? = null
    private var lastPullBackAt: Long = 0
    private var lastToastAt: Long = 0

    // Sự kiện tiền cảnh mới nhất đã thấy (theo dõi theo timestamp
    // để không bị sự kiện cũ trong cửa sổ truy vấn đánh lừa).
    private var lastEventPkg: String = ""
    private var lastEventAtWallMs: Long = 0
    // Gói tiền cảnh "có nghĩa" gần nhất (bỏ qua bàn phím): bàn phím
    // hiện trên app lạ không được làm mất dấu app lạ phía sau.
    private var lastMeaningfulPkg: String = ""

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
                val rawPkg = detectForegroundPackage()
                val classification = OverlayDecision.resolveForeground(
                    rawPkg,
                    lastMeaningfulPkg,
                    packageName,
                    defaultImePackage(),
                    FocusLockState.ownAppForeground
                )
                val foregroundPkg =
                    if (classification == OverlayDecision.Foreground.OWN) {
                        packageName
                    } else {
                        lastMeaningfulPkg.ifEmpty { rawPkg }
                    }
                // Chỉ sự kiện gói lạ THẬT mới cập nhật mốc app lạ:
                // sự kiện bàn phím (ô PIN) mà tính là app lạ mới
                // thì màn che hiện lại liên tục sau khi quay lại
                // bài (anh test 19/12).
                if (classify(rawPkg) ==
                        OverlayDecision.Foreground.FOREIGN &&
                    lastEventAtWallMs > 0
                ) {
                    val eventElapsed = SystemClock.elapsedRealtime() -
                        (System.currentTimeMillis() - lastEventAtWallMs)
                    if (eventElapsed > FocusLockState.latestForeignAtMs) {
                        FocusLockState.latestForeignAtMs = eventElapsed
                    }
                }
                val action = OverlayDecision.decide(
                    OverlayDecision.Input(
                        active = true,
                        overlayPermission = Settings.canDrawOverlays(
                            this@FocusLockService
                        ),
                        usageAccess = hasUsageAccess(this@FocusLockService),
                        foreground = classification,
                        ownAppForeground = FocusLockState.ownAppForeground,
                        ownForegroundAtMs = FocusLockState.ownForegroundAtMs,
                        latestForeignAtMs = FocusLockState.latestForeignAtMs,
                        nowMs = SystemClock.elapsedRealtime(),
                        buttonTapAtMs = FocusLockState.buttonTapAtMs,
                        emergencyUntilMs = FocusLockState.emergencyUntilMs
                    )
                )
                when (action) {
                    OverlayDecision.Action.SHOW -> {
                        showOverlay()
                        pullBack(foregroundPkg ?: "")
                    }
                    OverlayDecision.Action.HIDE -> hideOverlay()
                    OverlayDecision.Action.KEEP -> {
                        // Bàn phím/chưa nhận diện: giữ nguyên màn
                        // che, nhưng nếu màn che đang hiện mà app
                        // chưa về được tiền cảnh thì vẫn thử kéo
                        // về tiếp (anh gặp 18/12: thoát mấy lần
                        // xong màn che kẹt mãi, bấm quay lại không
                        // ăn vì app không về được).
                        if (FocusLockState.overlayShown &&
                            !FocusLockState.ownAppForeground
                        ) {
                            pullBack(foregroundPkg ?: "")
                        }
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
        FocusLockState.hideOverlayRequest = { handler.post { hideOverlay() } }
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
        FocusLockState.hideOverlayRequest = null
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

    /// Gói tiền cảnh hiện tại qua sự kiện MOVE_TO_FOREGROUND mới
    /// nhất. Cửa sổ truy vấn hẹp (15 giây; lần đầu 60 giây để bắt
    /// sự kiện trước khi service chạy), chỉ nhận sự kiện mới hơn
    /// sự kiện đã thấy. Không có sự kiện mới thì giữ gói đã theo
    /// dõi — OverlayDecision + cờ app-mình-tiền-cảnh + ân hạn sẽ
    /// xử lý phần dữ liệu cũ, không đoán bừa bằng queryUsageStats.
    /// Thiếu quyền Usage Access thì trả null.
    private fun detectForegroundPackage(): String? {
        if (!hasUsageAccess(this)) return null
        val usm = getSystemService(Context.USAGE_STATS_SERVICE)
            as? UsageStatsManager ?: return null
        val nowWall = System.currentTimeMillis()
        val windowMs =
            if (lastEventAtWallMs == 0L) FIRST_EVENT_WINDOW_MS
            else EVENT_WINDOW_MS
        try {
            val events = usm.queryEvents(nowWall - windowMs, nowWall)
            val event = UsageEvents.Event()
            var latestPkg: String? = null
            var latestTime = lastEventAtWallMs
            while (events.hasNextEvent()) {
                events.getNextEvent(event)
                if (event.eventType == UsageEvents.Event.MOVE_TO_FOREGROUND &&
                    event.timeStamp > latestTime
                ) {
                    latestTime = event.timeStamp
                    latestPkg = event.packageName
                }
            }
            if (latestPkg != null) {
                lastEventPkg = latestPkg
                lastEventAtWallMs = latestTime
                Log.d(TAG, "foreground event pkg=$latestPkg")
                FocusLockState.logEvent(
                    "tien-canh $latestPkg " +
                        "phan-loai=${classify(latestPkg)} " +
                        "app-minh=${FocusLockState.ownAppForeground}"
                )
            }
        } catch (e: Exception) {
            Log.w(TAG, "queryEvents failed", e)
        }
        if (lastEventPkg.isEmpty()) return null
        if (!OverlayDecision.isSoftAllowedPackage(
                lastEventPkg, defaultImePackage()
            )
        ) {
            lastMeaningfulPkg = lastEventPkg
        }
        FocusLockState.lastForegroundPkg = lastEventPkg
        // Trả gói sự kiện THẬT; OverlayDecision.resolveForeground
        // mới suy gói hiệu dụng (bàn phím trên app mình khác bàn
        // phím trên app lạ).
        return lastEventPkg
    }

    private fun classify(pkg: String?): OverlayDecision.Foreground =
        OverlayDecision.classifyPackage(
            pkg, packageName, defaultImePackage()
        )

    /// Gói bàn phím mặc định máy đang dùng (đọc từ cài đặt hệ
    /// thống, đệm 30 giây): bàn phím nào cũng được phép mềm,
    /// không phụ thuộc danh sách tên gói đoán trước.
    private var cachedImePackage: String? = null
    private var cachedImeAtMs: Long = 0

    private fun defaultImePackage(): String? {
        val now = SystemClock.elapsedRealtime()
        if (now - cachedImeAtMs < 30_000L) return cachedImePackage
        cachedImeAtMs = now
        cachedImePackage = try {
            Settings.Secure.getString(
                contentResolver,
                Settings.Secure.DEFAULT_INPUT_METHOD
            )?.substringBefore('/')
        } catch (_: Exception) {
            null
        }
        return cachedImePackage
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
    /// lại bài. Chỉ một màn che duy nhất tại một thời điểm. Cần
    /// quyền "vẽ trên ứng dụng khác" do phụ huynh cấp (vòng quét
    /// đã kiểm tra đủ 2 quyền trước khi quyết định SHOW).
    private fun showOverlay() {
        if (overlayView != null || FocusLockState.overlayShown) return
        FocusLockState.logEvent(
            "HIEN man che goi=${FocusLockState.lastForegroundPkg} " +
                "app-minh=${FocusLockState.ownAppForeground}"
        )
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
            // Thoát khẩn cho phụ huynh: nhấn giữ màn che 5 giây ->
            // gỡ màn che + ân hạn 10 giây. Không ghi chữ trên màn
            // che (bé khó tự khám phá); hướng dẫn nằm ở Góc phụ huynh.
            val emergencyExit = Runnable {
                Log.d(TAG, "overlay emergency long-press exit")
                FocusLockState.emergencyUntilMs =
                    SystemClock.elapsedRealtime() + EMERGENCY_GRACE_MS
                hideOverlay()
                try {
                    Toast.makeText(
                        this,
                        "Đã gỡ màn che tạm thời (phụ huynh)",
                        Toast.LENGTH_SHORT
                    ).show()
                } catch (_: Exception) {
                    // Toast lỗi thì bỏ qua.
                }
            }
            root.setOnTouchListener { _, event ->
                when (event.actionMasked) {
                    MotionEvent.ACTION_DOWN ->
                        handler.postDelayed(
                            emergencyExit, EMERGENCY_HOLD_MS
                        )
                    MotionEvent.ACTION_UP, MotionEvent.ACTION_CANCEL ->
                        handler.removeCallbacks(emergencyExit)
                }
                false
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
                    // Ghi mốc bấm nút: vòng quét chỉ chờ kéo app về
                    // đối với sự kiện gói lạ cũ trước mốc này; bé
                    // bấm HOME tiếp là sự kiện mới, che ngay (ân
                    // hạn mù trước đây làm HOME 2 lần thoát được,
                    // anh test 18/12).
                    FocusLockState.buttonTapAtMs =
                        SystemClock.elapsedRealtime()
                    // Kéo app về TRƯỚC khi gỡ màn che: màn che đang
                    // hiện là cửa sổ nhìn thấy của app, gỡ trước
                    // thì Android chặn startActivity từ nền, app
                    // không về được, hết ân hạn màn che hiện lại
                    // mãi (anh gặp 18/12: thoát mấy lần xong bấm
                    // quay lại không ăn). App về tiền cảnh thì
                    // onResume tự gỡ màn che; vòng quét cũng gỡ
                    // theo OverlayDecision.
                    lastPullBackAt = 0
                    pullBack(FocusLockState.lastForegroundPkg)
                    hideOverlay()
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
            overlayView = root
            try {
                wm.addView(root, params)
            } catch (e: Exception) {
                overlayView = null
                throw e
            }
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
        val view = overlayView ?: run {
            FocusLockState.overlayShown = false
            return
        }
        overlayView = null
        FocusLockState.overlayShown = false
        FocusLockState.logEvent("GO man che")
        FocusLockState.overlayHideCount++
        FocusLockState.lastOverlayHiddenAtMs = System.currentTimeMillis()
        try {
            val wm = getSystemService(WINDOW_SERVICE) as WindowManager
            wm.removeView(view)
            Log.d(TAG, "overlay hidden " +
                "count=${FocusLockState.overlayHideCount}")
        } catch (_: Exception) {
            // View đã bị hệ thống gỡ: bỏ qua.
        }
    }

    companion object {
        private const val TAG = "FocusGuard"
        private const val POLL_MS = 500L
        private const val PULL_THROTTLE_MS = 1000L
        private const val TOAST_THROTTLE_MS = 3000L
        private const val EVENT_WINDOW_MS = 15_000L
        private const val FIRST_EVENT_WINDOW_MS = 60_000L
        private const val EMERGENCY_HOLD_MS = 5_000L
        private const val EMERGENCY_GRACE_MS = 10_000L
        private const val NOTIFICATION_ID = 20261213
    }
}
