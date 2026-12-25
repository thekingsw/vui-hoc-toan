package vn.tinker.toan_lop_5

import org.junit.Assert.assertEquals
import org.junit.Test

/// Test logic quyết định hiện/gỡ màn che (OverlayDecision), tập
/// trung các ca vòng lặp hiện lại anh gặp tối 13/12/2026.
class OverlayDecisionTest {

    private fun input(
        active: Boolean = true,
        overlayPermission: Boolean = true,
        usageAccess: Boolean = true,
        foreground: OverlayDecision.Foreground =
            OverlayDecision.Foreground.FOREIGN,
        ownAppForeground: Boolean = false,
        ownForegroundAtMs: Long = 0,
        latestForeignAtMs: Long = 0,
        nowMs: Long = 10_000,
        buttonTapAtMs: Long = 0,
        emergencyUntilMs: Long = 0
    ) = OverlayDecision.Input(
        active = active,
        overlayPermission = overlayPermission,
        usageAccess = usageAccess,
        foreground = foreground,
        ownAppForeground = ownAppForeground,
        ownForegroundAtMs = ownForegroundAtMs,
        latestForeignAtMs = latestForeignAtMs,
        nowMs = nowMs,
        buttonTapAtMs = buttonTapAtMs,
        emergencyUntilMs = emergencyUntilMs
    )

    @Test
    fun `goi la tien canh thi hien man che`() {
        assertEquals(
            OverlayDecision.Action.SHOW,
            OverlayDecision.decide(input(latestForeignAtMs = 9_000))
        )
    }

    @Test
    fun `bam nut quay lai xong su kien cu khong hien lai`() {
        // Gói lạ lên tiền cảnh 9s, bấm nút quay lại 10s, vòng quét
        // 10,5s còn thấy sự kiện cũ -> chờ kéo app về, giữ ẩn.
        assertEquals(
            OverlayDecision.Action.HIDE,
            OverlayDecision.decide(
                input(
                    latestForeignAtMs = 9_000,
                    buttonTapAtMs = 10_000,
                    nowMs = 10_500
                )
            )
        )
    }

    @Test
    fun `cho keo ve qua lau thi hien lai`() {
        assertEquals(
            OverlayDecision.Action.SHOW,
            OverlayDecision.decide(
                input(
                    latestForeignAtMs = 9_000,
                    buttonTapAtMs = 10_000,
                    nowMs = 13_500
                )
            )
        )
    }

    @Test
    fun `home tiep sau khi bam nut thi che ngay`() {
        // Anh test 18/12: HOME 2 lần thoát được vì ân hạn mù.
        // Bấm nút 10s, app về resume 10,5s, bé HOME 11s (sự kiện
        // lạ mới hơn cả mốc bấm nút lẫn resume) -> che ngay.
        assertEquals(
            OverlayDecision.Action.SHOW,
            OverlayDecision.decide(
                input(
                    ownForegroundAtMs = 10_500,
                    latestForeignAtMs = 11_000,
                    buttonTapAtMs = 10_000,
                    nowMs = 11_500
                )
            )
        )
    }

    @Test
    fun `home thang tu bai thi che ngay`() {
        // Đang làm bài (resume 5s), bé HOME 10s -> che ngay,
        // không chờ ân hạn nào.
        assertEquals(
            OverlayDecision.Action.SHOW,
            OverlayDecision.decide(
                input(
                    ownForegroundAtMs = 5_000,
                    latestForeignAtMs = 10_000,
                    nowMs = 10_500
                )
            )
        )
    }

    @Test
    fun `thoat khan phu huynh thi khong che trong an han`() {
        assertEquals(
            OverlayDecision.Action.HIDE,
            OverlayDecision.decide(
                input(
                    latestForeignAtMs = 9_000,
                    nowMs = 10_500,
                    emergencyUntilMs = 20_000
                )
            )
        )
    }

    @Test
    fun `app minh tien canh thi go du UsageStats bao goi cu`() {
        // App resume lúc 11s, sự kiện gói lạ là từ 9s (cũ).
        assertEquals(
            OverlayDecision.Action.HIDE,
            OverlayDecision.decide(
                input(
                    ownAppForeground = true,
                    ownForegroundAtMs = 11_000,
                    latestForeignAtMs = 9_000,
                    nowMs = 11_500
                )
            )
        )
    }

    @Test
    fun `goi la moi hon luc app minh resume thi van che`() {
        // Bé switch đi sau khi app resume: onPause tắt cờ app
        // mình tiền cảnh, sự kiện lạ 12s > resume 11s -> che ngay.
        assertEquals(
            OverlayDecision.Action.SHOW,
            OverlayDecision.decide(
                input(
                    ownAppForeground = false,
                    ownForegroundAtMs = 11_000,
                    latestForeignAtMs = 12_000,
                    nowMs = 12_500
                )
            )
        )
    }

    @Test
    fun `thieu quyen ve thi khong che`() {
        assertEquals(
            OverlayDecision.Action.HIDE,
            OverlayDecision.decide(input(overlayPermission = false))
        )
    }

    @Test
    fun `thieu quyen du lieu su dung thi khong che`() {
        assertEquals(
            OverlayDecision.Action.HIDE,
            OverlayDecision.decide(input(usageAccess = false))
        )
    }

    @Test
    fun `tat khoa thi go ngay`() {
        assertEquals(
            OverlayDecision.Action.HIDE,
            OverlayDecision.decide(input(active = false))
        )
    }

    @Test
    fun `app minh va goi cho phep cung thi go`() {
        assertEquals(
            OverlayDecision.Action.HIDE,
            OverlayDecision.decide(
                input(foreground = OverlayDecision.Foreground.OWN)
            )
        )
        assertEquals(
            OverlayDecision.Action.HIDE,
            OverlayDecision.decide(
                input(
                    foreground =
                        OverlayDecision.Foreground.HARD_ALLOWED
                )
            )
        )
    }

    @Test
    fun `ban phim va chua nhan dien thi giu nguyen`() {
        assertEquals(
            OverlayDecision.Action.KEEP,
            OverlayDecision.decide(
                input(
                    foreground =
                        OverlayDecision.Foreground.SOFT_ALLOWED
                )
            )
        )
        assertEquals(
            OverlayDecision.Action.KEEP,
            OverlayDecision.decide(
                input(foreground = OverlayDecision.Foreground.UNKNOWN)
            )
        )
    }

    @Test
    fun `ban phim samsung honeyboard la goi mem khong phai app la`() {
        // Lỗi anh gặp ở Thi thử sáng 16/12/2026: bàn phím Samsung
        // com.samsung.android.honeyboard bị coi là app lạ nên màn
        // che hiện ngay trong bài khi nhập số.
        assertEquals(
            OverlayDecision.Foreground.SOFT_ALLOWED,
            OverlayDecision.classifyPackage(
                "com.samsung.android.honeyboard",
                "vn.tinker.toan_lop_5",
                null
            )
        )
    }

    @Test
    fun `ban phim mac dinh cua may luon la goi mem`() {
        assertEquals(
            OverlayDecision.Foreground.SOFT_ALLOWED,
            OverlayDecision.classifyPackage(
                "com.example.phimla",
                "vn.tinker.toan_lop_5",
                "com.example.phimla"
            )
        )
    }

    @Test
    fun `thanh thong bao systemui la goi mem`() {
        assertEquals(
            OverlayDecision.Foreground.SOFT_ALLOWED,
            OverlayDecision.classifyPackage(
                "com.android.systemui",
                "vn.tinker.toan_lop_5",
                null
            )
        )
    }

    @Test
    fun `ban phim tren app minh la app minh du app la cu phia sau`() {
        // Chuỗi anh test 19/12: HOME -> Back hiện PIN -> HOME ->
        // quay lại bài, bàn phím ô PIN không được gán launcher cũ.
        assertEquals(
            OverlayDecision.Foreground.OWN,
            OverlayDecision.resolveForeground(
                "com.samsung.android.honeyboard",
                "com.sec.android.app.launcher",
                "vn.tinker.toan_lop_5",
                null,
                ownAppForeground = true
            )
        )
    }

    @Test
    fun `ban phim tren app la van la app la`() {
        assertEquals(
            OverlayDecision.Foreground.FOREIGN,
            OverlayDecision.resolveForeground(
                "com.samsung.android.honeyboard",
                "com.sec.android.app.popupcalculator",
                "vn.tinker.toan_lop_5",
                null,
                ownAppForeground = false
            )
        )
    }

    @Test
    fun `may tinh van la app la bi che`() {
        assertEquals(
            OverlayDecision.Foreground.FOREIGN,
            OverlayDecision.classifyPackage(
                "com.sec.android.app.popupcalculator",
                "vn.tinker.toan_lop_5",
                "com.samsung.android.honeyboard"
            )
        )
    }

    @Test
    fun `app minh dang resumed thi khong che du goi la moi hon`() {
        // Video anh quay 25/12/2026: dang On lai trong app ma man
        // che hien lap lai vi goi la sinh su kien moi hon resume.
        assertEquals(
            OverlayDecision.Action.HIDE,
            OverlayDecision.decide(
                input(
                    ownAppForeground = true,
                    ownForegroundAtMs = 5_000,
                    latestForeignAtMs = 9_000
                )
            )
        )
    }
}
