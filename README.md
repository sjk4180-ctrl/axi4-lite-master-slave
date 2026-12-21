# AXI4-Lite Master / Slave + AXI UART 주변장치

SystemVerilog로 **AXI4-Lite Master와 Slave를 채널별 FSM으로 직접 설계**하고, Vivado가 생성하는 **AXI4-Lite Slave IP**와 비교 검증했습니다.
이어서 AXI4-Lite Slave IP에 UART를 붙여 **CPU가 레지스터로 제어하는 AXI UART 주변장치**를 만들었습니다.

> 📅 2026.11.18 ~ 2026.11.24 · 🎓 대한상공회의소 AI 시스템 반도체 설계 1기 수업 실습 · 🛠 SystemVerilog, Verilog, Vivado (XSim)
>
> UART · SPI · I2C 컨트롤러 단독 설계는 [serial-protocols-rtl](https://github.com/sjk4180-ctrl/serial-protocols-rtl) 저장소에 있습니다.

---

## 📐 구성

```mermaid
flowchart LR
    TB[Testbench<br/>transfer · addr · wdata · write] --> M
    subgraph M[axi_master]
        MAW[AW FSM] --- MW[W FSM] --- MB[B FSM]
        MAR[AR FSM] --- MR[R FSM]
    end
    M -- "AWADDR · AWVALID" --> S
    S -- AWREADY --> M
    M -- "WDATA · WVALID" --> S
    S -- WREADY --> M
    S -- "BRESP · BVALID" --> M
    M -- BREADY --> S
    M -- "ARADDR · ARVALID" --> S
    S -- ARREADY --> M
    S -- "RDATA · RRESP · RVALID" --> M
    M -- RREADY --> S
    subgraph S[axi_slave]
        R0[slv_reg0~3]
    end
    M -- "ready · rdata" --> TB
```

| 폴더 | 파일 | 설명 |
|---|---|---|
| `rtl/custom` | `axi_master.sv` | 내부 요청(`transfer`, `addr`, `wdata`, `write`)을 AXI4-Lite 5개 채널 신호로 변환하는 Master |
| `rtl/custom` | `axi_slave.sv` | 4개 레지스터를 가진 AXI4-Lite Slave |
| `rtl/vivado_ip` | `myip_v1_0.v`, `myip_v1_0_S00_AXI.v` | Vivado `Create and Package New IP`로 생성한 AXI4-Lite Slave (레지스터 4개, WSTRB 지원) |
| `rtl/gpio` | `gpio.v` | 방향 레지스터(`cr`)로 핀마다 입출력을 정하는 4비트 GPIO (tri-state) |
| `rtl/axi_uart` | `uart_v1_0.v`, `uart_v1_0_S00_AXI.v`, `uart.v` | AXI4-Lite 레지스터로 제어하는 UART 주변장치 (115200 8N1, RX 인터럽트) |
| `tb` | `tb_axi_master_slave.sv` | 직접 설계한 Master ↔ Slave 쓰기 4회 · 읽기 4회 |
| `tb` | `tb_AXI_Lite_Slave.sv` | 테스트벤치가 Master 역할을 하며 Vivado IP에 쓰기 4회 · 읽기 4회 |
| `tb` | `tb_AXI_UART.sv` | AXI로 TDR에 쓰고 TX→RX loopback으로 돌아온 RDR 값 비교 (3회) |

## 🔁 채널별 Handshake FSM

AXI4-Lite는 주소·데이터·응답이 **독립된 5개 채널**로 나뉘고, 모든 채널은 `VALID`(보내는 쪽)와 `READY`(받는 쪽)가 동시에 1일 때 한 번 전송됩니다.
각 채널을 2-상태 FSM으로 나눠 설계했습니다.

**쓰기 (Write Transaction)**

| 채널 | Master FSM | Slave FSM |
|---|---|---|
| AW (주소) | `AW_IDLE` → `transfer & write` → `AW_VALID` (AWVALID=1) → `AWREADY` → IDLE | `AW_IDLE` → `AWVALID` → `AW_READY` (AWREADY=1) → IDLE |
| W (데이터) | `W_IDLE` → `transfer & write` → `W_VALID` (WVALID=1) → `WREADY` → IDLE | `W_IDLE` → 주소 핸드셰이크 완료 → `W_READY` (WREADY=1, 레지스터 쓰기) → IDLE |
| B (응답) | `B_IDLE` → `WVALID` → `B_READY` (BREADY=1) → `BVALID`이면 `ready` 출력 | `B_IDLE` → `WVALID & WREADY` → `B_VALID` (BRESP=OKAY) → `BREADY` → IDLE |

**읽기 (Read Transaction)**

| 채널 | Master FSM | Slave FSM |
|---|---|---|
| AR (주소) | `AR_IDLE` → `transfer & !write` → `AR_VALID` (ARVALID=1) → `ARREADY` → IDLE | `AR_IDLE` → `ARVALID` → `AR_READY` (ARREADY=1) → IDLE |
| R (데이터) | `R_IDLE` → `ARVALID` → `R_READY` (RREADY=1) → `RVALID`이면 `rdata`, `ready` 출력 | `R_IDLE` → `ARVALID & ARREADY` → `R_VALID` (주소에 맞는 레지스터 출력) → `RREADY` → IDLE |

레지스터 선택은 `addr[3:2]`로 합니다. (`0x0` → reg0, `0x4` → reg1, `0x8` → reg2, `0xC` → reg3)

## 🧪 시뮬레이션 결과

**직접 설계한 Master ↔ Slave** (`tb_axi_master_slave`)

```
[95000]  AXI WRITE AWADDR = 0, WDATA = 11111111
[155000] AXI WRITE AWADDR = 4, WDATA = 22222222
[215000] AXI WRITE AWADDR = 8, WDATA = 33333333
[275000] AXI WRITE AWADDR = c, WDATA = 44444444
[335000] AXI READ ARADDR = 0, RADATA = 11111111
[385000] AXI READ ARADDR = 4, RADATA = 22222222
[435000] AXI READ ARADDR = 8, RADATA = 33333333
[485000] AXI READ ARADDR = c, RADATA = 44444444
```

**Vivado AXI4-Lite Slave IP** (`tb_AXI_Lite_Slave`)

```
WRITE AWADDR = 0x0, WDATA = 0xdeadbeef
WRITE AWADDR = 0x4, WDATA = 0xcafebabe
WRITE AWADDR = 0x8, WDATA = 0x12345678
WRITE AWADDR = 0xc, WDATA = 0xaaaabbbb
READ  ARADDR = 0x0, RDATA = 0xdeadbeef
READ  ARADDR = 0x4, RDATA = 0xcafebabe
READ  ARADDR = 0x8, RDATA = 0x12345678
READ  ARADDR = 0xc, RDATA = 0xaaaabbbb
```

두 설계 모두 쓴 값이 같은 주소에서 그대로 읽혀 나오는 것을 확인했습니다.

[시뮬레이션 파형 캡처를 여기에 넣어 주세요]

## 📡 AXI UART 주변장치

Vivado AXI4-Lite Slave IP의 레지스터 4개를 UART 제어용으로 바꾸고, 사용자 로직 자리에 `uart` 모듈을 연결했습니다. CPU(또는 테스트벤치)는 AXI 읽기·쓰기만으로 UART를 제어합니다.

| 주소 | 레지스터 | 내용 |
|---|---|---|
| `0x0` | SR (Status) | bit0 `tx_busy`, bit1 `rx_flag` (새 데이터 수신) |
| `0x4` | TDR (Transmit Data) | 쓰면 하위 8비트를 바로 전송 시작 |
| `0x8` | RDR (Receive Data) | 받은 데이터. 읽으면 `rx_flag` 해제 |
| `0xC` | CR (Control) | bit0 `rx_ie` (RX 인터럽트 허용) |

- **인터럽트**: `intr = rx_ie & rx_done` — 수신이 끝나면 CPU에 알림
- **동작 순서**: SR로 TX가 비었는지 확인 → TDR에 쓰기 → SR의 `rx_flag`가 설 때까지 대기 → RDR 읽기

**시뮬레이션 (TX → RX loopback)**

```
PASS! tdr = 0x000000aa, rdr = 0x000000aa
PASS! tdr = 0x000000f0, rdr = 0x000000f0   ← rx_ie = 1 (인터럽트 허용)
PASS! tdr = 0x0000000f, rdr = 0x0000000f   ← rx_ie = 0
```

## 🔍 직접 설계 vs Vivado IP 비교

| 항목 | 직접 설계 (`axi_slave`) | Vivado IP (`myip_v1_0_S00_AXI`) |
|---|---|---|
| 구조 | 채널마다 FSM (`always_ff` + `always_comb`) | 채널마다 `always @(posedge)` 레지스터 신호 |
| AW · W 수락 | AW를 먼저 받고 W를 받음 | `AWVALID`와 `WVALID`가 모두 오면 한 번에 수락 (`aw_en`으로 중복 방지) |
| WSTRB | 미지원 (32비트 전체 쓰기) | 바이트 단위 쓰기 지원 |
| 읽기 데이터 | 상태에 따라 레지스터를 바로 출력 | 주소를 래치한 뒤 다음 클럭에 `axi_rdata` 레지스터로 출력 |

## 🔥 트러블슈팅

**읽기 트랜잭션이 시작되지 않고 멈춤**
- **증상**: 쓰기 4회는 정상 완료되는데, 첫 번째 읽기에서 `ready`가 오지 않아 테스트벤치가 끝나지 않음
- **원인**: Slave AR FSM의 조건 `if (ARVALID & !ar_done)`에서 `ar_done`이 선언만 되고 값이 할당되지 않아 X 상태로 남음. 조건식 결과가 X가 되어 `AR_READY`로 넘어가지 못함
- **해결**: 사용하지 않는 `ar_done` 조건을 빼고 `if (ARVALID)`로 수정 → 읽기 4회 모두 쓴 값과 일치

**AXI UART — 전송 시작 신호가 꺼지지 않음**
- **증상**: TDR에 한 번 쓰면 `tx_start`가 계속 1로 남아 같은 데이터를 반복 전송
- **원인**: `tx_start_r`을 1로 켜는 코드만 있고 0으로 내리는 코드와 리셋 값이 없음
- **해결**: 매 클럭 기본값을 0으로 두고 TDR에 쓸 때만 1이 되도록 바꿔 **1클럭 펄스**로 만듦

**AXI UART — 두 번째 수신부터 이전 데이터를 읽음**
- **증상**: 첫 번째 비교는 PASS인데, 두 번째부터 RDR에 한 단계 이전 값(0xAA, 0xF0)이 읽힘
- **원인**: `rx_flag`가 RDR **쓰기**에서만 지워져, 읽기만 하는 소프트웨어에서는 플래그가 계속 1로 남음 → 새 데이터가 오기 전에 RDR을 읽음
- **해결**: RDR을 **읽을 때** 플래그가 지워지도록 변경 (일반적인 UART의 read-to-clear 방식) → 3회 모두 PASS

**AXI UART 테스트벤치 — 쓰기 트랜잭션이 끝나지 않음**
- **원인**: `AWREADY/WREADY`를 받은 그 클럭에 `VALID`를 내려, Slave가 다음 클럭에 `VALID && READY`를 확인할 때 이미 0이라 레지스터 쓰기와 B 응답이 일어나지 않음. 또 첫 대기 루프가 TX busy가 **1이 될 때까지** 기다리는 조건으로 되어 있었음
- **해결**: READY를 받은 다음 클럭까지 VALID를 유지하고, 대기 조건을 "TX가 비어 있을 때까지"로 수정

## ▶️ 실행 방법 (Vivado)

1. Vivado 프로젝트에 `rtl/`과 `tb/`의 파일을 추가합니다.
2. Simulation Top을 `tb_axi_master_slave`(직접 설계), `tb_AXI_Lite_Slave`(Vivado IP), `tb_AXI_UART`(UART 주변장치) 중 하나로 설정합니다.
3. `Run Behavioral Simulation`을 실행하고 Tcl Console의 WRITE/READ 로그를 확인합니다.

## 🚀 개선 계획

- `axi_slave`의 레지스터와 `RDATA`를 `always_comb`에서 `always_ff`로 옮겨 래치 제거
- `WSTRB` 바이트 쓰기와 `BRESP`/`RRESP` 오류 응답(SLVERR) 지원
- `gpio.v`를 AXI 레지스터(`cr`, `odr`, `idr`)와 연결해 AXI GPIO 주변장치로 완성
- AXI UART에 송수신 FIFO와 오류 상태(오버런, 프레이밍) 비트 추가
- 랜덤 주소·데이터와 Scoreboard를 가진 검증 환경(UVM)으로 확장
