# EssenTune과 Betaflight 26.12 호환성

**EssenTune V1.2 Beta 2는 [Betaflight 2026.12.2][release]와 [MSP API 1.49][api]를 자동으로 인식합니다.** [버전 확인][guard]을 통과하면 Status에 FC 버전과 API 번호를 표시합니다. [버전별 검증 결과](msp-versions.ko.md)를 참고하세요.

## 4.5.1과 2026.12.2의 주요 차이

**같은 숫자라도 실제 동작이 달라질 수 있습니다.** 예를 들어 Failsafe의 두 번째 바이트가 `10`이면 자동 착륙 절차를 시작한 뒤 디스암까지의 제한 시간이 [4.5.1에서는 1초][old-failsafe], [2026.12.2에서는 10초][new-failsafe]입니다. 두 버전 모두 응답 길이는 8바이트입니다.

| 항목 | 2026.12.2에서 달라진 점 | V1.2 Beta 2 처리 방식 |
|---|---|---|
| [펌웨어 식별][version] | 버전 앞 세 값이 2000년 기준 연도·월·패치로 바뀌고 일반 MSP 응답에는 길이와 문자열이 붙습니다. | 버전 번호와 가변 길이 문자열을 구분해 읽습니다. |
| [비행 상태·프로필][status] | MSP 150 응답이 비행 모드 확장부를 제외하고 24바이트에서 27바이트로 늘었습니다. Rate 프로필 수, 배터리 프로필 수와 현재 번호가 추가됐습니다. | 아밍 상태와 프로필을 새 길이로 검증합니다. [배터리 설정][battery]을 읽고 저장할 때 같은 배터리 프로필인지 재확인합니다. |
| [PIDs][pid]·[Tuning][tuning] | 고급 PID에 있던 D min 자리가 D max로 바뀌고 튜닝 슬라이더의 D 관련 계수도 바뀌었습니다. | 기본 D와 D max의 표시 및 [검증 조건][d-check]을 변경합니다. D max는 꺼짐을 뜻하는 0이거나 기본 D 이상이어야 합니다. |
| [Rates][rates]·[Filters][filters] | Rates는 호버 스로틀이 추가돼 23→24바이트, Filters는 RPM 필터 감쇠 범위·Q·가중치가 추가돼 49→56바이트입니다. | 새 길이로 읽고 편집하지 않은 값도 저장 시 보존합니다. |
| [Receiver][rx] | 38→39바이트로 늘고 ELRS 모델 ID가 추가됐습니다. 기존 FF 차단 주파수 자리는 스로틀 차단 주파수입니다. | 항목과 단위를 다시 매핑하고 바인딩 UID와 모델 ID는 쓰기에서 제외합니다. |
| [GPS Rescue·GPS PIDs][gps] | 최대 기울기와 스로틀은 자동 비행 공용 설정입니다. 스로틀·속도 PID 자리가 고도·위치 PID로 바뀌고 Yaw P는 폐기됐습니다. | [공용 설정의 범위][ap]를 적용하고 영향을 받는 기능을 표시합니다. Yaw P 편집은 제외합니다. |
| [Failsafe][failsafe] | 착륙 제한 시간이 0.1초 단위에서 1초 단위로 바뀌었습니다. | 착륙 시간에만 새 단위와 [0~250초 범위][fs-limits]를 적용합니다. |
| [OSD][osd] | 일반 MSP 응답 끝에 RSSI dBm 경보값 2바이트가 추가됐습니다. [항목 수][items]는 펌웨어 빌드에 따라 달라집니다. | 실제 항목 수로 위치와 프로필의 시작점을 계산하고 새 응답 길이를 검증합니다. |

4.5.x에서 만든 설정 백업을 2026.12 기체에 그대로 복원할 수 없습니다. UID와 펌웨어 버전, PID·Rate 프로필 조합이 일치할 때만 복구할 수 있습니다. 배터리 프로필을 지원하는 기체에서는 해당 프로필도 일치해야 합니다.

**GPS Rescue 저장 제한**이 있습니다. AP hover가 Auto이면 FC가 [저장 과정에서 0을 2로 변경][gps]하므로 해당 메뉴의 저장을 차단합니다. 다른 설정을 저장할 때도 편집하지 않은 값이 FC에서 강제 변경될 수 있으면 확인 메시지를 표시하고 중단합니다.

이 비교는 [4.5.1 MSP 소스][old]와 [2026.12.2 MSP 소스][new]를 기준으로 작성했습니다. 조종기와 기체를 연결한 실기 시험은 진행하지 않았습니다.

[release]: https://github.com/betaflight/betaflight/releases/tag/2026.12.2
[api]: https://github.com/betaflight/betaflight/blob/2026.12.2/src/main/msp/msp_protocol.h#L61-L62
[guard]: ../src/controller.lua
[old-failsafe]: https://github.com/betaflight/betaflight/blob/4.5.1/src/main/flight/failsafe.c#L299
[new-failsafe]: https://github.com/betaflight/betaflight/blob/2026.12.2/src/main/flight/failsafe.c#L252
[version]: https://github.com/betaflight/betaflight/blob/2026.12.2/src/main/msp/msp.c#L725-L733
[status]: https://github.com/betaflight/betaflight/blob/2026.12.2/src/main/msp/msp.c#L1195-L1247
[battery]: https://github.com/betaflight/betaflight/blob/2026.12.2/src/main/msp/msp.c#L4842-L4867
[pid]: https://github.com/betaflight/betaflight/blob/2026.12.2/src/main/msp/msp.c#L2119-L2137
[tuning]: https://github.com/betaflight/betaflight/blob/2026.12.2/src/main/msp/msp.c#L2414-L2431
[d-check]: https://github.com/betaflight/betaflight/blob/2026.12.2/src/main/config/config.c#L304-L313
[rates]: https://github.com/betaflight/betaflight/blob/2026.12.2/src/main/msp/msp.c#L1479-L1509
[filters]: https://github.com/betaflight/betaflight/blob/2026.12.2/src/main/msp/msp.c#L2062-L2075
[rx]: https://github.com/betaflight/betaflight/blob/2026.12.2/src/main/msp/msp.c#L1718-L1785
[gps]: https://github.com/betaflight/betaflight/blob/2026.12.2/src/main/msp/msp.c#L3327-L3364
[ap]: https://github.com/betaflight/betaflight/blob/2026.12.2/src/main/pg/autopilot.h#L28-L35
[failsafe]: https://github.com/betaflight/betaflight/blob/2026.12.2/src/main/msp/msp.c#L1786-L1793
[fs-limits]: https://github.com/betaflight/betaflight/blob/2026.12.2/src/main/flight/failsafe.h#L32-L45
[osd]: https://github.com/betaflight/betaflight/blob/2026.12.2/src/main/msp/msp.c#L1160-L1168
[items]: https://github.com/betaflight/betaflight/blob/2026.12.2/src/main/osd/osd.h#L222-L253
[old]: https://github.com/betaflight/betaflight/blob/4.5.1/src/main/msp/msp.c
[new]: https://github.com/betaflight/betaflight/blob/2026.12.2/src/main/msp/msp.c
