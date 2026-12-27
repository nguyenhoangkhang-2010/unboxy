# Unboxy

App Flutter giải nén file trên Android (8.0 trở lên) và iOS (14 trở lên).

| Định dạng | Bộ giải nén | Ghi chú |
| --- | --- | --- |
| RAR4, RAR5 | UnRAR chính thức (C++ qua FFI) | Mật khẩu, tên file mã hóa, solid, nhiều phần |
| ZIP | `koni_archive` | Mật khẩu ZipCrypto và AES |
| 7z | `koni_archive` | Mật khẩu. Mỗi khối nén tối đa 512 MB. Chưa có BCJ2, PPMd, BZip2 |
| TAR, GZ, TAR.GZ | `koni_archive`, zlib | |

Chưa hỗ trợ: ZIP và 7z chia nhiều phần (`.z01`, `.7z.001`), `.xz`, `.bz2`, `.zst`.

Trên Android, có thể mở hoặc chia sẻ file nén từ app khác (Zalo, Files…) thẳng
vào app. iOS chưa có phần này.

Trên Android, khi được phép truy cập mọi file, Trang chủ liệt kê file nén có sẵn
trong máy và mở thẳng file gốc. Kết quả lưu vào `Documents/Unboxy` nên gỡ app
không mất; kết quả cũ trong vùng riêng được tự chuyển sang. Không cho phép thì
app vẫn chạy như trước với nút tự chọn file. Google Play xét duyệt rất chặt quyền
`MANAGE_EXTERNAL_STORAGE`, cần nhớ nếu sau này muốn đăng lên.

Khi đang giải nén trên Android, app chạy một dịch vụ nền loại `dataSync` kèm
thông báo tiến độ (`ExtractionService.kt`), nên rời app hay tắt màn hình vẫn
chạy tiếp. Xong hoặc lỗi lúc app không ở trên màn hình thì có thông báo kết quả.
Android 15 trở lên giới hạn 6 giờ mỗi ngày. Khi đưa lên Google Play
phải khai báo lý do dùng loại dịch vụ này trong Play Console.

## Chạy

```
flutter pub get
flutter test
flutter run
```

Trên Windows, đặt dự án ở đường dẫn ngắn (ví dụ `C:\dev\unzipper`): trình biên
dịch C++ báo lỗi "Cannot open compiler generated file" nếu đường dẫn quá dài.
Bản iOS phải build trên máy Mac có Xcode.

Không có máy Mac thì dùng GitHub: đẩy dự án lên, vào Actions > iOS > Run workflow
(`.github/workflows/ios.yml`). Kết quả gồm ảnh chụp trên iPhone ảo và một file IPA
chưa ký; phải ký bằng tài khoản Apple mới cài được lên iPhone.

Test trên máy ảo hoặc điện thoại: `flutter test integration_test`.

## Kiểm tra và tạo APK trên GitHub

Mỗi lần push, `.github/workflows/ci.yml` phân tích code, chạy test và build thử bản
Android. Kết quả nằm ở trang Actions.

Đẩy một tag phiên bản thì `release.yml` kiểm tra lại, tạo APK đã ký cho điện thoại
arm64 rồi đưa lên trang Releases:

1. Sửa `version` trong `pubspec.yaml` (tăng cả số sau dấu `+`) và `appVersion` trong
   `lib/settings.dart`, commit, gộp vào `main`.
2. `git tag v1.1.0`, rồi `git push origin v1.1.0`. Tag phải khớp với `version`.

Trước lần đầu, thêm hai secret ở Settings > Secrets and variables > Actions:

- `ANDROID_KEYSTORE_BASE64`: file `android/upload-keystore.jks` đổi sang base64.
- `ANDROID_KEY_PROPERTIES`: toàn bộ nội dung `android/key.properties`.

## Phát hành lên Google Play

Tên gói là `com.unboxy.app`, không đổi được sau lần tải lên đầu tiên.

```
flutter build appbundle --release
```

File cần tải lên: `build/app/outputs/bundle/release/app-release.aab`. Mỗi lần
tải lên phải tăng số sau dấu `+` ở dòng `version` trong `pubspec.yaml`.

Khóa ký gồm `android/upload-keystore.jks` và `android/key.properties` (chứa mật
khẩu). Cả hai không được đưa vào git hay gửi cho ai. Sao lưu cả hai: thiếu một
file là không ký được bản cập nhật.

Icon sinh bằng `python tool/make_icon.py <đường dẫn chrome>`; ảnh cho trang cửa
hàng là `store/icon-512.png`. Nội dung trang Play nằm trong `store/`.

Sửa chính sách riêng tư ở `assets/privacy_vi.txt`, rồi chạy
`python tool/make_privacy_page.py` để cập nhật trang web.

## Cấu trúc

- `lib/archive/archive_service.dart`: chạy giải nén trong isolate, tiến độ, hủy.
- `lib/archive/rar_engine.dart`, `koni_engine.dart`: hai bộ giải nén.
- `lib/archive/output.dart`: làm sạch đường dẫn trong file nén rồi ghi ra đĩa.
- `lib/library.dart`: nơi lưu kết quả. `lib/library_store.dart`: danh sách dùng chung.
- `lib/device_storage.dart`: quyền xem bộ nhớ. `lib/device_archives.dart`: tìm file nén.
- `lib/l10n.dart`: tên app và chữ hai ngôn ngữ, viết `tr('English', 'Tiếng Việt')`.
- `lib/settings.dart`: lựa chọn của người dùng và số phiên bản (sửa cùng `pubspec.yaml`).
- `lib/screens/shell.dart`: khung ba trang (Trang chủ, Thư viện, Cài đặt).
- `shaders/glass.frag`, `lib/ui/glass.dart`: kính lỏng. Máy không chạy được shader thì
  dùng kính mờ thường; người dùng tắt được trong Cài đặt.
- `lib/ui/`: màu, chiếc hộp hoạt hình (`box_view.dart`), nút và khung màn hình chung.
- `android/.../MainActivity.kt`: quyền, chép thư mục ra, mở file, nhận file từ app khác.

## Giấy phép

Mã nguồn UnRAR được dùng miễn phí để đọc RAR, nhưng không được dùng để làm phần
mềm tạo file RAR. Nội dung giấy phép nằm ở trang Cài đặt của app.
