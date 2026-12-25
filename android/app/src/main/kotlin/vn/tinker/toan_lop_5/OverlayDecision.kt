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
/// - Sau khi bấm nút quay lại, chỉ chờ kéo app về đối với sự kiện
///   gói lạ CŨ (trước lúc bấm nút). Sự kiện gói lạ MỚI (bé bấm
///   HOME tiếp) thì hiện màn che ngay, không ân hạn — ân hạn mù
///   10 giây làm HOME 2 lần là thoát được, mấy giây sau màn che
///   mới hiện (anh test 18/12/2026).
/// - Nhấn giữ thoát khẩn của phụ huynh: ân hạn thật, không che.
/// - Gói lạ thật sự ở tiền cảnh: hiện màn che.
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
        /// Thời điểm bấm nút "Quay lại làm bài" gần nhất
        /// (elapsedRealtime); 0 nếu chưa bấm.
        val buttonTapAtMs: Long = 0,
        /// Mốc hết ân hạn thoát khẩn của phụ huynh
        /// (elapsedRealtime).
        val emergencyUntilMs: Long = 0
    )

    /// Chờ kéo app về sau khi bấm nút quay lại: chỉ áp cho sự
    /// kiện gói lạ cũ trước lúc bấm.
    const val PULL_BACK_WAIT_MS: Long = 3_000L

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

    /// Gói tiền cảnh hiệu dụng từ sự kiện mới nhất [rawPkg] và gói
    /// "có nghĩa" gần nhất [meaningfulPkg] (app thật phía sau bàn
    /// phím). Bàn phím hiện trên app mình thì là app mình, không
    /// được gán app lạ cũ phía sau: chuỗi HOME -> Back hiện PIN
    /// -> HOME -> bấm quay lại, bàn phím của ô PIN làm sự kiện
    /// mới bị tính là app lạ mới nên màn che hiện lại liên tục,
    /// bé không làm bài tiếp được (anh test 19/12/2026).
    fun resolveForeground(
        rawPkg: String?,
        meaningfulPkg: String?,
        ownPackage: String,
        defaultImePackage: String?,
        ownAppForeground: Boolean
    ): Foreground {
        val raw = classifyPackage(rawPkg, ownPackage, defaultImePackage)
        if (raw != Foreground.SOFT_ALLOWED) return raw
        if (ownAppForeground) return Foreground.OWN
        if (meaningfulPkg.isNullOrEmpty()) return Foreground.SOFT_ALLOWED
        return classifyPackage(meaningfulPkg, ownPackage, defaultImePackage)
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
        // App mình đang resumed thật (MainActivity onResume chưa
        // onPause): không bao giờ che, bất kể UsageStats báo gói
        // lạ nào mới hơn. Anh quay video 25/12/2026: đang Ôn lại
        // trong app mà màn che hiện lặp lại, bấm quay lại về bài
        // rồi che tiếp, toast kéo về bắn liên tục — gói lạ (ghi
        // màn hình/bong bóng hệ thống) sinh sự kiện tiền cảnh mới
        // hơn lúc resume nên chốt cũ không gỡ được. Bé thật sự
        // rời app thì onPause tắt cờ này, màn che hoạt động như cũ.
        if (input.ownAppForeground) {
            return Action.HIDE
        }
        return when (input.foreground) {
            Foreground.OWN, Foreground.HARD_ALLOWED -> Action.HIDE
            Foreground.SOFT_ALLOWED, Foreground.UNKNOWN -> Action.KEEP
            Foreground.FOREIGN -> when {
                // Thoát khẩn của phụ huynh: không che trong ân hạn.
                input.nowMs < input.emergencyUntilMs -> Action.HIDE
                // Sự kiện gói lạ cũ trước lúc app mình resume.
                input.latestForeignAtMs <= input.ownForegroundAtMs ->
                    Action.HIDE
                // Vừa bấm nút quay lại, sự kiện lạ là sự kiện cũ
                // trước lúc bấm: chờ kéo app về, chưa hiện lại.
                input.buttonTapAtMs > 0 &&
                    input.latestForeignAtMs <= input.buttonTapAtMs &&
                    input.nowMs <
                        input.buttonTapAtMs + PULL_BACK_WAIT_MS ->
                    Action.HIDE
                // Gói lạ mới thật (HOME/switch sau khi app đã về,
                // hoặc chờ kéo về quá lâu): che ngay.
                else -> Action.SHOW
            }
        }
    }
}
