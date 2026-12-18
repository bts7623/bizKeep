# 스토어 스크린샷 업로드 (fastlane deliver)
- 키: tools/asc_key.json (git 제외; ASC API 키 "ci", key_id AGC39NPFUQ, 앱 관리 권한)
- 스크린샷: tools/store/<app>/screenshots/ko/*.png — 1179×2556 (ASC "Dynamic Island 지원 iPhone" 슬롯). 파일명 순서대로 올라감
- 실행(맥): cd tools/store/<app> && fastlane deliver --api_key_path ../../asc_key.json --app_version 1.0 --screenshots_path ./screenshots --skip_metadata --skip_binary_upload --skip_app_version_update --overwrite_screenshots --force --run_precheck_before_submit false
- 두 앱 모두 iPhone 전용(TARGETED_DEVICE_FAMILY=1) — iPad 스크린샷 요구 회피
