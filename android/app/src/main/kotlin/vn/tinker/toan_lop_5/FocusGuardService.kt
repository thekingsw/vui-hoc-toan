package vn.tinker.toan_lop_5

import android.accessibilityservice.AccessibilityService
import android.content.Intent
import android.os.SystemClock
import android.view.accessibility.AccessibilityEvent
import android.widget.Toast

/// Trạng thái khóa cứng dùng chung giữa MainActivity (bật/tắt khi
/// vào/ra màn làm bài) và FocusGuardService (gác cổng).
object FocusGuardState {
    @Volatile
    var active: Boolean = false
}

/// "Người gác cổng" khi bé đang làm bài (anh chốt 13/12/2026, máy
/// dùng chung nên không dùng Device Owner, ghim màn hình thường thì
/// bé bỏ ghim được): đang làm bài mà app khác lên tiền cảnh (máy
/// tính, màn hình chính, đa nhiệm...) thì kéo app Toán về ngay.
/// Ngoài giờ làm bài (active = false) service không can thiệp gì.
/// Chỉ đọc tên gói của cửa sổ tiền cảnh, không đọc nội dung màn hình.
class FocusGuardService : AccessibilityService() {

    private var lastPullBackAt: Long = 0
    private var lastToastAt: Long = 0

    override fun onAccessibilityEvent(event: AccessibilityEvent?) {
        if (!FocusGuardState.active) return
        if (event?.eventType != AccessibilityEvent.TYPE_WINDOW_STATE_CHANGED) return
        val pkg = event.packageName?.toString() ?: return
        if (pkg == packageName) return
        if (isAllowedPackage(pkg)) return

        val now = SystemClock.elapsedRealtime()
        if (now - lastPullBackAt < 500) return
        lastPullBackAt = now
        try {
            val intent = Intent(this, MainActivity::class.java).apply {
                addFlags(
                    Intent.FLAG_ACTIVITY_NEW_TASK or
                        Intent.FLAG_ACTIVITY_REORDER_TO_FRONT or
                        Intent.FLAG_ACTIVITY_SINGLE_TOP
                )
            }
            startActivity(intent)
        } catch (_: Exception) {
            // Kéo về lỗi thì bỏ qua, không crash service.
        }
        if (now - lastToastAt > 3000) {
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

    override fun onInterrupt() {
        // Không có gì phải dọn.
    }

    /// Các gói được phép hiện lên khi đang làm bài: thanh hệ thống
    /// (thông báo, cuộc gọi đến), trình gọi điện, bàn phím, hộp
    /// thoại cấp quyền của hệ thống.
    private fun isAllowedPackage(pkg: String): Boolean {
        if (pkg == "com.android.systemui") return true
        if (pkg.contains("inputmethod") || pkg.contains("keyboard") ||
            pkg.contains("honeykey") || pkg.contains("swiftkey")
        ) return true
        if (pkg.contains("incallui") || pkg.contains("telecom") ||
            pkg.contains("dialer")
        ) return true
        if (pkg.contains("permissioncontroller")) return true
        return false
    }
}
