# ShiftCal — 교대근무 캘린더

교대 근무 일정을 손쉽게 관리하는 Flutter 캘린더 앱입니다.

---

## 앱 소개

ShiftCal은 다양한 교대 근무 패턴(2교대, 3교대, 4조 교대 등)을 지원하는 한국형 캘린더 앱입니다.  
근무 패턴을 등록하면 매달 일정이 자동으로 계산되며, 사진 스캔(OCR) 기능을 이용해 종이 근무표를 손쉽게 디지털화할 수 있습니다.

---

## 주요 기능

- **교대 패턴 관리**: 주간/야간/오후 근무 등 커스텀 근무 유형과 반복 패턴 등록
- **자동 캘린더 생성**: 등록된 패턴을 기반으로 월별 근무 일정 자동 계산
- **수동 편집**: 특정 날짜만 개별적으로 근무 유형 변경 가능
- **OCR 사진 스캔**: ML Kit을 활용하여 근무표 사진에서 일정 자동 인식
- **한국 공휴일 표시**: 설날·추석·법정 공휴일 자동 표시 (2024–2027)
- **근무 알림**: 교대 시작 전 로컬 푸시 알림 (시간 조정 가능)
- **다크 모드**: 시스템 설정 연동 또는 앱 내 수동 전환
- **통계**: 월별 근무 일수, 야간 근무 횟수, 다음 근무일/비번일 확인

---

## 개발 환경 요구사항

| 항목 | 최소 버전 |
|------|-----------|
| Flutter SDK | 3.10 이상 |
| Dart SDK | 3.0 이상 |
| Android SDK (compileSdk) | 34 |
| Android minSdk | 21 (Android 5.0 Lollipop) |
| iOS 배포 타겟 | 12.0 이상 |
| Xcode | 14 이상 (iOS 빌드 시) |

---

## 실행 방법

```bash
# 1. 저장소 클론
git clone https://github.com/your-org/shiftcal.git
cd shiftcal

# 2. 패키지 설치
flutter pub get

# 3. 기기/에뮬레이터에서 실행
flutter run

# 특정 기기 지정
flutter run -d android
flutter run -d ios
```

---

## 주요 패키지

| 패키지 | 용도 |
|--------|------|
| `provider` | 상태 관리 (ShiftProvider) |
| `table_calendar` | 월별 캘린더 위젯 |
| `google_mlkit_text_recognition` | 근무표 사진 OCR |
| `image_picker` | 카메라/갤러리 이미지 선택 |
| `flutter_local_notifications` | 교대 근무 알림 |
| `shared_preferences` | 로컬 데이터 영속화 |
| `uuid` | 모델 고유 ID 생성 |
| `intl` | 날짜 포맷 및 한국어 로케일 |

---

## 빌드 방법

### Android APK (릴리스)

```bash
flutter build apk --release
# 결과물: build/app/outputs/flutter-apk/app-release.apk
```

### Android App Bundle (Google Play 배포용)

```bash
flutter build appbundle --release
# 결과물: build/app/outputs/bundle/release/app-release.aab
```

### iOS (Xcode 필요)

```bash
flutter build ios --release
# 이후 Xcode에서 Archive → Distribute App
```

---

## 프로젝트 구조

```
lib/
├── main.dart                   # 앱 진입점
├── models/
│   ├── shift_type.dart         # 근무 유형 모델
│   ├── shift_pattern.dart      # 교대 패턴 모델
│   └── shift_entry.dart        # 수동 편집 항목 모델
├── providers/
│   └── shift_provider.dart     # 앱 상태 관리 (ChangeNotifier)
├── services/
│   ├── storage_service.dart    # SharedPreferences 영속화
│   ├── notification_service.dart # 로컬 알림 스케줄링
│   └── ocr_service.dart        # ML Kit OCR 처리
├── screens/
│   ├── home_screen.dart        # 메인 화면
│   ├── pattern_screen.dart     # 교대 패턴 관리
│   ├── settings_screen.dart    # 앱 설정
│   └── photo_scan_screen.dart  # OCR 사진 스캔
├── widgets/
│   ├── calendar_widget.dart    # table_calendar 래퍼
│   ├── shift_chip.dart         # 근무 유형 칩 위젯
│   └── pattern_editor.dart     # 패턴 편집기 위젯
└── utils/
    ├── constants.dart          # 앱 상수 및 기본값
    └── korean_holidays.dart    # 한국 공휴일 데이터
```

---

## 주의사항

- **ML Kit 모델 다운로드**: `AndroidManifest.xml`에 `com.google.mlkit.vision.DEPENDENCIES` 메타데이터가 설정되어 있으므로, OCR 모델이 앱 설치 시 자동으로 번들됩니다. 단, 첫 실행 시 Google Play 서비스가 모델을 완전히 초기화하는 데 수 초가 소요될 수 있습니다.
- **카메라 권한**: Android 13 이상에서 `POST_NOTIFICATIONS`, `READ_MEDIA_IMAGES` 권한이 런타임에 요청됩니다. 사용자가 권한을 거부하면 해당 기능이 비활성화됩니다.
- **정확한 알람 (SCHEDULE_EXACT_ALARM)**: Android 12(API 31) 이상에서는 시스템 설정 → 앱 → ShiftCal에서 "정확한 알람 허용"을 활성화해야 합니다.
- **공휴일 데이터**: 설날·추석은 2024–2027년까지 하드코딩되어 있습니다. 그 이후 연도의 음력 공휴일은 업데이트가 필요합니다.
- **iOS 권한**: `ios/Runner/Info.plist`에 `NSCameraUsageDescription`과 `NSPhotoLibraryUsageDescription`이 반드시 포함되어야 합니다.
