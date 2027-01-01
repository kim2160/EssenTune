# EssenTune의 Betaflight 버전별 지원 범위

**EssenTune V1.2 Beta 2**는 [ESSENTUNE.lua 한 파일](../dist/ESSENTUNE.lua)에서 MSP API 1.46~1.49를 자동으로 인식합니다. 홈의 **Status**에서 도구 버전과 연결한 FC 펌웨어, MSP API를 확인할 수 있습니다. MSP API 번호는 조종기와 FC가 주고받는 데이터 형식의 버전입니다. 화면에 표시되는 EssenTune 버전이나 FC의 펌웨어 버전과 별개입니다.

2026년 12월 29일 기준으로 Betaflight의 [태그 목록](https://github.com/betaflight/betaflight/tags)에서 RC를 제외한 15개 태그의 `src/main/msp/msp_protocol.h`를 확인했습니다. [공식 릴리스](https://github.com/betaflight/betaflight/releases)와 개발 브랜치는 구분했습니다. 각 행의 API 번호는 해당 계열의 버전 선언으로 연결됩니다.

| MSP API | FC 펌웨어 태그 | 시험한 모의 FC | V1.2 Beta 2의 주요 처리 |
|---|---|---|---|
| [1.46](https://github.com/betaflight/betaflight/blob/4.5.5/src/main/msp/msp_protocol.h#L64-L65) | 4.5.0~4.5.5 | 4.5.1 | 기존 D max / D min, 23바이트 Rates |
| [1.47](https://github.com/betaflight/betaflight/blob/2025.12.5/src/main/msp/msp_protocol.h#L61-L62) | 2025.12.1~2025.12.5 | 2025.12.5 | 날짜 형식의 버전, D와 D max, Failsafe 시간, Rates, OSD, 수신기, GPS |
| [1.48](https://github.com/betaflight/betaflight/blob/2026.6.2/src/main/msp/msp_protocol.h#L61-L62) | 2026.6.1, 2026.6.2 | 2026.6.2 | 배터리 프로필, RPM 필터, 위치 제어 PID |
| [1.49](https://github.com/betaflight/betaflight/blob/2026.12.2/src/main/msp/msp_protocol.h#L61-L62) | 2026.12.1, 2026.12.2 | 2026.12.2 | GPS Yaw P 제거, SET 검증 조건, [26.12 세부 검토](compatibility-2026-12.ko.md) |
| [1.50](https://github.com/betaflight/betaflight/blob/59581ed331be83b4c0721120a2615ea51fa48ecf/src/main/msp/msp_protocol.h#L61-L62) | [2027.6 개발 소스](https://github.com/betaflight/betaflight/blob/59581ed331be83b4c0721120a2615ea51fa48ecf/src/main/build/version.h#L31-L36) | 차단 | 조사 당시 커밋에 한해 비교. 정식 릴리스 때 재검증 필요 |

태그 수는 다운로드 가능한 정식 배포본 수와 다를 수 있습니다. 예를 들어 [2025.12.3 소스 태그](https://github.com/betaflight/betaflight/tree/2025.12.3)는 존재하지만 조사 시점의 GitHub Releases API에서 일반 배포 항목으로 확인되지 않았습니다. 개발 빌드나 제조사 수정 펌웨어는 같은 API 번호를 사용해도 별도 검증이 필요합니다.

| T22 · Status에서 확인한 버전 | T22 · API 1.49 PID 조절 |
|:---:|:---:|
| ![V1.2 Beta 2, BF 2026.12.2, API 1.49](screenshots/status-api49.png) | ![D와 D max를 표시하는 PID 화면](screenshots/pids-api49.png) |

## 펌웨어별 설정 처리

각 열은 해당 태그의 공식 MSP 구현으로 연결됩니다. 숫자는 일반 MSP 응답의 데이터 길이(바이트)입니다. `n`은 STATUS_EX의 비행 모드 확장 길이입니다. OSD는 항목 수와 통계·타이머 수에 따라 전체 길이가 달라집니다.

| 메뉴 · MSP | [4.5.1](https://github.com/betaflight/betaflight/blob/4.5.1/src/main/msp/msp.c) | [2025.12.5](https://github.com/betaflight/betaflight/blob/2025.12.5/src/main/msp/msp.c) | [2026.6.2](https://github.com/betaflight/betaflight/blob/2026.6.2/src/main/msp/msp.c) | [2026.12.2](https://github.com/betaflight/betaflight/blob/2026.12.2/src/main/msp/msp.c) |
|---|---|---|---|---|
| FC 버전 · 3 | 3 | 연도·월·패치와 문자열 | 동일 | 동일 |
| 상태·프로필 · 150 | 24+n | 25+n | 27+n | 27+n |
| Rates · 111 | 23 | 24 | 24 | 24 |
| Filters · 92 | 49 | 49 | 56 | 56 |
| Receiver · 44 | 38 | 39 | 39 | 39 |
| OSD · 84 | 기존 형식 | 경보 2바이트 추가 | 추가 형식 | 추가 형식 |
| 기본 PID / 고급 PID · 112 / 94 | 15 / 61, D max / D min | 15 / 61, 기본 D / D max | 기본 D / D max | 기본 D / D max |
| Tuning · 140 | 53, D min 비율 | 53, D max 게인 | 동일 | 동일 |
| Battery · 32 | 13, 공통 | 13, 공통 | 13, 활성 배터리 프로필 | 동일 |
| VBAT Scale · 56 | 센서 수에 따라 가변, 공통 | 동일 | 동일 | 동일 |
| Failsafe · 75 | 8, 착륙 제한 0.1초 단위 | 8, 1초 단위 | 동일 | 동일 |
| GPS Rescue · 135 | 26, 전용 설정 | 26, 공용 스로틀 | 26, 공용 스로틀·기울기 | 동일 |
| GPS PIDs · 136 | 14, 스로틀·속도·요 | 14, 고도·속도·요 | 14, 고도·위치·요 | 14, 고도·위치, 요 폐기 |
| VTX · 88 | 15 | 15 | 15 | 15 |

- **같은 길이의 응답도 구분해야 합니다.** Failsafe 착륙 제한값 10을 [4.5.1](https://github.com/betaflight/betaflight/blob/4.5.1/src/main/flight/failsafe.c#L299)은 1초로, [2025.12.5](https://github.com/betaflight/betaflight/blob/2025.12.5/src/main/flight/failsafe.c#L323)는 10초로 처리합니다. 다른 지연 항목의 단위까지 일괄 변경하면 안 됩니다.
- **저장 전후 검사를 버전별로 분리합니다.** 1.47부터는 [D max가 0이거나 기본 D 이상인지](https://github.com/betaflight/betaflight/blob/2025.12.5/src/main/config/config.c#L265-L268) 확인하고, [스로틀 곡선](https://github.com/betaflight/betaflight/blob/2025.12.5/src/main/fc/rc.c#L824-L862)에 호버 값을 반영합니다. Receiver의 27번째 값은 FF에서 스로틀 차단 주파수로 바뀌며, UID와 모델 ID를 쓰기 대상에서 제외합니다.
- **저장 시점에 다시 검사합니다.** API·BTFL 식별자·펌웨어와 UID를 읽고, PID와 Rate 프로필이 그대로인지 확인합니다. 1.48부터 [배터리 프로필](https://github.com/betaflight/betaflight/blob/2026.6.2/src/main/msp/msp.c#L1168-L1222)도 확인합니다. 다른 클라이언트가 수정한 값이 있으면 다시 읽도록 안내합니다.
- **VBAT Scale은 모든 배터리 프로필에 적용됩니다.** Battery를 열 때 전압 측정 방식이 ADC이면 [MSP 56으로 센서 목록](https://github.com/betaflight/betaflight/blob/2026.12.2/src/main/msp/msp.c#L937-L954)을 읽고 ID 10, 형식 0인 센서를 확인합니다. 유효한 항목이 없으면 기존 전압·용량 네 항목만 표시합니다. 보정값을 바꿀 때는 [MSP 57](https://github.com/betaflight/betaflight/blob/2026.12.2/src/main/msp/msp.c#L4794-L4817)로 기존 분압 설정을 유지한 채 전압 보정값을 전송합니다. 셀 전압이나 용량까지 함께 바꾸면 MSP 33과 57을 차례로 전송하고 EEPROM_WRITE 한 번 뒤 두 설정을 다시 읽습니다.
- **저장할 수 없는 값이 있습니다.** 1.49에서 AP hover가 Auto인 경우 [FC가 0을 2로 변경하기 때문에](https://github.com/betaflight/betaflight/blob/2026.12.2/src/main/msp/msp.c#L3327-L3335) GPS Rescue 저장을 차단합니다. 고정익 전용 기능과 HD OSD 위치 편집은 지원 범위 밖입니다.

## 검증한 범위

[기종별 시험 결과](../dist/EssenTune-firmware-tests.json) · [검증 방법](testing.md) · [모의 FC 데이터](../ports/firmware_fixture.lua)

- EdgeTX 2.12.6 PC 시뮬레이터 10종에서 FM 센서가 있는 경우와 없는 경우 모두 같은 기체 UID를 유지한 채 네 펌웨어를 순서대로 연결했습니다. 매번 도구를 재실행하지 않고 연결을 끊었다가 다시 연결했습니다. 각 조건에서 12개 메뉴의 값을 변경하고 SET, EEPROM_WRITE, 재조회 결과를 확인했습니다. PIDs 화면의 기본·고급 PID는 별도 명령입니다.
- **Original, Previous, Custom 1~3**을 각각 복구하고, 가상 SD의 백업 키·체크섬·설정 데이터도 독립적으로 검사했습니다. UID, 패치를 포함한 펌웨어 버전, PID·Rate 프로필 및 지원 기체의 배터리 프로필별로 구분합니다. [전체 설정 복구 시험](../ports/restore_all.lua)은 편집 가능한 13개 그룹과 OSD 18개 항목, VTX 밴드·출력 대조, 프로필 전환을 검사합니다. 다른 버전으로 변환하거나 FC 전체를 복제하는 기능은 없습니다.
- [메뉴 조작](../ports/version_controls.lua)은 4개 API × 10개 시뮬레이터 × 14개 테마, 총 560개 조합에서 휠과 버튼으로 확인했습니다. 터치를 지원하는 504개 조합은 터치도 확인했습니다. 모든 테마에서 편집과 취소를 검증했고, 버전별 저장·복구 시험은 기본 테마에서 진행했습니다.
- [전압 보정 시험](../ports/scale_check.py)은 10개 기종 × 4개 API × FM 유무 80개 조합에서 보정값 단독 저장, 배터리 설정과 동시 저장, 센서 누락과 순서 변경, 편집 도중 다른 설정 변경, 저장 후 재조회 불일치를 확인합니다.
- [오류 시험](../ports/versions.lua)에서 잘린 응답, 다른 펌웨어·UID, 활성 프로필 교체, ARM과 페일세이프, 지원 범위 밖의 API를 넣고 쓰기가 발생하지 않는지 확인했습니다. 입력 데이터와 화면이 맞는지도 [배포 파일과 시험용 파일을 비교](../ports/multiversion.py)했습니다.
- 실물 조종기와 무선 링크, FC 펌웨어 실행 및 전원 재인가 후 플래시 저장은 검증하지 않았습니다. 실기 확인 전 프로펠러를 분리하고 Betaflight Configurator로 전체 설정을 백업하세요.

## T22 메뉴 로딩 시간

[모의 기체 네 종류](../ports/latency.lua)에 같은 조작을 재생했습니다. 50ms마다 실행하며 최초 연결은 초기화부터 홈 동기화 완료까지, 메뉴는 ENT 입력부터 편집이 가능해질 때까지입니다. 아래 수치는 [시험 스크립트](../ports/latency.py)의 가상 시계 기준이며 실제 전파 환경이나 SD 속도를 반영하지 않습니다.

| 구간 | 최적화 전 | V1.2 Beta 2 | 응답마다 100ms 지연 시 전 → 후 |
|---|---:|---:|---:|
| 첫 동기화, FM | 1.70~1.80초 | 1.60~1.70초 | 3.80~3.90 → 3.60~3.70초 |
| 첫 동기화, NO FM | 2.35~2.45초 | 2.20~2.30초 | 4.95~5.05 → 4.70~4.80초 |
| Profiles | 0.15초 | 0.05초 | 0.35 → 0.15초 |
| Rates, Tuning, GPS Rescue, GPS PIDs, Failsafe, Receiver | 0.20초 | 0.10초 | 0.50 → 0.30초 |
| Battery, ADC 전압 보정 포함 | 0.20초 | 0.15초 | 0.50 → 0.45초 |
| Filters | 0.20~0.25초 | 0.10~0.15초 | 0.50~0.55 → 0.30~0.35초 |
| VTX | 0.25초 | 0.15초 | 0.65 → 0.45초 |
| PIDs | 0.30초 | 0.20초 | 0.70 → 0.50초 |
| OSD | 0.35~0.40초 | 0.25~0.30초 | 0.65~0.70 → 0.45~0.50초 |
| Rates 저장, FM | 3.00~3.05초 | 3.80~3.90초 | 4.80~4.85 → 6.90~7.00초 |
| Rates 저장, NO FM | 3.10~3.15초 | 3.80~3.90초 | 5.20~5.25 → 7.00~7.10초 |

첫 연결 때 첫 홈의 설정 7개 블록과 VTX 밴드 이름을 미리 읽습니다. 밴드가 5개인 시험 기체의 기본 조건에서는 FM 20회, NO FM 23회를 요청했습니다. VTX 이름은 밴드 번호별로 한 번씩 읽어야 합니다. 두 번째 홈의 메뉴 5개는 열 때 읽습니다. 전압 보정 조회도 Battery를 열 때만 실행해 초기 동기화 요청 수는 그대로입니다. 기체를 끄면 연결 정보와 미리 읽은 값이 사라집니다.

메뉴를 열 때 조작과 같은 프레임에 첫 요청을 전송합니다. [Betaflight의 MSP 230](https://github.com/betaflight/betaflight/blob/2026.12.2/src/main/msp/msp.c#L2583-L2615)으로 기체 UID(160)와 상태(150)를 한 번에 받습니다. FC가 이 명령을 명시적으로 거절하면 두 요청으로 돌아갑니다. 응답이 늦거나 형식이 잘못되면 편집을 잠급니다. 큰 응답을 기다릴 때는 상태를 추가로 확인할 수 있습니다.

캐시는 미리보기에만 씁니다. 편집 기준인 Orig는 기체에서 새로 읽고, 저장 직전에는 별도 명령으로 신원·버전·비행 상태·설정 변경 여부를 재확인합니다. 보호 백업을 위해 저장할 때마다 기체에서 지원하는 최대 13개 설정 그룹과 VTX 밴드·출력 정보를 읽어 저장 시간이 늘었습니다. FC 저장 후 1.5초 대기와 재조회는 유지했습니다.

FM 유무와 관계없이 SD 백업이 끝난 뒤 첫 설정 명령을 보내기 전에 기체 UID와 비행 상태, 활성 프로필을 다시 확인합니다. 마지막 조각까지 전송한 뒤에는 응답을 기다리며 같은 명령을 다시 보내지 않습니다. [저장 지연 시험](../ports/save_timing.lua)에서는 응답을 0.95초 늦춘 경우와 완전히 유실한 경우를 따로 검사합니다.
