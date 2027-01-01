# EssenTune과 Betaflight 공식 TX Lua의 기능 비교

**EssenTune V1.2 Beta 2**에서는 두 번째 홈에서 **GPS Rescue, GPS PIDs, Battery, Failsafe, Receiver**를 열 수 있습니다. 첫 번째 홈의 **Rates**에서 레이트 방식을 바꾸고, **OSD**에서 표시 항목의 위치를 조절할 수 있습니다. **System / Motor**와 **Trim Accelerometer**는 지원하지 않습니다.

[Betaflight TX Lua Scripts 1.8.0][release]에서 Betaflight 4.5.x(MSP API 1.46)에 해당하는 [설정 페이지 17개][pages]를 비교했습니다. 아래 표는 API 1.46 기준입니다. [1.47~1.49에서 달라진 항목](msp-versions.ko.md)은 별도로 정리했습니다. 여러 공식 페이지를 한 화면에 통합한 경우에도 공식 페이지 단위로 집계했습니다.

| 기준 | 주요 설정 지원 | 일부 지원 | 미지원 |
|---|---:|---:|---:|
| V1.1 작업 전 | 5 | 5 | 7 |
| V1.1 · V1.2 Beta 2 | 10 | 5 | 2 |

공식 도구는 [FC 펌웨어의 빌드 옵션][options]에 따라 GPS 관련 두 페이지, VTX, SD OSD를 표시합니다. 실제 기체에서 열리는 페이지 수는 달라질 수 있습니다.

## 두 번째 홈에 추가한 5개 페이지

| 공식 페이지 | EssenTune에서 조절하는 항목 |
|---|---|
| [GPS Rescue][rescue] | 최소 위성 수, 최대 기울기, 복귀 고도, 하강 시작 거리, 지상 속도, 상승·하강 속도, 고도 모드, 스로틀 최소·호버·최대, 복귀 시작 최소 거리. **14개 중 12개를 편집**할 수 있고 안전 검사와 GPS 위치 확정 전 아밍 허용은 읽기 전용입니다. |
| [GPS PIDs][gpspids] | 스로틀 P·I·D, 속도 P·I·D, 요(Yaw) P |
| [Battery][battery] | 셀당 최소·최대·경고 전압, 배터리 용량 |
| [Failsafe][failsafe] | 스위치 동작, 2단계 절차(Land·Drop·GPS Rescue), 진입 대기 시간, 저스로틀 지연, 착륙 스로틀, 모터 정지 지연 |
| [Receiver][rx] | 스틱 하한·중앙·상한, 카메라 각도, RC 스무딩 모드, 목표값과 피드포워드의 차단 주파수, 목표값 자동 스무딩 계수 |

**GPS Rescue와 Failsafe는 별도 설정입니다.** 전자는 복귀 동작을, 후자는 신호를 잃었을 때의 2단계 절차를 정합니다. 공식 Lua의 `Initial Altitude`는 [Betaflight 4.5.1의 복귀 고도][msp]에 해당합니다. 별도의 초기 상승 높이(`initialClimbM`)는 공식 Lua의 편집 목록에 없습니다.

## 첫 번째 홈에서 일부 항목을 지원하는 4개 페이지

| 공식 페이지 | EssenTune에서 지원하는 항목 | 빠진 항목 |
|---|---|---|
| [PIDs 2][pid2] | 축별 FF와 D min, D min 게인·선행량 | FF 지터 감소, 부드러움, 평균화, 부스트, 최대 레이트 제한, 전환값 |
| [Advanced PIDs][advanced] | Angle/Horizon 각도 제한, I항 회전, Anti-gravity 게인, TPA 모드·비율·시작점 | Acro Trainer 각도 제한, 스로틀 부스트, Absolute Control, 모터 출력 제한, Dynamic Idle, 배터리 전압 강하 보상, 추력 선형화, Integrated Yaw, I Term Relax의 축·방식·차단 주파수 |
| [VTX Settings][vtx] | 밴드·채널·출력 단계·Pit Mode, 현재 주파수와 프로토콜 표시 | 주파수 직접 편집, 사용자 주파수 모드, [출력 단계별 이름][vtxtables] 표시 |
| [OSD Elements][osd] | SD OSD 18개 항목의 프로필별 표시 여부, 위치 미리보기 및 좌표 편집 | 공식 목록 77개 중 나머지 59개 항목 |

## 첫 번째 홈에서 주요 설정을 지원하는 6개 페이지

| 공식 페이지 | EssenTune에서 찾는 위치와 범위 |
|---|---|
| [Profiles][profiles] | **Profiles**에서 PID와 Rate 프로필을 한 번에 하나씩 변경합니다. Rate 선택 범위는 EssenTune이 1~4, 공식 Lua의 입력란이 1~6입니다. |
| [PIDs 1][pid1] | **PIDs → Gains**에서 롤·피치·요의 P, I, D max를 조절합니다. |
| [Rates][rates] | **Rates**에서 Betaflight, RaceFlight, KISS, Actual, Quick 중 하나를 선택하고 축별 계수와 스로틀 중간점·Expo·출력 제한을 조절합니다. |
| [Simplified Tuning][tuning] | **Tuning**에서 PID 조절 모드와 배율, 자이로·D항 필터 조절 모드와 배율을 변경합니다. |
| [Filters 1][filters1] | **Filters**에서 자이로·D항 저역 통과 필터, 동적 차단 주파수 범위, 노치 필터, 요 저역 통과 필터를 조절합니다. |
| [Filters 2][filters2] | **Filters**에서 RPM 고조파 수·최소 주파수와 동적 노치 개수·Q·주파수 범위를 조절합니다. FC가 해당 설정값을 제공할 때 표시됩니다. |

**레이트 방식 변경**을 확인하면 롤·피치·요 계수 9개에 새 방식의 [공식 TX Lua 기본값][ratetables]을 적용합니다. 스로틀 편집값은 유지됩니다. 저장 전에 처음 읽은 방식으로 다시 바꾸면 그때 기체에서 읽은 계수 9개로 돌아갑니다.

## 지원하지 않는 2개 페이지

| 공식 페이지 | 공식 도구에서 조절하는 항목 |
|---|---|
| [System / Motor][motor] | PID 루프 주기, ESC 프로토콜, 아이들 스로틀, 비동기 PWM 사용 여부와 주파수. 자이로 갱신 속도는 읽기 전용 |
| [Trim Accelerometer][trim] | 가속도계의 피치·롤 트림 |

## 설정 페이지 외 기능

- [공식 팝업 메뉴][popup]에는 페이지 저장·다시 읽기, FC 재부팅, 가속도계 보정, VTX 표·보드 정보 다운로드가 있습니다. EssenTune은 변경 검토 후 저장하고 메뉴를 다시 열 때 값을 재확인합니다. 나머지 네 작업을 실행하는 별도 메뉴는 없습니다. 가속도계 보정과 피치·롤 트림 조절은 서로 다른 작업입니다.
- 공식 소스의 [CMS 화면][cms]과 [백그라운드 시계 동기화·RSSI 전송][background]은 위 17개에 포함하지 않았습니다. EssenTune의 텔레메트리 화면은 수신값을 표시하며 이러한 기능을 수행하지 않습니다.

[release]: https://github.com/betaflight/betaflight-tx-lua-scripts/releases/tag/1.8.0
[pages]: https://github.com/betaflight/betaflight-tx-lua-scripts/blob/1.8.0/src/SCRIPTS/BF/pages.lua#L3-L69
[options]: https://github.com/betaflight/betaflight-tx-lua-scripts/blob/1.8.0/src/SCRIPTS/BF/features_info.lua#L24-L89
[rescue]: https://github.com/betaflight/betaflight-tx-lua-scripts/blob/1.8.0/src/SCRIPTS/BF/PAGES/rescue.lua#L14-L53
[gpspids]: https://github.com/betaflight/betaflight-tx-lua-scripts/blob/1.8.0/src/SCRIPTS/BF/PAGES/gpspids.lua#L14-L54
[failsafe]: https://github.com/betaflight/betaflight-tx-lua-scripts/blob/1.8.0/src/SCRIPTS/BF/PAGES/failsafe.lua#L14-L40
[motor]: https://github.com/betaflight/betaflight-tx-lua-scripts/blob/1.8.0/src/SCRIPTS/BF/PAGES/pwm.lua#L41-L65
[battery]: https://github.com/betaflight/betaflight-tx-lua-scripts/blob/1.8.0/src/SCRIPTS/BF/PAGES/battery.lua#L14-L26
[rx]: https://github.com/betaflight/betaflight-tx-lua-scripts/blob/1.8.0/src/SCRIPTS/BF/PAGES/rx.lua#L14-L44
[trim]: https://github.com/betaflight/betaflight-tx-lua-scripts/blob/1.8.0/src/SCRIPTS/BF/PAGES/acc_trim.lua#L14-L22
[msp]: https://github.com/betaflight/betaflight/blob/4.5.1/src/main/msp/msp.c#L1409-L1438
[pid2]: https://github.com/betaflight/betaflight-tx-lua-scripts/blob/1.8.0/src/SCRIPTS/BF/PAGES/pids2.lua#L20-L67
[advanced]: https://github.com/betaflight/betaflight-tx-lua-scripts/blob/1.8.0/src/SCRIPTS/BF/PAGES/pid_advanced.lua#L14-L89
[rates]: https://github.com/betaflight/betaflight-tx-lua-scripts/blob/1.8.0/src/SCRIPTS/BF/PAGES/rates.lua#L64-L137
[ratetables]: https://github.com/betaflight/betaflight-tx-lua-scripts/tree/1.8.0/src/SCRIPTS/BF/RATETABLES
[vtx]: https://github.com/betaflight/betaflight-tx-lua-scripts/blob/1.8.0/src/SCRIPTS/BF/PAGES/vtx.lua
[vtxtables]: https://github.com/betaflight/betaflight-tx-lua-scripts/blob/1.8.0/src/SCRIPTS/BF/vtx_tables.lua
[osd]: https://github.com/betaflight/betaflight-tx-lua-scripts/blob/1.8.0/src/SCRIPTS/BF/PAGES/pos_osd.lua#L12-L111
[profiles]: https://github.com/betaflight/betaflight-tx-lua-scripts/blob/1.8.0/src/SCRIPTS/BF/PAGES/profiles.lua#L14-L45
[pid1]: https://github.com/betaflight/betaflight-tx-lua-scripts/blob/1.8.0/src/SCRIPTS/BF/PAGES/pids1.lua#L22-L62
[tuning]: https://github.com/betaflight/betaflight-tx-lua-scripts/blob/1.8.0/src/SCRIPTS/BF/PAGES/simplified_tuning.lua#L14-L35
[filters1]: https://github.com/betaflight/betaflight-tx-lua-scripts/blob/1.8.0/src/SCRIPTS/BF/PAGES/filters1.lua#L29-L103
[filters2]: https://github.com/betaflight/betaflight-tx-lua-scripts/blob/1.8.0/src/SCRIPTS/BF/PAGES/filters2.lua#L14-L41
[popup]: https://github.com/betaflight/betaflight-tx-lua-scripts/blob/1.8.0/src/SCRIPTS/BF/ui.lua#L85-L100
[cms]: https://github.com/betaflight/betaflight-tx-lua-scripts/blob/1.8.0/src/SCRIPTS/BF/cms.lua
[background]: https://github.com/betaflight/betaflight-tx-lua-scripts/blob/1.8.0/src/SCRIPTS/BF/background.lua
