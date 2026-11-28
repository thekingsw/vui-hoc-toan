# Âm thanh «Đảo toán học»

Toàn bộ file trong thư mục này do `tools/gen_sounds.py` tổng hợp bằng code (nhạc cụ giả lập: marimba, kalimba, chuông nhỏ, tiếng ồn lọc). Không dùng mẫu âm thanh của bên thứ ba, nên không có ràng buộc bản quyền ngoài giấy phép của chính dự án.

Muốn thay bằng âm thanh thu thật: giữ nguyên tên file (`correct_1.ogg` … `music_sea.ogg`), ghi nguồn + giấy phép vào đây.

Tạo lại: `pip install numpy scipy` rồi `python tools/gen_sounds.py --out assets/sounds` (cần ffmpeg có libvorbis).
