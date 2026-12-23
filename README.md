# Basys3 UART FIFO Stopwatch/Watch + Sensor

Basys3 FPGA에서 스톱워치, 시계, 초음파 센서(HC-SR04), 온습도 센서(DHT11)를 하나의 Top 모듈로 통합한 2인 팀 프로젝트입니다. 보드 버튼과 PC 터미널(UART, ASCII 명령) 양쪽에서 제어할 수 있고, 측정·시간 데이터는 FIFO를 거쳐 문자열로 PC에 전송됩니다.

| 핵심 결과 | |
| --- | --- |
| 통합 | 스톱워치, 시계, SR04, DHT11을 버튼과 PC 명령으로 제어 (보드 동작 확인) |
| 타이밍 (100 MHz) | WNS **-2.676 ns → +3.25 ns**, 실패 Endpoint 24 → 0 |

| 담당 | 내용 |
| --- | --- |
| **이도성** | **ASCII Sender 코드 설계, Top Block Diagram 제작, 재사용 모듈·센서 발표 자료 작성** |
| 김민 | Master Control Unit, Top Module 설계 및 시뮬레이션, ASCII Sender 시뮬레이션, 타이밍 개선, 보드 동작 검증 |
| 수업 코드 재사용 | Stopwatch, Watch, UART, FIFO, FND Controller, 센서 등 하위 모듈은 대부분 수업에서 다룬 코드를 바탕으로 통합 |

> 📑 발표 자료: [Project_Sensor_UART_FIFO_sw_w.pdf](docs/Project_Sensor_UART_FIFO_sw_w.pdf)

<a href="docs/board_demo.jpg"><img src="docs/board_demo.jpg" alt="Basys3 보드와 SR04, DHT11 센서 연결" width="420"></a>

## System Overview

[![System Overview](docs/system_overview.png)](docs/system_overview.png)

### System Flow

1. **UART RX → ASCII Decoder** — PC에서 9600bps로 받은 1바이트 문자를 해당 기능의 1클럭 제어 펄스로 변환합니다.
2. **btn_debounce** — 보드 버튼 입력의 떨림을 제거하고 1클럭 펄스로 만듭니다.
3. **Master Control Unit** — 버튼과 UART 명령을 모아 `sw[1:0]`로 선택된 모듈에만 전달하고, 데이터 요청이 오면 센서 측정과 송신 순서를 제어합니다.
4. **Stopwatch / Watch / SR04 / DHT11** — 시간 측정과 센서 측정을 수행합니다.
5. **ASCII Sender (담당) → FIFO → UART TX** — 결과값을 ASCII 문자열로 변환해 FIFO에 쌓고, UART TX가 비어 있을 때마다 한 바이트씩 PC로 전송합니다.
6. **fnd_controller / LED** — 현재 모드의 값을 FND에 표시하고 LED로 모드를 나타냅니다.

## 주요 기능

### 모드 선택 (`sw[1:0]`)

| sw[1:0] | 모드 | LED | FND 표시 |
| --- | --- | --- | --- |
| `00` | Stopwatch | led[0] | 시간 (led[15]: 동작 중) |
| `01` | Watch | led[1] | 시간 (led[15]: 편집 모드) |
| `10` | SR04 초음파 거리 | led[2] | 거리(cm), 511cm 초과 시 `Err` |
| `11` | DHT11 온습도 | led[3] | 온도·습도 |

### 버튼 / UART 명령

| 기능 | 보드 버튼 | UART 명령 |
| --- | --- | --- |
| Stopwatch Run / Stop | btn_L | `r` / `s` |
| Stopwatch 상승 ↔ 하강 | btn_U | `m` |
| Stopwatch Clear (시간·기록 초기화) | btn_R | `c` |
| Stopwatch 현재 시간 기록 | btn_D | `d` |
| Watch Run / Edit 전환 | btn_D | `R` / `E` |
| Watch 시 / 분 / 초 +1 (Edit 모드) | btn_L / btn_U / btn_R | `H` / `M` / `S` |
| SR04 / DHT11 측정 | btn_U (해당 모드에서) | — |
| 데이터 PC 전송 | — | `0` Stopwatch, `1` Watch, `2` SR04, `3` DHT11 |

| 스위치 | 동작 |
| --- | --- |
| `sw[2]` | FND 표시 전환 (`초:msec` ↔ `시:분`) |
| `sw[3]` | Stopwatch: 저장된 기록 표시 / Watch: 24시 ↔ 12시 전환 |

### PC 수신 형식

```
[SW] 01:23:45.67
[W] 12:00:00.00
[SR04] 123cm
[DHT11] 24C, 55%
```

## ASCII Sender (담당: 이도성)

숫자로 된 시간·센서 값을 PC 터미널에서 읽을 수 있는 문자열로 바꿔, 한 글자씩 FIFO에 넣는 모듈입니다.

```
시간·센서 값 ─▶ 자릿수 분리 ─▶ + 8'h30 ─▶ tx_buffer ─▶ 8비트씩 왼쪽 시프트 ─▶ FIFO ─▶ UART TX
   (숫자)                      (문자)      (문자열)
```

### ① 숫자를 문자열로 변환

- 값을 십의 자리와 일의 자리로 나누고 `8'h30`을 더해 ASCII 문자로 바꿉니다. (예: `4 + 8'h30 = 8'h34 = '4'`)
- 전송할 문자를 `tx_buffer`에 순서대로 담고, 클럭마다 맨 앞 8비트를 내보낸 뒤 왼쪽으로 8비트 시프트합니다.
- 정해진 글자 수(`total_len`)만큼 보내면 전송을 마칩니다.

| 상태 | 동작 |
| --- | --- |
| IDLE | 시작 신호가 오면 선택된 값을 `tx_buffer`에 담음 |
| SEND | FIFO가 가득 차지 않았을 때 1바이트씩 push |
| DONE | Master Control Unit에 완료 신호 전달 |

발표 자료에는 시간 11글자를 담는 88비트 초기 버전이 실려 있습니다. 저장소의 코드는 `[SW]` 같은 접두어, `cm`·`%` 단위, 줄바꿈까지 담도록 144비트(18글자)로 확장된 최종 버전입니다.

### ② FIFO에 넣고 UART로 보내기

- ASCII Sender는 문자열(최대 18바이트)을 클럭마다 FIFO(깊이 64)에 push합니다.
- UART TX는 아래 조건일 때만 FIFO에서 pop해서 전송합니다.

```verilog
assign w_tx_start = ~w_fifo_empty & ~w_tx_busy;
```

- 데이터 생성 속도와 송신 속도 차이로 인한 병목과 유실 없이 전체 문자열이 순서대로 전송됩니다.

## 제어: Master Control Unit (담당: 김민)

[![Master CU ASM](docs/master_cu_asm.png)](docs/master_cu_asm.png)

| 상태 | 동작 |
| --- | --- |
| IDLE | UART 데이터 요청(`0`~`3`) 대기 |
| WAIT_SR04 / WAIT_DHT11 | 센서 start 펄스 발생 후 측정 완료(`done`)까지 대기 |
| SEND | ASCII Sender에 1클럭 start 펄스 발생 |
| WAIT_SENDER | 문자열 송신이 끝날 때(`sender_done`)까지 대기 후 IDLE 복귀 |

송신이 끝나기 전에는 다음 명령을 받지 않는 핸드셰이킹 구조로 데이터 유실과 명령 충돌을 막았습니다.

## 재사용 모듈 (수업 코드 기반)

### ① UART: 16배 오버샘플링

- `baud_tick_gen`: 100MHz 클럭에서 9600bps의 16배 주기 tick을 생성합니다. (`F_COUNT = 100_000_000 / (9600 × 16)`)
- **RX:** start bit를 감지한 뒤 tick 16개마다 1비트를 읽어 비트 중앙에서 샘플링하고, 8비트가 모이면 `rx_done`을 출력합니다.
- **TX:** `tx_start`가 들어오면 START → DATA(LSB 먼저) → STOP 순서로 전송하며, 전송 중에는 `busy`를 유지합니다.

### ② SR04: 나눗셈 없는 거리 계산 (개선: 김민)

- IDLE → TRIGGER(10us) → WAIT → ECHO(1us 단위 카운트) → DISTANCE → DELAY 순서로 동작합니다.
- 거리(cm) = echo 시간(us) / 58 이며, 나눗셈 대신 곱셈과 시프트로 계산합니다.

```verilog
wire [31:0] mul_result  = count * 32'd1130;   // 1/58 ≈ 1130 / 2^16
wire [15:0] calc_result = mul_result[31:16];
```

- 결과가 511cm를 넘으면 511로 고정하고 FND에 `Err`를 표시합니다.

### ③ DHT11: 단일 inout 핀 양방향 통신

- IDLE → START(19ms LOW 출력) → WAIT → SYNC_LOW → SYNC_HIGH → DATA(40비트) → STOP 순서로 동작합니다.
- `io_control`은 START 상태에서만 1(출력)로 두고, 나머지 구간에서는 High-Z로 센서 응답을 받습니다.
- 8비트 시프트 레지스터 기반 edge detector로 상승·하강 에지를 검출하고, HIGH 구간 길이가 50us 미만이면 0, 이상이면 1로 저장합니다.
- 체크섬이 일치할 때만 `valid`를 출력하고, 응답 시간이 비정상이면 IDLE로 돌아갑니다.

### ④ 비동기 입력 동기화와 입력 분리

- 비동기 센서 입력은 SR04 `echo`는 2단 플립플롭, DHT11 `dht11_io`는 시프트 레지스터 edge detector를 거쳐 클럭에 동기화해 메타스테이블을 방지합니다.
- 버튼 펄스는 Master CU가 `sw[1:0]`로 선택된 모듈에만 전달해 모드 간 입력 간섭을 막습니다.
- 센서는 `start(w_sr04_start | w_manual_sr04_start)`처럼 OR로 연결해 UART 명령과 보드 버튼이 같은 센서를 충돌 없이 함께 사용합니다.

### ⑤ Stopwatch Control Unit

[![Stopwatch FSM](docs/stopwatch_fsm.png)](docs/stopwatch_fsm.png)

STOP, RUN, CLEAR, MODE와 함께 RECORD_STOP, RECORD_RUN 상태를 두어, 정지 중이든 동작 중이든 1클럭 동안 기록 상태를 거쳐 현재 시간을 저장하고 원래 상태로 돌아갑니다.

## 시뮬레이션 (담당: 김민)

### 전체 동작

[![Top Simulation](docs/simulation/top_all.png)](docs/simulation/top_all.png)

| Stopwatch / Watch 전송 | SR04 / DHT11 전송 |
| --- | --- |
| [![](docs/simulation/uart_tx_time.png)](docs/simulation/uart_tx_time.png) | [![](docs/simulation/uart_tx_sensor.png)](docs/simulation/uart_tx_sensor.png) |

### FIFO 백프레셔

| 명령 수신 후 FIFO 적재 및 순차 송신 | 17바이트 문자열 송신 중 FIFO 유지 |
| --- | --- |
| [![](docs/simulation/fifo_tx_backpressure.png)](docs/simulation/fifo_tx_backpressure.png) | [![](docs/simulation/watch_send_17byte.png)](docs/simulation/watch_send_17byte.png) |

### Master CU / 센서

| Master CU 핸드셰이킹 | SR04 거리 (580us / 58 = 10cm) | DHT11 40비트 수신 |
| --- | --- | --- |
| [![](docs/simulation/master_cu_handshake.png)](docs/simulation/master_cu_handshake.png) | [![](docs/simulation/sr04_echo_distance.png)](docs/simulation/sr04_echo_distance.png) | [![](docs/simulation/dht11_data.png)](docs/simulation/dht11_data.png) |

## 트러블슈팅 (담당: 김민)

### ① Implementation 후 Negative Slack 발생 (WNS -2.676ns)

[![Timing Report](docs/troubleshooting/timing_report.png)](docs/troubleshooting/timing_report.png)

- **현상:** Implementation 결과 Setup WNS가 -2.676ns, 실패한 Endpoint 24개 발생 (아래 요약 화면 기준. 위의 경로별 리포트에서는 -2.603ns)
- **원인:** Timing Report의 Intra-Clock Path를 확인한 결과, 두 곳의 나눗셈 연산이 한 클럭 안에 끝나지 못함
  - SR04 `distance` 모듈의 `count / 58` 연산
  - ASCII Sender `digit_splitter_sensor`의 `/ 100` 연산 (합쳐진 온습도 데이터를 다시 나눔)
- **해결:**
  - `/ 58`을 `× 1130 >> 16` 곱셈·시프트 연산으로 대체
  - 온습도를 합친 `dht11_data` 대신 `dht11_temp`, `dht11_humi`를 따로 받아 나눗셈 연산자 수를 줄임

| Before | After |
| --- | --- |
| [![](docs/troubleshooting/timing_before.png)](docs/troubleshooting/timing_before.png) | [![](docs/troubleshooting/timing_after.png)](docs/troubleshooting/timing_after.png) |
| WNS -2.676ns, Failing Endpoints 24 | WNS +3.25ns, Failing Endpoints 0 |

## 결론 및 고찰

- 센서, 타이머, FND, UART 등 여러 하위 모듈을 하나의 Top 모듈로 통합하고, 모든 시나리오를 시뮬레이션과 보드에서 검증했습니다.
- FIFO 백프레셔로 빠른 데이터 포맷팅 모듈과 느린 UART 송신 모듈 사이의 속도 차이를 해결했습니다.
- inout 핀 방향 제어, 디바운싱, 모드별 입력 차단으로 전기적 충돌과 모드 간 간섭을 막았습니다.
- 나눗셈 연산이 타이밍 위반의 원인이 될 수 있다는 것을 Timing Report로 확인했고, 곱셈·시프트로 바꿔 해결했습니다.
- 개선 방향
  - 다중 센서 기반 IoT 엣지 디바이스나 원격 모니터링 시스템으로 확장
  - 센서 측정을 주기적으로 자동 수행하고 PC로 스트리밍하는 기능 추가

<details>
<summary><b>하드웨어 / 디렉터리 구조 / 실행 방법</b></summary>

### BOM

| 부품 | 모델/사양 | 수량 | 용도/인터페이스 |
| --- | --- | --- | --- |
| FPGA 보드 | Digilent Basys3 (Artix-7 XC7A35T) | 1 | 메인 로직, FND, 버튼, 스위치, LED |
| 초음파 센서 | HC-SR04 | 1 | 거리 측정 / Pmod JA (GPIO) |
| 온습도 센서 | DHT11 | 1 | 온도·습도 측정 / Pmod JA (1-Wire 방식 inout) |
| PC 터미널 | ComPortMaster | — | UART 9600bps (USB-UART) |

### Pin Map

| 기능 | 핀 | 설정 |
| --- | --- | --- |
| clk | W5 | 100 MHz |
| reset | U18 (btnC) | LVCMOS33 |
| btn_U / btn_L / btn_R / btn_D | T18 / W19 / T17 / U17 | LVCMOS33 |
| sw[3:0] | W17, W16, V16, V17 | LVCMOS33 |
| sr04_trigger | J1 (JA1) | 출력 |
| sr04_echo | L2 (JA2) | 입력 |
| dht11_io | J3 (JA3) | inout |
| rx / tx | B18 / A18 | USB-UART |
| fnd_data[7:0] / fnd_com[3:0] | W7~V7 / U2~W4 | LVCMOS33 |
| led[15:0] | U16 ~ L1 | LVCMOS33 |

### 디렉터리 구조

```
Basys3_UART_FIFO_Sensor/
├── rtl/
│   ├── top_sensor_uart_fifo_sw_w.v   # Top
│   ├── master_control_unit.v
│   ├── uart.v                        # UART TX / RX
│   ├── baud_tick_gen.v
│   ├── fifo.v
│   ├── ascii_decoder.v
│   ├── ascii_sender.v
│   ├── stopwatch.v
│   ├── watch.v
│   ├── sr04.v
│   ├── dht11.v
│   ├── fnd_controller.v
│   └── btn_debounce.v
├── tb/
│   ├── tb_top_sensor_uart_fifo_sw_w.v
│   ├── tb_master_control_unit.v
│   ├── tb_ascii_sender.v
│   └── *.wcfg                        # Vivado 파형 설정
├── constrs/
│   └── Basys-3-Master.xdc
└── docs/
    ├── simulation/
    └── troubleshooting/
```

### 빌드 및 실행

1. Vivado에서 Basys3(`xc7a35tcpg236-1`) 프로젝트를 만들고 `rtl/`, `constrs/` 파일을 추가합니다.
2. Top 모듈을 `top_sensor_uart_fifo_sw_w`로 지정하고 Bitstream을 생성해 보드에 프로그래밍합니다.
3. SR04와 DHT11을 Pmod JA(JA1~JA3)에 연결합니다.
4. ComPortMaster 같은 터미널 프로그램으로 보드 COM 포트에 9600bps, 8N1로 접속해 명령 문자를 보냅니다.
5. 시뮬레이션은 `tb/`의 테스트벤치를 Simulation Source로 추가해 실행합니다.

</details>

## 개발 환경

Verilog HDL · Xilinx Vivado · Digilent Basys3 (Artix-7) · HC-SR04 · DHT11 · ComPortMaster
