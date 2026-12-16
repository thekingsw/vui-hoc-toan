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
        graceUntilMs: Long = 0
    ) = OverlayDecision.Input(
        active = active,
        overlayPermission = overlayPermission,
        usageAccess = usageAccess,
        foreground = foreground,
        ownAppForeground = ownAppForeground,
        ownForegroundAtMs = ownForegroundAtMs,
        latestForeignAtMs = latestForeignAtMs,
        nowMs = nowMs,
        graceUntilMs = graceUntilMs
    )

    @Test
    fun `goi la tien canh sau an han thi hien man che`() {
        assertEquals(
            OverlayDecision.Action.SHOW,
            OverlayDecision.decide(input())
        )
    }

    @Test
    fun `bam nut quay lai xong khong hien lai trong an han`() {
        // Bấm nút lúc 10s, ân hạn tới 12,5s; UsageStats còn báo
        // gói lạ cũ ở vòng quét 10,5s -> phải gỡ/giữ ẩn.
        assertEquals(
            OverlayDecision.Action.HIDE,
            OverlayDecision.decide(
                input(nowMs = 10_500, graceUntilMs = 12_500)
            )
        )
    }

    @Test
    fun `goi la van tien canh that sau an han thi hien lai`() {
        assertEquals(
            OverlayDecision.Action.SHOW,
            OverlayDecision.decide(
                input(nowMs = 13_000, graceUntilMs = 12_500)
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
        // Bé switch đi sau khi app resume: sự kiện lạ 12s > resume
        // 11s, ân hạn resume đã hết -> che.
        assertEquals(
            OverlayDecision.Action.SHOW,
            OverlayDecision.decide(
                input(
                    ownAppForeground = true,
                    ownForegroundAtMs = 11_000,
                    latestForeignAtMs = 12_000,
                    nowMs = 13_000,
                    graceUntilMs = 12_500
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
}
