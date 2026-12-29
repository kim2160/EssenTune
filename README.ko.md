# EdgeTX Betaflight Tuner for Color LCDs

[English](README.md) · [릴리스](https://github.com/kim2160/edgetx_betaflight_tuner_colorlcd/releases) · [설치용 ZIP 다운로드](https://github.com/kim2160/edgetx_betaflight_tuner_colorlcd/releases/download/v0.1.0-beta.1/BF-Tuner.zip) · [TUNE.lua 다운로드](https://github.com/kim2160/edgetx_betaflight_tuner_colorlcd/releases/download/v0.1.0-beta.1/TUNE.lua) · [테마 14종](#테마-14종)

이 프로젝트는 [Betaflight 공식 TX Lua Scripts 1.8.0](https://github.com/betaflight/betaflight-tx-lua-scripts/releases/tag/1.8.0)의 설정 항목과 MSP 통신 방식을 출발점으로 삼았습니다. 컬러 조종기에서 세 축의 값을 한눈에 비교하고, 터치나 휠로 편집한 뒤 변경 전후를 확인할 수 있도록 화면과 조작 방식을 새로 설계했습니다. 14종 테마, 네 글자 로고, 기체별 백업과 복구, 아밍 시 읽기 전용 계기판을 하나의 Lua 도구에 담았습니다. Betaflight 및 EdgeTX와 독립적으로 개발한 커뮤니티 프로젝트입니다.

| V-Fin · 홈 | V-Fin · PID 변경 전후 |
|:---:|:---:|
| ![기체 상태와 설정 메뉴](docs/screenshots/home.png) | ![조절한 항목 옆에 표시된 원래 값](docs/screenshots/pids.png) |

**검증 범위는 EdgeTX 2.12.6의 기종별 PC 시뮬레이터와 모의 Betaflight 4.5.1 응답입니다.** 실물 조종기, RF 전송, FC 플래시 저장, 비행 환경은 검증하지 않았습니다. 프로펠러를 분리한 상태에서 작업하세요. 변경 전에 Betaflight Configurator로 전체 설정을 별도 보관하고 저장 후 재부팅해서 실제 설정을 확인하세요.

## 전 기종 통합 다운로드

설치용 ZIP과 단독 Lua에는 동일한 도구가 들어 있습니다. ZIP에는 읽기 전용 홈 위젯과 라이선스 문서도 포함돼 있습니다. 실행 시 EdgeTX 화면 크기를 읽어 레이아웃과 조작 방식을 자동으로 선택합니다.

| 기종 | EdgeTX 화면 | 조작 |
|---|---|---|
| FlySky ProArt PA01 | 320×240 | 휠·버튼 전용 |
| Jumper T22, T15, T15 H7, T15 Pro, RadioMaster TX15, GX15 | 480×320 | 터치·휠·버튼 |
| HelloRadioSky V15, RadioMaster TX16S 초대·Mark II | 480×272 | 터치·휠·버튼 |
| RadioMaster TX16S MK3 | 800×480 | 터치·휠·버튼 |

[화면 비교 파일](https://github.com/kim2160/edgetx_betaflight_tuner_colorlcd/raw/refs/heads/main/dist/BF-Tuner-Radios.html)을 내려받아 브라우저로 열면 해상도와 테마를 고르고 홈, 편집, 백업, 비행 상태와 오류를 확인할 수 있습니다. 캡처를 바꾸며 보는 오프라인 파일입니다. [한 장으로 보기](dist/BF-Tuner-Radios.png)도 제공합니다.

[RadioMaster TX15](https://radiomasterrc.com/products/tx15-radio-controller-elrs-m2), [GX15](https://radiomasterrc.com/products/gx15-radio-controller), [Jumper T15](https://www.jumper-rc.com/transmitters/t15/)는 T22와 같은 화면 구성을 사용합니다. [V15의 4.3인치 패널](https://www.rotorama.com/product/helloradio-v15)은 [EdgeTX 기준 480×272](https://github.com/EdgeTX/edgetx/blob/d218bfefc2f8ab84aba8577e58529126fe724fa5/radio/src/targets/hrs/v15/hal.h#L599-L603)입니다. [TX16S Mark II](https://radiomasterrc.com/products/tx16s-mark-ii-radio-controller)와 [MK3](https://radiomasterrc.com/collections/radio-controller/products/tx16s-mk3-radio-controller)는 세대에 따라 표시 크기와 터치 좌표를 자동 조정합니다.

## 설치

1. 통합 ZIP을 풀어 `SCRIPTS`와 `WIDGETS` 폴더를 조종기의 활성 저장소 루트에 병합합니다. Lua만 받았다면 `/SCRIPTS/TOOLS/`에 복사합니다. 이전 버전이 있다면 `TUNE.lua`라는 이름으로 기존 파일을 교체하세요. 두 사본을 동시에 두면 Tools 메뉴에 중복으로 나타납니다. [기존 백업과 스타일 파일](docs/testing.md#storage-compatibility)은 유지하세요.
2. Betaflight 4.5.x, MSP API 1.46, CRSF 텔레메트리와 MSP 전송을 지원하는 ELRS 또는 Crossfire 구성을 사용합니다. EdgeTX 모델의 Telemetry 메뉴에서 센서를 검색합니다. 특히 `FM`이 있어야 설정 메뉴로 전환됩니다.
3. SYS → Tools → **Betaflight Tuner**를 엽니다. 디스암 상태에서 도구가 [MSP_NAME](https://github.com/betaflight/betaflight/blob/4.5.1/src/main/msp/msp.c#L1154-L1161)으로 FC에 저장된 기체 이름을 읽습니다. 이름이 비어 있으면 [Betaflight OSD와 같은 표시 문구](https://github.com/betaflight/betaflight/blob/4.5.1/src/main/osd/osd_elements.c#L860-L868)인 `CRAFT_NAME`을 사용합니다. 이름 응답이 없을 때도 이 문구를 표시합니다. 기체에 이름을 써 넣지 않으며 백업은 FC UID로 구분합니다.
4. 비행 중 표시용 위젯이 필요하면 ZIP의 `WIDGETS` 폴더를 복사하고 EdgeTX 홈 화면에 **BF Telemetry**를 추가합니다. 이 위젯은 MSP 명령을 보내지 않으므로 조종기에 저장된 EdgeTX 모델명을 사용합니다. 큰 영역 또는 전체 화면을 권장합니다.

**비행 전에는 Tools에서 빠져나오세요.** [EdgeTX 독립 도구](https://github.com/EdgeTX/edgetx/blob/d218bfefc2f8ab84aba8577e58529126fe724fa5/radio/src/gui/colorlcd/standalone_lua.cpp#L141-L170)는 실행 중 다른 믹서·기능 Lua 스크립트와 홈 위젯 갱신을 일시 정지합니다. 비행용 표시가 필요하면 홈 위젯을 사용하세요.

### PA01에서 처음 연결하기

1. [PA01 설명서](https://static1.squarespace.com/static/5bc852d6b9144934c40d499c/t/68ede557c4c1d343370f97c9/1760421207184/PA01_user_manual-20250916-EN.pdf#page=25)에 따라 사용 중인 RF 모듈과 수신기가 ELRS로 연결되고 EdgeTX에서 CRSF로 인식되는지 확인합니다. 출고 시 AFHDS 3인 경우가 있습니다. AFHDS 3 전용 링크 또는 4-in-1 단독 구성에서는 이 도구로 FC를 설정할 수 없습니다. [ExpressLRS 조종기 안내](https://www.expresslrs.org/quick-start/transmitters/tx-prep/)를 참고하세요.
2. 프로펠러를 분리하고 기체를 디스암한 상태로 텔레메트리 센서를 검색합니다. `FM`에 현재 비행 모드가 들어오는지 확인합니다. Tools → **Betaflight Tuner**를 실행합니다. 기존 BF Tuner Demo는 오프라인 시안입니다.
3. 첫 시험에서는 Status에서 전압과 링크를 확인한 뒤 Back up에서 빈 Custom 슬롯에 저장합니다. Restore에서 해당 슬롯과 기체 UID 끝 8자리, 프로필 조합을 확인합니다. 홈 이동은 RTN입니다.
4. 값을 바꿀 때는 휠 클릭으로 편집에 들어가 휠로 변경한 후 클릭으로 초안에 반영합니다. 변경된 첫 그룹에서 PAGE− 또는 마지막 그룹에서 PAGE+로 Review에 바로 갈 수 있습니다. 휠만 사용해도 첫 항목의 이전 또는 마지막 항목의 다음에 Review가 있습니다. 기본 선택은 Cancel입니다. 검토 후 휠로 Save to FC 또는 Restore를 선택하고 클릭합니다. 여러 페이지면 Next로 끝까지 확인합니다.
5. 전원과 링크를 유지한 채 결과를 기다립니다. 재부팅 후 Configurator에서 확인합니다. 저장에 실패하거나 값이 일치하지 않으면 추가 변경과 비행을 중단하고 기체 설정을 확인하세요. 도구의 결과 표시만으로 비행 가능 여부를 판단할 수 없습니다.

## 조작

[테마 미리보기](https://github.com/kim2160/edgetx_betaflight_tuner_colorlcd/raw/refs/heads/main/dist/BF-Tuner-Preview.html)를 저장하고 브라우저로 열어 보세요. 홈의 톱니바퀴가 있는 기체명 버튼은 외관 설정을 엽니다. EXIT는 미리보기 안에서 도구의 종료를 재현하고, 다시 열기를 누르면 같은 테마로 돌아옵니다. 실제 조종기에서는 EXIT로 도구를 닫습니다.

14개 테마마다 42개 화면이 있습니다. 하단의 기능과 오류 예시는 현재 선택한 테마로 열립니다. 미리보기에서 12번 V-Fin을 고르거나 [V-Fin 주요 화면 6개](dist/BF-Tuner-V-Fin.png)를 한 장으로 볼 수 있습니다.

| 목적 | 터치 | 버튼과 휠 |
|---|---|---|
| 메뉴 열기 | 타일 탭 | 휠로 선택 후 ENT |
| 다음 테마 미리 보기 | 로고 탭 | PAGE + / − |
| 테마·로고 저장 | 홈의 기체명 탭 → 원하는 색과 글자 → Save | 홈에서 ENT 길게 → 휠로 항목 선택 → ENT → 휠로 조절 → ENT → Save |
| 설정 그룹 이동 | 상단 화살표 또는 빈 공간에서 스와이프 | PAGE + / − 또는 휠로 다음 항목 이동 |
| 값 변경 | 칸 선택 후 아래 − 또는 +, 슬라이더 드래그, 선택 버튼 탭 | 휠로 선택 → ENT → 휠로 변경 → ENT |
| 상세 편집 | 선택한 칸이나 하단 값 탭 → Done | ENT로 진입, PAGE로 10단계 조정, EXIT로 취소 |
| 한 항목 되돌리기 | 변경된 칸의 Orig 또는 하단 Orig 탭 | 해당 항목에서 ENT 길게 |
| 적용 | Review → 변경 전후 확인 → Save to FC | 첫 항목에서 휠 한 칸 이전 → ENT → 휠로 확인 선택 → ENT |
| 수동 백업 | Back up → Custom 1~3 → Back up 또는 Replace | 휠로 슬롯 선택 → ENT → 휠로 확인 선택 → ENT |
| 복구 | Restore → 저장된 슬롯 → 차이 확인 → Restore | 휠로 선택 → ENT → PAGE로 차이 확인 → 휠로 확인 선택 → ENT |
| 돌아가기 | Back, Cancel 또는 홈의 EXIT | EXIT |

`Orig`는 해당 편집 화면을 열 때 FC에서 읽은 원본입니다. 여러 번 조절해도 그대로 남습니다. 상세 편집기에서 Orig로 돌린 후에는 Done으로 초안에 반영합니다. 모든 변경을 되돌리면 저장 버튼이 비활성화됩니다. 설정을 저장하고 다시 열면 새로 읽은 값이 기준이 됩니다. 테마와 로고는 조종기 SD 카드의 `STYLE.TXT`에 따로 저장됩니다.

| Hot Pink · 회전 속도 미리보기 | Hot Pink · 저장 전 검토 |
|:---:|:---:|
| ![롤 스틱의 응답 곡선](docs/screenshots/rates.png) | ![세 항목의 원래 값과 변경한 값](docs/screenshots/review.png) |

## 테마 14종

홈에서 **기체 이름을 탭**하거나 **ENT를 길게 눌러** 외관 설정(Appearance)을 여세요. 테마를 고른 뒤 기본 로고 `ACRO` 대신 원하는 영문 대문자 **A~Z 네 글자**를 지정하고 **Save**를 선택하세요. 예를 들어 `WING`은 위에 **WI**, 아래에 **NG**로 표시됩니다. 조종기 화면의 로고만 바뀌고 기체에 저장된 이름은 유지됩니다.

아래는 테마마다 서로 다른 네 글자를 적용한 홈 화면입니다. [비교표 원본 보기](docs/screenshots/themes.png)

![14개 테마를 두 열로 비교한 T22 홈 화면. Pulse와 Swiss, Apex와 Orbit, Terrain과 Blueprint, Sorbet과 Alloy, Dusk와 Black Dial, Hot Pink와 V-Fin, Brick과 Violet Sync](docs/screenshots/themes.png)

## 메뉴별 범위

- **Status**는 디스암 상태에서도 전압, 전류, 사용량, 링크 품질, 고도, GPS 등 수신 정보를 읽기 전용으로 보여 줍니다. Back 또는 EXIT 키로 돌아옵니다. **Profiles**에서 PID와 Rate 중 한 프로필씩 바꿉니다.
- **PIDs**에서 상단 화살표나 PAGE로 Gains, Control, TPA를 전환합니다. Gains에서 Roll, Pitch, Yaw의 P, I, D max, D min, FF를 한 화면에서 비교합니다. 예전 More의 고급 설정은 Control과 TPA에 통합했습니다. PID와 Advanced PID 두 응답이 모두 필요합니다.
- **Rates**에는 현재 방식의 축별 계수와 스틱 입력에 따른 목표 회전 속도, 스로틀 미리보기가 있습니다. 실제 측정치는 아닙니다. Quick 모드에서 Expo가 0이 아니면 FC의 추가 플래그를 알 수 없어 해당 곡선을 생략합니다. 스로틀은 일반적인 Scale·Clip 적용 예시이며 RPM 리미터 등은 반영하지 않습니다.
- **Tuning** 슬라이더와 **Filters** 주파수는 FC 응답에 따라 표시합니다. 슬라이더 저장은 수동 튜닝과 충돌하는지 먼저 검사합니다. 자동 튜닝은 기존 PID와 필터를 다시 계산할 수 있습니다.
- **OSD**는 SD 방식의 18개 항목에 대한 프로필별 표시 여부를 한 번에 한 항목씩 변경합니다. 미니맵은 위치 참고용입니다. AUTO는 30×16 기준으로 NTSC 경계를 함께 표시합니다. HD와 화면 배치 편집은 지원하지 않습니다.
- **VTX**는 준비된 송신기와 VTX 테이블의 밴드·채널·출력 단계·피트 모드를 사용합니다. 출력 번호는 mW 단위가 아닙니다. 상단은 현재 FC 설정 주파수입니다. 변경 즉시 영상이 끊길 수 있습니다.

## 기체별 백업과 복구

![백업 선택, 복구 선택, 덮어쓰기 및 변경 검토](dist/BF-Tuner-Backups.png)

홈의 **SD backups**는 현재 기체에 사용 가능한 슬롯 수를 보여 줍니다. 이름이 같거나 비어 있어도 FC의 전체 UID, 펌웨어 버전, PID 및 Rate 프로필 조합별로 파일을 구분합니다. 상단의 FC 식별자는 확인하기 쉽도록 UID 끝 8자만 표시합니다.

| 슬롯 | 기록 시점 | 다시 저장할 때 |
|---|---|---|
| Original | 이 버전의 도구로 첫 FC 쓰기를 시도하기 직전 | 최초 값을 보존합니다. 사용자가 덮어쓸 수 없습니다. |
| Previous | FC 설정 저장 또는 복구를 실행하기 직전 | 직전 상태로 갱신합니다. Previous를 복구하면 두 상태가 서로 바뀝니다. |
| Custom 1, 2, 3 | Back up에서 사용자가 선택하고 확인한 시점 | 이미 저장된 슬롯은 Replace로 한 번 더 확인합니다. 이전 버전 백업은 Custom 1에서 읽습니다. |

**복구 범위는 PIDs, Advanced PID, Rates, Filters에서 이 도구가 편집할 수 있는 값입니다.** 슬라이더 위치, OSD, VTX, 프로필 선택과 나머지 FC 설정은 복구되지 않습니다. OSD, VTX나 프로필을 저장할 때도 그 시점의 튜닝 값으로 Previous가 갱신됩니다. 프로필 전환 직전 백업은 전환 전 조합에 속합니다. 오래 두고 싶은 설정은 Custom에 보관하세요.

- 연결하거나 편집 화면을 열기만 하면 자동 백업이 생성되지 않습니다. 확인 취소, 입력 오류, 차이가 없는 복구에서도 기존 백업을 유지합니다. 편집기의 `Orig`는 화면을 열 때 읽은 값이며 `Original`은 SD 카드에 보관한 첫 상태입니다. 기체 출고 설정과 다를 수 있습니다.
- 예를 들어 Roll P가 45일 때 50, 55 순서로 저장하면 Original은 45, Previous는 50이 됩니다. Original로 복구하면 Roll P가 45가 되고 Previous에 55가 남습니다.
- 백업 파일은 [SD 카드의 백업 폴더](docs/testing.md#storage-compatibility)에 저장됩니다. Original은 같은 내용을 두 사본에 기록합니다. 한 사본이 손상되면 정상 사본을 사용합니다. 두 사본을 모두 읽을 수 없으면 현재 값으로 대체하지 않고 FC 쓰기를 중단합니다. Previous와 Custom은 두 파일에 번갈아 기록하며 가장 최근의 정상 사본을 사용합니다.
- 다른 조종기로 옮길 때는 양쪽 백업 폴더를 먼저 PC에 보관하세요. 같은 기체·버전·프로필의 파일을 A와 B 모두 함께 옮깁니다. 양쪽에 같은 이름의 파일이 있으면 백업 이력이 서로 다를 수 있으므로 덮어쓰기에 주의하세요. `STYLE.TXT`는 외관 설정입니다.
- 자동 백업은 첫 변경 명령을 보내기 전에 기록하고 다시 읽어 확인합니다. 이후 통신이 끊기면 백업은 이미 갱신됐을 수 있습니다. FC에 변경 명령이 전달됐는지는 별도로 확인하세요. 수동 백업은 FC 설정을 변경하지 않습니다.

| Violet Sync · 백업 복구 | Violet Sync · 아밍 감지 시 화면 |
|:---:|:---:|
| ![다섯 개의 복구 슬롯](docs/screenshots/backups.png) | ![아밍을 감지한 뒤 표시되는 읽기 전용 계기판](docs/screenshots/telemetry.png) |

## 상태와 오류

![입력 오류, SD 카드 오류, 통신 시간 초과, FC 재조회 불일치](dist/BF-Tuner-Errors.png)

- **Check edits / SD backup failed**가 뜨면 이유를 확인하고 하단 버튼이나 ENT, EXIT로 돌아갑니다. 잘못된 입력이나 저장 전 SD 오류가 발생한 경우 편집 초안이 남습니다. 슬롯 목록의 Empty는 빈 슬롯이고 Check SD는 파일을 확인할 수 없는 상태입니다.
- **Action stopped**와 **No settings were sent**가 함께 표시되면 해당 작업에서 설정 변경 명령을 전송하지 않았습니다. 기체, 프로필, 통신 상태와 화면에 나온 원인을 확인하세요.
- **Check the aircraft / Interrupted write / Settings locked**가 표시되면 이미 일부 설정이 적용됐을 수 있습니다. 추가 쓰기는 도구를 닫을 때까지 차단됩니다. 실제 값을 Configurator에서 먼저 확인하세요.

- [Betaflight 4.5.1의 FM 표시](https://github.com/betaflight/betaflight/blob/4.5.1/src/main/telemetry/crsf.c#L367-L409)를 사용합니다. `AIR*`의 별표는 디스암, `AIR`는 아밍을 뜻합니다. 아밍·페일세이프·상태 불명·링크 단절 시 설정 화면을 숨기고 남은 요청을 중단합니다. 끊기거나 오래된 센서 값은 `--`로 표시합니다. 전압은 RxBt 수신값이며 셀 수는 추정하지 않습니다.
- 저장할 때는 UID와 MSP 상태, 활성 프로필, 원본을 재조회합니다. 기체에 도달한 SET 명령은 영구 저장 전에도 적용될 수 있습니다. 조종기의 안전 검사는 기체의 아밍을 물리적으로 막지 않습니다. **저장 중 전원과 링크를 유지하고 아밍하지 마세요.**
- 저장 확인에 실패하면 설정 작업을 잠급니다. 일부 값이 이미 반영됐을 수 있으므로 Configurator로 확인하세요. 성공 메시지는 [저장 요청과 FC 재조회](https://github.com/betaflight/betaflight/blob/4.5.1/src/main/msp/msp.c) 결과입니다. 전원 재인가 후의 플래시 유지까지 보증하지 않습니다.
- [SPI ELRS의 분할 응답 처리](https://github.com/betaflight/betaflight/blob/4.5.1/src/main/rx/expresslrs_telemetry.c#L285-L296)는 [UART CRSF](https://github.com/betaflight/betaflight/blob/4.5.1/src/main/telemetry/crsf.c#L852-L858)와 다릅니다. 일부 수신기에서 긴 PID Advanced·OSD 응답이 끝까지 오지 않으면 관련 메뉴와 백업은 중단됩니다. 쓰기 명령을 자동 재전송하지 않습니다.

## 설계와 재현

### 기종별 통합 검사

도구와 위젯, SD 설치용 ZIP 생성은 Python 3.12 표준 라이브러리만 사용합니다. 저장소 루트에서 `python build.py`를 실행하세요. 모델명과 해상도가 들어가는 긴 파일명도 필요하면 경로가 짧은 폴더에서 `python build.py --model-names`를 실행하세요.

시뮬레이터로 검사하려면 [Windows 테스트 환경 준비](docs/testing.md)를 먼저 따라주세요. 각 테스트는 독립된 가상 SD 카드를 사용합니다.

```powershell
python build.py
python ports/native.py --build t22 pa01 v15 tx16smk3 t15 gx15 tx16s tx15 t15pro t15h7
python ports/matrix.py
python ports/filters.py
python ports/transfer.py
.venv/Scripts/python.exe ports/gallery.py
```

[기종별 결과](dist/BF-Tuner-test-results.json)의 이름은 EdgeTX 빌드 대상입니다. TX16S 초대와 Mark II는 공통 `tx16s` 대상으로 검증합니다. 14개 테마마다 모의 FC의 98개 편집 항목을 휠과 버튼으로 변경·원복하고, MSP 쓰기 8종과 EEPROM 저장 요청, 재조회, 백업 5종의 복구를 검사합니다. 배포 ZIP 안의 Lua 원본으로도 저장과 복구를 반복하고 테스트용 코드가 노출된 버전과 주요 화면 9개의 픽셀을 비교합니다. 터치 기종은 실제 해상도 좌표로 탭·드래그·스와이프, 98개 항목, 대표 설정 21개의 저장과 버튼을 이용한 원복을 추가 검사합니다.

배포본 검사는 EdgeTX의 CRSF Lua 함수와 송수신 큐, 프레임 파서, 잘못된 CRC 거부를 거칩니다. 무선 구간과 FC는 모의 응답으로 대체합니다. 별도 `transfer.py` 검사는 빈 가상 SD에서 T22로 저장한 뒤 다른 9개 대상에 복사합니다. 이름이 같아도 UID가 다른 기체에는 쓰기가 없는지, 이름을 바꾼 동일 기체에서 Original과 Custom 3을 복구할 수 있는지, Original의 두 사본이 유지되는지 검사합니다.

[동적 필터 회귀 검사](ports/filters.py)는 자이로와 D-term의 동적 저역 통과 필터 최솟값과 최댓값을 모두 0으로 저장한 뒤 Original과 Previous를 차례로 복구합니다. 네 항목이 사라져 검증과 복구가 거절됐던 오류를 수정했으며, 10개 시뮬레이터에서 복구한 데이터를 바이트 단위로 비교합니다. 예시 값은 실제 비행에 적용할 권장 설정이 아닙니다.

### T22 상세 검사

[공식 TX Lua 1.8.0](https://github.com/betaflight/betaflight-tx-lua-scripts/tree/1.8.0/src/SCRIPTS/BF/PAGES)의 설정 중 일부를 구현했습니다. [Configurator PID Tuning](https://betaflight.com/docs/wiki/app/pid-tuning-tab), [OSD](https://betaflight.com/docs/wiki/app/osd-tab), [VTX](https://betaflight.com/docs/wiki/app/vtx-tab) 화면의 정보 구성을 참고했습니다.

저장소 루트에서 `python build.py`로 묶습니다. 기존 T22 PC 빌드가 있으면 `python tests/runner.py --all-themes`로 테마별로 별도의 가상 SD 카드를 사용해 검증하고 캡처합니다. 배포용 Lua와 테스트용 Lua의 화면을 테마마다 8개씩 비교합니다. 위젯은 `python tests/widget.py`로 검증합니다. PowerShell에서 `.\tests\display.ps1`을 실행한 다음 `python tests/gallery.py`로 화면 갤러리를 만듭니다. `node tests/gallery_test.js`는 모의 DOM에서 갤러리 동작을 확인합니다.

T22 시뮬레이터에서는 14개 테마의 홈과 슬롯 이동, 모의 기체의 편집 가능한 98개 항목에 대한 터치·버튼 변경과 원복을 검사합니다. 21개 대표 항목은 터치로 저장하고 버튼으로 다시 복원해 응답 바이트까지 비교합니다. 배포본 검사는 별도 테스트 함수를 삽입하지 않은 Lua에서 자동 백업과 복구, 세 수동 슬롯, 오류 표시와 아밍 전환을 실행합니다. HTML은 조작 흐름을 확인하는 캡처 모음으로 실제 설정이나 백업 파일을 변경하지 않습니다.

## 출처와 라이선스

Betaflight TX Lua Scripts, Cleanflight, Betaflight, EdgeTX 기여자들께 감사드립니다. 이 프로젝트는 [GNU GPL 3.0](LICENSE)으로 공개합니다. 원본 프로젝트, 참고한 소스와 변경 사항은 [NOTICE](NOTICE.md)에 정리했습니다.
