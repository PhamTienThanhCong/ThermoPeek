<img src="docs/images/icon.png" width="96" alt="">

# ThermoPeek

[English](README.md) · **Tiếng Việt**

Xem nhiệt độ CPU của máy Mac ngay trên thanh menu, liếc một cái là biết. Miễn phí, mã nguồn mở.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/panel-dark.png">
  <img src="docs/images/panel-light.png" width="320" alt="Bảng ThermoPeek: nhiệt độ CPU, biểu đồ 10 phút qua và các chỉ số khác">
</picture>

<img src="docs/images/menubar.png" alt="Nhiệt độ CPU trên thanh menu">

## Tính năng

- Nhiệt độ CPU luôn nằm trên thanh menu và đổi màu khi máy nóng.
- Bấm vào để xem máy đang Mát, Ấm, Nóng hay Rất nóng, biểu đồ 10 phút qua, cùng GPU, SSD, pin, quạt, mức tải CPU và bộ nhớ. Máy không có cảm biến nào thì mục đó tự ẩn.
- Báo cho bạn khi CPU rất nóng, từ 95° (tắt sẵn, bật trong Cài đặt).
- Độ C hoặc độ F, giao diện sáng và tối theo máy.
- 10 ngôn ngữ, mặc định là tiếng Anh, đổi được trong Cài đặt: Việt, Anh, Đức, Tây Ban Nha, Pháp, Ý, Bồ Đào Nha (Brazil), Trung giản thể, Nhật, Hàn.

## Cách cài

Cần macOS 14 trở lên, chip Apple hoặc Intel. Chọn một trong hai cách.

### Cách 1: một dòng lệnh, nhanh nhất

Mở ứng dụng **Terminal**, dán dòng này rồi nhấn Return:

```bash
curl -fsSL https://raw.githubusercontent.com/PhamTienThanhCong/ThermoPeek/main/install.sh | bash
```

Vài giây sau ThermoPeek tự mở. Muốn cập nhật, chạy lại đúng dòng này.

### Cách 2: tải về rồi kéo thả

1. **[Tải ThermoPeek.dmg](https://github.com/PhamTienThanhCong/ThermoPeek/releases/latest/download/ThermoPeek.dmg)**, mở ra rồi kéo ThermoPeek vào Applications.
2. Mở ThermoPeek. macOS sẽ cảnh báo vì ứng dụng chưa được Apple công chứng: bấm **Xong**, đừng bấm **Chuyển vào Thùng rác**.
3. Vào **Cài đặt hệ thống > Quyền riêng tư & Bảo mật**, kéo xuống phần **Bảo mật**, bấm **Vẫn mở** rồi xác nhận. Chỉ phải làm một lần cho mỗi bản tải về.

### Đổi sang tiếng Việt

ThermoPeek mở lần đầu bằng tiếng Anh. Bấm vào số nhiệt độ trên thanh menu, chọn **Settings**, rồi ở mục **Language** chọn **Tiếng Việt**.

## Ghim lên thanh menu

Nhiệt độ CPU được ghim sẵn. Muốn ghim thêm, bấm vào số nhiệt độ (🌡 52°) trên thanh menu rồi bấm nút ghim cạnh chỉ số bạn chọn. Ghim được tối đa 3 chỉ số, bấm lần nữa để bỏ ghim.

Giữ phím ⌘ và kéo để đổi vị trí trên thanh menu. Muốn ThermoPeek luôn có mặt, bật **Tự mở khi bật máy** trong Cài đặt.

## Câu hỏi thường gặp

**Tôi không thấy ThermoPeek trên thanh menu.**
Mở lại ThermoPeek từ thư mục Ứng dụng, bảng chỉ số sẽ hiện ra. Thanh menu có thể đã hết chỗ hoặc bị tai thỏ che, hãy tắt bớt biểu tượng khác. Trên macOS 26, kiểm tra thêm **Cài đặt hệ thống > Thanh menu** xem ThermoPeek có được phép hiện không.

**Bao nhiêu độ là nóng?**
Với CPU: dưới 60° là Mát, 60 đến 80° là Ấm, từ 80° là Nóng, từ 95° là Rất nóng. Pin và SSD có mức thấp hơn: pin từ 40° và SSD từ 65° đã là Nóng. Chip nóng lên khi làm việc nặng là bình thường, và macOS tự giảm tốc độ để bảo vệ máy.

**Sao số khác với ứng dụng khác?**
ThermoPeek hiện nhiệt độ trung bình của các nhân CPU. Ứng dụng khác có thể hiện nhân nóng nhất hoặc dùng cảm biến khác.

**Máy của tôi có dùng được không?**
Hiện mới thử thật trên MacBook Air M4. Các chip khác được hỗ trợ ở mức cố gắng tối đa, có thể thiếu hoặc sai số liệu.

**Gỡ ThermoPeek thế nào?**
Bấm vào số nhiệt độ (🌡 52°) trên thanh menu, chọn **Thoát**, rồi kéo ứng dụng vào Thùng rác.

## Quyền riêng tư

ThermoPeek không kết nối mạng, không thu thập dữ liệu, không cần quyền quản trị và không chạy gì thêm ở chế độ nền.

## Báo lỗi hoặc chip chưa hỗ trợ

Chạy lệnh dưới đây trong Terminal rồi dán toàn bộ kết quả vào [một issue mới](https://github.com/PhamTienThanhCong/ThermoPeek/issues/new/choose), kèm tên máy và phiên bản macOS. Kết quả không chứa số sê-ri hay tên của bạn.

```bash
PATH=/Applications/ThermoPeek.app/Contents/MacOS:~/Applications/ThermoPeek.app/Contents/MacOS ThermoPeek --sensors
```

**Câu chữ nghe chưa tự nhiên?** Phần lớn bản dịch chưa được người bản xứ kiểm tra. Bạn cứ mở một issue và ghi cách nói đúng hơn.

## Dành cho lập trình viên

```bash
./install.sh --from-source           # tự build rồi cài
bash scripts/build-app.sh            # dist/ThermoPeek.app, .zip và .dmg cho cả chip Apple và Intel
bash scripts/build-app.sh --native   # chỉ cho máy này, nhanh hơn
bash scripts/test.sh                 # chạy kiểm thử
```

Không cần Xcode, chỉ cần Command Line Tools. Xem thêm [CONTRIBUTING.md](CONTRIBUTING.md) (tiếng Anh).

## Giấy phép

[MIT](LICENSE)
