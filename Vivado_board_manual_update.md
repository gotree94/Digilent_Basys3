# Vivado 보드 리스트 수동 업데이트 방법

## 1. 보드 파일 준비
- **AMD/Xilinx 보드**: [XilinxBoardStore](https://github.com/Xilinx/XilinxBoardStore)에서 해당 보드 폴더 다운로드  
  - 경로 예: `boards/Xilinx/<board_name>/<version>/`
- **서드파티 보드(Digilent, Avnet 등)**: 제조사 웹사이트에서 Vivado Board Files(압축 파일) 다운로드

> 각 보드 폴더 안에는 보통 `board.xml`, `part0_pins.xml` 등의 파일이 포함되어야 합니다.

## 2. 로컬 보드 저장소 폴더에 배치
1. 로컬 폴더 생성 (예: `C:\Xilinx\board_repo\`)
2. 다운로드한 보드 폴더를 위 폴더 아래에 복사
   - 예: `C:\Xilinx\board_repo\arty-a7-35\1.1\...`

## 3. Vivado에 보드 저장소 경로 등록 (권장)
1. Vivado 실행
2. **Tools > Settings** (또는 **Vivado > Settings**) 열기
3. **Board Repository** 선택
4. `+` 버튼으로 보드 폴더의 **상위 경로** 추가 (예: `C:\Xilinx\board_repo`)
5. **Apply / OK** 클릭

## 4. 적용 확인
- **File > Project > New...** 마법사에서 **Boards** 탭 확인
- 목록이 안 보이면 `Refresh` 클릭 또는 Vivado 재시작
- 필요 시 **Parts** 탭에서 해당 디바이스가 설치되어 있는지도 확인

## 대안: Vivado 설치 폴더에 직접 복사
보드 폴더를 아래 경로 중 하나에 직접 복사한 뒤 Vivado를 재시작합니다.

- `C:\Xilinx\Vivado\<version>\data\boards\board_files\`
- (버전에 따라) `C:\Xilinx\Vivado\<version>\data\xhub\boards\XilinxBoardStore\boards\Xilinx\`

> 폴더가 없으면 생성 후 복사해도 됩니다. 권한 문제가 있으면 관리자 권한으로 복사하세요.

## 문제 해결 팁
- **버전 호환성**: 보드 파일의 지원 Vivado 버전이 현재 버전과 맞는지 확인
- **폴더 구조**: Vivado가 인식하려면 보드 폴더 구조가 올바라야 함 (`board.xml` 위치 확인)
- **경로 중복/오타**: Board Repository에 등록한 경로가 보드 폴더의 상위 폴더인지 확인
- **캐시/재시작**: 설정 후에도 안 보이면 Vivado를 완전히 종료 후 재실행
- **XHub/다운로드 실패 시**: 네트워크/프록시 문제로 내장 다운로드가 실패할 수 있으므로 수동 복사가 가장 확실함
