package vn.tinker.toan_lop_5

/// Quyết định hiện/gỡ màn che khóa cứng — logic thuần, không phụ
/// thuộc Android, để unit test được các ca vòng lặp hiện lại
/// (anh test thật tối 13/12/2026: bấm "Quay lại làm bài" xong màn
/// che hiện lại ngay vì UsageStats còn báo gói lạ cũ).
///
/// Nguyên tắc:
/// - Hết khóa / thiếu 1 trong 2 quyền: gỡ màn che, không bao giờ
///   che (phụ huynh còn vào Cài đặt cấp quyền được).
/// - App Toán đang tiền cảnh (MainActivity onResume báo) và chưa
///   có sự kiện gói lạ nào mới hơn thời điểm onResume: gỡ màn che,
///   bất kể UsageStats còn báo gói cũ.
/// - Trong thời gian ân hạn (sau khi bấm nút quay lại / nhấn giữ
///   thoát khẩn / app vừa về tiền cảnh): không hiện lại.
/// - Gói lạ thật sự ở tiền cảnh sau ân hạn: hiện màn che.
/// - Gói cho phép cứng (cuộc gọi, hộp thoại quyền): gỡ.
/// - Gói cho phép mềm (bàn phím) / chưa nhận diện được: giữ nguyên.
object OverlayDecision {

    enum class Foreground {
        OWN, HARD_ALLOWED, SOFT_ALLOWED, FOREIGN, UNKNOWN
    }

    enum class Action { SHOW, HIDE, KEEP }

    data class Input(
        val active: Boolean,
        val overlayPermission: Boolean,
        val usageAccess: Boolean,
        val foreground: Foreground,
        /// MainActivity đang resumed (app Toán tiền cảnh thật).
        val ownAppForeground: Boolean,
        /// Thời điểm (elapsedRealtime) MainActivity resume gần nhất.
        val ownForegroundAtMs: Long,
        /// Thời điểm (elapsedRealtime) ghi nhận sự kiện gói lạ lên
        /// tiền cảnh gần nhất; 0 nếu chưa có.
        val latestForeignAtMs: Long,
        /// Hiện tại (elapsedRealtime).
        val nowMs: Long,
        /// Mốc hết ân hạn không hiện lại (elapsedRealtime).
        val graceUntilMs: Long
    )

    /// Phân loại gói tiền cảnh (thuần, có unit test). Bàn phím
    /// Samsung là com.samsung.android.honeyboard — bản cũ chỉ
    /// nhận "honeykey" nên bàn phím bị coi là app lạ, màn che
    /// "Đang làm bài mà!" hiện ngay trong bài khi bé nhập số
    /// (anh gặp ở Thi thử sáng 16/12/2026). Ngoài danh sách tên,
    /// gói của bàn phím mặc định máy đang dùng luôn được phép
    /// mềm. Thanh thông báo (systemui) cũng mềm: kéo xuống xem
    /// không phải thoát bài, bấm thông báo mở app lạ thì app đó
    /// vẫn bị che như thường.
    fun classifyPackage(
        pkg: String?,
        ownPackage: String,
        defaultImePackage: String?
    ): Foreground {
        return when {
            pkg == null -> Foreground.UNKNOWN
            pkg == ownPackage -> Foreground.OWN
            isHardAllowedPackage(pkg) -> Foreground.HARD_ALLOWED
            isSoftAllowedPackage(pkg, defaultImePackage) ->
                Foreground.SOFT_ALLOWED
            else -> Foreground.FOREIGN
        }
    }

    /// Được phép tuyệt đối: cuộc gọi đến/trình gọi điện, hộp
    /// thoại cấp quyền hệ thống.
    fun isHardAllowedPackage(pkg: String): Boolean {
        if (pkg.contains("incallui") || pkg.contains("telecom") ||
            pkg.contains("dialer")
        ) return true
        if (pkg.contains("permissioncontroller")) return true
        return false
    }

    /// Được phép mềm: bàn phím (nhập đáp án trong app cũng cần)
    /// + thanh thông báo hệ thống.
    fun isSoftAllowedPackage(
        pkg: String,
        defaultImePackage: String? = null
    ): Boolean {
        if (defaultImePackage != null && pkg == defaultImePackage) {
            return true
        }
        return pkg.contains("inputmethod") ||
            pkg.contains("keyboard") ||
            pkg.contains("honeyboard") ||
            pkg.contains("honeykey") ||
            pkg.contains("swiftkey") ||
            pkg.contains("gboard") ||
            pkg == "com.android.systemui"
    }

    fun decide(input: Input): Action {
        if (!input.active) return Action.HIDE
        if (!input.overlayPermission || !input.usageAccess) {
            return Action.HIDE
        }
        // App mình đang tiền cảnh và gói lạ (nếu có) là sự kiện cũ
        // trước lúc app mình resume: UsageStats đang chậm, gỡ che.
        if (input.ownAppForeground &&
            input.latestForeignAtMs <= input.ownForegroundAtMs
        ) {
            return Action.HIDE
        }
        return when (input.foreground) {
            Foreground.OWN, Foreground.HARD_ALLOWED -> Action.HIDE
            Foreground.SOFT_ALLOWED, Foreground.UNKNOWN -> Action.KEEP
            Foreground.FOREIGN ->
                if (input.nowMs < input.graceUntilMs) Action.HIDE
                else Action.SHOW
        }
    }
}
