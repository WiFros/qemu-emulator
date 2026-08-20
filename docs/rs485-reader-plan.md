# 4도어 RS485 리더 포트 구현 계획

## 목표와 경계

4도어 제품을 기준으로 도어마다 독립된 RS485 리더 통신 채널 1개를 제공한다.
RS485는 전기적 전송 규격이므로 카드 번호, 상태, Secure Channel 같은 의미는
상위 프로토콜이 정의한다. 초기 프로토콜은 OSDP를 권장하며, 실제 리더가 벤더
프로토콜을 사용하면 프레이밍 계층만 교체한다. Wiegand는 RS485 프로토콜이
아니므로 별도 GPIO/타이밍 장치로 다뤄야 한다.

초기 에뮬레이터는 전압이나 종단 저항 같은 아날로그 특성은 모델링하지 않고,
바이트 스트림, 포트 분리, 연결 단절, 프레임 오류와 응답 지연을 재현한다.

## 목표 구조

```text
호스트 reader-sim 1..4
        |
  Unix socket 1..4
        |
QEMU 4-port serial device
        |
Linux tty/RS485 driver
        |
/dev/rs485-door1 .. /dev/rs485-door4
        |
acs-controllerd (OSDP 또는 벤더 프로토콜)
```

## 단계 1: 기능형 4포트 에뮬레이션

QEMU가 현재 제공하는 `pci-serial-4x`와 네 개의 socket chardev를 사용한다.
각 포트는 호스트의 리더 시뮬레이터 한 개와 연결한다.

1. 커널에서 `CONFIG_SERIAL_8250`, `CONFIG_SERIAL_8250_PCI`를 활성화한다.
   모듈 구성이라면 필요한 `.ko`와 의존 모듈을 initramfs에 포함한다.
2. `run.sh`에 `--rs485` 옵션과 포트별 chardev/device 인자를 추가한다.
3. 부팅 시 발견된 네 tty에 `/dev/rs485-door1`부터
   `/dev/rs485-door4`까지 안정적인 별칭을 만든다.
4. 호스트에 `reader-sim`을 추가하여 카드 읽기, ACK/NAK, 통신 단절과 CRC 오류를
   주입한다.
5. 각 포트가 서로 영향을 주지 않고 동시에 송수신되는지 자동 검사한다.

이 단계의 UART는 RS485의 반이중 방향 제어를 정확히 모델링하지 않는다. 목적은
4개 리더 프로토콜과 컨트롤러 상태 머신을 먼저 개발하는 것이다.

## 단계 2: RS485 드라이버 검증 장치

실제 BSP 드라이버와 `TIOCSRS485` 동작까지 검증해야 할 때 QEMU에
`acs-rs485-4port` 장치를 추가한다.

- 포트별 RX/TX FIFO와 상태/제어 레지스터
- baud rate, data bits, parity, stop bits 설정
- RTS 기반 송수신 방향과 turnaround delay
- 포트별 RX/TX/error interrupt
- overrun, parity, framing, break 오류 주입
- QEMU socket/PTY chardev 연결
- Device Tree 노드 `compatible = "acs,rs485-4port-v1"`

Linux에서는 platform UART 드라이버를 구현하여 tty 4개를 등록하고
`rs485_config` 및 `TIOCSRS485`를 제공한다. 사용자 공간 서비스는 단계 1과 같은
`/dev/rs485-doorN` 인터페이스를 사용하므로 변경하지 않는다.

## 리더 프로토콜 계층

기본 구현 순서는 다음과 같다.

1. OSDP POLL/ACK와 장치 주소 설정
2. 카드 데이터 이벤트
3. LED, buzzer 제어
4. 통신 timeout과 재시도
5. CRC 오류 및 리더 offline 처리
6. 필요 시 OSDP Secure Channel

리더가 OSDP가 아니라면 실제 baud rate, parity, 프레임 형식, 버스 주소,
요청/응답 패킷 명세를 확정한 뒤 이 계층을 교체한다.

## 검증 기준

- 네 포트가 모두 독립적으로 송수신된다.
- 동시에 네 리더에서 카드 이벤트를 발생시켜도 이벤트가 유실되지 않는다.
- 한 리더의 연결 단절이나 오류가 다른 도어에 영향을 주지 않는다.
- 잘못된 CRC, timeout, 중복 프레임이 명시된 정책대로 처리된다.
- 재부팅 후 포트와 도어 번호 매핑이 유지된다.
- 단계 2에서는 baud/parity/RS485 ioctl 및 interrupt 경로까지 검증한다.
