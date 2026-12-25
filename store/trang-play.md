# Nội dung cho Google Play Console

Chép từng ô dưới đây vào Play Console. Tên ô có thể hơi khác tùy phiên bản và ngôn ngữ của Play Console.

## 1. Trang thông tin trên cửa hàng

Ngôn ngữ mặc định: Tiếng Việt. Loại: Ứng dụng. Danh mục: Công cụ. Miễn phí.

**Tên ứng dụng** (tối đa 30 ký tự)

```title
Unboxy: RAR, ZIP, 7z, TAR
```

**Mô tả ngắn** (tối đa 80 ký tự)

```short
Mở file RAR, ZIP, 7z ngay trên điện thoại. Không quảng cáo, không cần mạng.
```

**Mô tả đầy đủ** (tối đa 4000 ký tự)

```full
Nhận được file RAR hay ZIP mà điện thoại không mở được? Unboxy cho bạn xem bên trong có gì, rồi lấy file ra chỉ với một nút bấm.

MỞ ĐƯỢC
• RAR, kể cả RAR5 và bộ chia nhiều phần (.part1.rar, .r00)
• ZIP
• 7z
• TAR, GZ, TAR.GZ
• File RAR, ZIP và 7z có mật khẩu, khi bạn biết mật khẩu

DỄ DÙNG
• Xem danh sách file và dung lượng trước khi giải nén
• Chỉ cần vài file? Tích chọn rồi lấy riêng những file đó
• Bấm hoặc chia sẻ file nén từ ứng dụng khác để mở thẳng trong Unboxy
• Xem ảnh ngay trong ứng dụng, vuốt để sang ảnh khác
• Mở file, chia sẻ hoặc lưu cả thư mục ra nơi bạn chọn
• Thư viện giữ mọi thứ đã giải nén, tìm được cả khi gõ không dấu
• Tên file tiếng Việt hiển thị đúng dấu

FILE LỚN VẪN YÊN TÂM
• Rời ứng dụng hay tắt màn hình, việc giải nén vẫn chạy tiếp
• Thông báo hiện phần trăm và cho biết khi nào xong
• Hủy lúc nào cũng được, phần dở dang được dọn sạch

RIÊNG TƯ
• Mọi việc diễn ra trên điện thoại, file không được gửi đi đâu
• Không xin quyền truy cập Internet
• Không quảng cáo, không cần tài khoản

CẦN BIẾT
• Ứng dụng chỉ giải nén, không tạo file nén
• Không tìm hay phá mật khẩu
• Chưa hỗ trợ ZIP và 7z chia nhiều phần, cũng như XZ, BZ2 và ZST
• Một số file 7z dùng kiểu nén ít gặp hoặc có khối nén trên 512 MB chưa mở được
• Cần đủ dung lượng trống cho file nén và phần giải nén
```

**Hình ảnh**

| Ô trong Play Console | File |
| --- | --- |
| Biểu tượng ứng dụng | `icon-512.png` |
| Hình ảnh nổi bật (ảnh bìa) | `anh-bia.png` |
| Ảnh chụp màn hình điện thoại | `anh-1.png` đến `anh-6.png`, đúng thứ tự |

**Thông tin liên hệ:** email của bạn. Email này hiện công khai trên trang ứng dụng, và chính sách riêng tư dẫn người dùng tới đó. Nên dùng một địa chỉ riêng cho việc này.

## 2. Chính sách riêng tư

Đưa `privacy-policy.html` lên một trang web công khai (ví dụ GitHub Pages), rồi dán đường dẫn vào ô "Chính sách quyền riêng tư". Google không nhận file PDF hay tài liệu người khác sửa được. Ứng dụng đã có sẵn cùng văn bản này ở trang Cài đặt.

## 3. Khai báo dịch vụ chạy nền

Mục: Nội dung ứng dụng > Quyền dịch vụ trên nền trước (Foreground service permissions).

- Loại: `FOREGROUND_SERVICE_DATA_SYNC`
- Trường hợp sử dụng: xử lý trên thiết bị (Local processing), chọn "Other" / "Khác"
- Video: đưa `video-chay-nen.mp4` lên YouTube ở chế độ Không công khai (Unlisted), rồi dán đường dẫn

**Mô tả, bản tiếng Anh để dán vào**

```fgs
The app extracts archive files (RAR, ZIP, 7z, TAR) entirely on the device. The foreground service starts only when the user opens an archive and taps the "Giải nén" (Extract) button. It never starts on its own, on boot or on a schedule. While it runs, a notification shows the archive name and a progress bar, and tapping it returns to the extraction screen, where the user can cancel. The service stops as soon as extraction finishes, fails or is cancelled.

If the task is deferred: the user has just tapped Extract and is waiting for the files, so a delayed start makes the app look broken.

If the task is interrupted: extraction of a large archive can take several minutes, and a compressed stream cannot be resumed from the middle. If the system stops it when the user switches apps or turns off the screen, all progress is lost and the user has to start again.
```

**Bản ngắn, dùng khi ô nhập giới hạn 500 ký tự**

```fgs-short
The user taps "Giải nén" (Extract) to unpack an archive (RAR, ZIP, 7z, TAR) on the device. The service runs only for that task, shows a progress notification, and stops when it finishes, fails or is cancelled. If deferred, the user waits with nothing happening. If interrupted, all progress is lost, because a compressed stream cannot be resumed, and the user must start again.
```

**Nghĩa tiếng Việt**

> Ứng dụng giải nén file ngay trên thiết bị. Dịch vụ chỉ chạy khi người dùng mở file nén và bấm "Giải nén"; không tự chạy, không chạy khi khởi động máy hay theo lịch. Khi chạy có thông báo hiện tên file và thanh tiến độ; bấm vào thì quay lại màn hình giải nén, nơi có nút hủy. Dịch vụ dừng ngay khi giải nén xong, bị lỗi hoặc bị hủy.
>
> Nếu bị trì hoãn: người dùng vừa bấm và đang chờ file, nên ứng dụng trông như bị hỏng.
>
> Nếu bị ngắt: file lớn có thể mất vài phút và không thể giải nén tiếp từ giữa chừng. Bị dừng khi chuyển ứng dụng hay tắt màn hình thì phải làm lại từ đầu.

## 4. An toàn dữ liệu (Data safety)

| Câu hỏi | Trả lời |
| --- | --- |
| Ứng dụng có thu thập hoặc chia sẻ loại dữ liệu người dùng nào trong danh sách không? | Không |

Lý do: file và mật khẩu chỉ được xử lý trên thiết bị, ứng dụng không có quyền Internet. Người dùng tự bấm chia sẻ file thì không tính là ứng dụng thu thập dữ liệu.

## 5. Các khai báo khác

| Mục | Trả lời |
| --- | --- |
| Quyền truy cập ứng dụng | Dùng được toàn bộ chức năng mà không cần đăng nhập |
| Quảng cáo | Không có quảng cáo |
| Xếp hạng nội dung | Loại tiện ích; trả lời "Không" cho bạo lực, tình dục, ma túy, cờ bạc, giao tiếp giữa người dùng, chia sẻ vị trí và mua hàng |
| Đối tượng mục tiêu | Từ 18 tuổi, hoặc từ 13 tuổi trở lên. Không chọn nhóm dưới 13 tuổi, vì khi đó phải theo thêm chính sách dành cho gia đình |
| Mã nhận dạng cho quảng cáo | Không sử dụng |
| Ứng dụng tin tức, sức khỏe, tài chính, của chính phủ | Không |

## 6. Ghi chú phát hành cho bản 1.0.0

```notes
Bản đầu tiên: mở và giải nén RAR, ZIP, 7z, TAR và GZ, kể cả file có mật khẩu.
```

## 7. Trước khi bấm gửi duyệt

- [ ] Sao lưu `android/upload-keystore.jks` và `android/key.properties`
- [ ] Cài và thử `giai-nen-arm64.apk` trên điện thoại thật
- [ ] Đăng trang chính sách và mở thử đường dẫn ở cửa sổ ẩn danh
- [ ] Tải `giai-nen-1.0.0.aab` lên kênh thử nghiệm trước, rồi mới phát hành chính thức

## Nguồn

- [Yêu cầu về hình ảnh](https://support.google.com/googleplay/android-developer/answer/9866151?hl=vi)
- [Chính sách dữ liệu người dùng](https://support.google.com/googleplay/android-developer/answer/10144311?hl=vi)
- [An toàn dữ liệu](https://support.google.com/googleplay/android-developer/answer/10787469?hl=vi)
- [Khai báo dịch vụ chạy nền](https://support.google.com/googleplay/android-developer/answer/13392821?hl=vi)
