# EssenTune · FlySky PA01

기체 연결에는 [ESSENTUNE.lua](https://github.com/kim2160/EssenTune/releases/download/v1.2.0-beta.2/ESSENTUNE.lua) 한 파일만 필요합니다. 조종기의 `/SCRIPTS/TOOLS/ESSENTUNE.lua` 경로에 복사하세요. 320×240 화면을 감지하면 휠과 버튼으로 기체 설정 변경, 저장, 백업 5개와 복구를 조작할 수 있습니다. [설치·연결·안전 안내](../README.ko.md)와 [실행 화면 비교](../dist/EssenTune-Radios.html)를 참고하세요. ELRS·CRSF 텔레메트리와 MSP가 필요합니다. 시뮬레이터로 검증했고 실제 RF 전송과 FC 영구 저장은 미확인입니다.

## PA01 초기 화면 시안

V1.2 Beta 2에서 설정 변경, 저장, 복구를 연습하려면 통합 도구의 **Appearance → Start Demo**를 사용하세요. 아래 자료는 개발 초기에 만든 PA01용 화면 시안입니다.

[14개 테마 비교](dist/PA01-Preview.html)에서 메인과 PID 편집 화면을 나란히 봅니다. 좌우 화살표로 테마를 고르고 숫자 1, 2, 3으로 PID 표, 상세 편집, 변경 검토를 전환합니다. 모든 이미지는 EdgeTX 2.12.6 PA01 PC 시뮬레이터의 320×240 LCD 출력입니다.

[PADEMO.lua](dist/PADEMO.lua)는 휠과 버튼으로 메인 화면과 PID 편집을 체험하는 **오프라인 데모**입니다. 전압, 링크, 무장 상태와 PID는 모두 예시 값입니다. 기체에 연결하거나 설정과 백업을 저장하지 않습니다. 다른 메뉴는 데모 안내만 표시합니다. 통합 도구와 별도 파일입니다.

## 휠과 버튼

조종기에서 확인하려면 SD 카드의 `/SCRIPTS/TOOLS/PADEMO.lua`로 복사한 뒤 Tools에서 EssenTune Demo를 엽니다. 실물 PA01에서의 작동은 미검증입니다.

| 화면 | 동작 |
|---|---|
| 홈 | PAGE 키로 테마 변경, 휠로 이동, 휠 클릭으로 선택, RTN으로 종료 |
| PID 표 | 휠로 셀 이동, 클릭으로 상세 편집, 길게 눌러 해당 셀 원복 |
| 상세 편집 | 휠로 1씩, PAGE 키로 10씩 변경, 클릭으로 초안 반영, RTN으로 취소 |
| 변경 검토 | 변경한 뒤 표에서 PAGE로 진입, 휠로 비교, RTN으로 편집 복귀, 클릭으로 데모 종료 후 홈 복귀 |

## 시뮬레이터 재현

[시뮬레이터 준비 안내](../docs/testing.md)에 따라 PA01용 `gtests-radio`를 먼저 빌드한 뒤 저장소 루트에서 실행합니다.

```powershell
python pa01/build.py
python pa01/tests/runner.py
.\pa01\tests\display.ps1
python pa01/tests/gallery.py
```
