# ARM64 QEMU Access Controller Emulator

QEMU `virt` 보드에서 ARM64 Linux 커널과 최소 BusyBox initramfs를 부팅하는
출입통제 컨트롤러 에뮬레이터 기반 프로젝트입니다.

> A minimal, reproducible ARM64 Linux emulator for access-controller development.

실제 제품 BSP가 준비되기 전에 Linux 부팅, IP 네트워크 및 향후 4도어 리더
인터페이스를 개발하고 검증하는 것이 목적입니다. 현재는 QEMU가 생성하는 Device
Tree를 사용하며 U-Boot 없이 커널과 initramfs를 직접 적재합니다.

```text
qemu-system-aarch64
  -> ARM64 Linux kernel
  -> BusyBox initramfs
  -> /init (PID 1)
  -> DHCP network
  -> serial shell on ttyAMA0
```

## 현재 지원 기능

- ARMv8-A 64-bit `cortex-a57`, vCPU 2개, RAM 512 MiB
- QEMU `virt` 머신과 PL011 serial console
- Ubuntu Noble ARM64 커널과 정적 BusyBox 기반 initramfs
- `virtio-net-pci`와 부팅 시 자동 DHCP
- QEMU user-mode NAT 및 선택적 host-to-guest 포트 포워딩
- 선택적 `virtio-blk-pci` ext4 데이터 디스크
- 커널, PID 1, procfs/sysfs, 디스크 및 IP 통신 자동 부팅 테스트
- sudo 없이 프로젝트 내부에 QEMU 도구를 설치하는 로컬 설치 모드

아직 실제 SoC 주변장치, U-Boot, Secure Boot, GPIO/relay, RS485 리더 및
출입통제 애플리케이션 프로토콜은 구현하지 않았습니다.

## 지원 환경

우선 지원하는 호스트 환경은 다음과 같습니다.

- Windows 11 WSL2의 Ubuntu 24.04 x86_64
- 또는 native Ubuntu 24.04 x86_64
- 인터넷 연결
- 약 500 MiB 이상의 여유 디스크 공간

다른 Debian/Ubuntu 버전에서도 동작할 수 있지만 패키지 이름과 라이브러리 버전은
Ubuntu 24.04를 기준으로 검증합니다. x86_64 호스트에서는 ARM64를 TCG로
에뮬레이션하므로 실제 장비와 같은 성능을 제공하지 않습니다.

## 빠른 시작

저장소를 복제합니다.

```sh
git clone https://github.com/WiFros/qemu-emulator.git
cd qemu-emulator
```

최초 한 번 커널, BusyBox, QEMU 및 initramfs를 준비합니다.

```sh
./scripts/setup.sh
```

`setup.sh`는 시스템 디렉터리를 변경하지 않고 `.tools/`, `.cache/`, `images/`
아래에 필요한 파일을 준비합니다. 선택한 정확한 ARM64 패키지 버전은
`images/kernel.package`와 `images/busybox.package`에 기록됩니다.

네트워크가 포함된 기본 에뮬레이터를 실행합니다.

```sh
./scripts/run.sh --no-disk
```

정상 부팅되면 다음과 비슷한 메시지와 shell prompt가 나타납니다.

```text
[poc-init] virtio network device eth0 detected
[poc-init] IPv4 address 10.0.2.15 configured on eth0
[poc-init] launching interactive shell on ttyAMA0
ARM64 QEMU virt PoC
qemu-poc:~ #
```

게스트에서 상태를 확인할 수 있습니다.

```sh
uname -m
ip addr show eth0
ip route
ping -c 1 10.0.2.2
```

`uname -m`의 결과는 `aarch64`여야 합니다.

게스트 종료:

```sh
poweroff -f
```

QEMU를 즉시 종료하려면 `Ctrl-a`를 누른 다음 `x`를 누릅니다.

## 실행 프로필

| 목적 | 명령 |
|---|---|
| 커널과 initramfs만 부팅 | `./scripts/run.sh --no-network --no-disk` |
| 네트워크 포함 | `./scripts/run.sh --no-disk` |
| 네트워크와 데이터 디스크 포함 | `./scripts/run.sh` |
| 실제 실행 없이 QEMU 명령 확인 | `./scripts/run.sh --dry-run` |
| GDB server `:1234`에서 일시정지 | `./scripts/run.sh --gdb` |
| 자동 부팅 검증 | `./scripts/test-boot.sh` |

기본값은 [configs/qemu.env](configs/qemu.env)에서 관리합니다. 환경 변수로 현재
실행만 덮어쓸 수도 있습니다.

```sh
QEMU_CPUS=4 QEMU_MEMORY=1G ./scripts/run.sh --no-disk
```

## 네트워크

기본 네트워크는 관리자 권한이 필요 없는 QEMU user-mode NAT입니다. 게스트의
`udhcpc`가 부팅 중 IPv4 주소, 기본 경로와 DNS를 자동 설정합니다.

기본 QEMU user network:

| 항목 | 기본값 |
|---|---|
| Guest IPv4 | `10.0.2.15` |
| Gateway | `10.0.2.2` |
| DNS | QEMU DHCP가 제공 |

게스트는 외부로 IP 통신할 수 있지만 호스트에서 게스트 `10.0.2.15`로 직접
접속할 수는 없습니다. 게스트 서비스에 접속하려면 포트 포워딩을 사용합니다.

예를 들어 호스트 TCP 9000을 게스트 TCP 9000으로 전달하려면:

```sh
./scripts/run.sh --no-disk \
  --hostfwd tcp:127.0.0.1:9000-:9000
```

또는 환경 변수로 설정합니다.

```sh
QEMU_HOSTFWD='tcp:127.0.0.1:9000-:9000' ./scripts/run.sh --no-disk
```

보안을 위해 예제는 localhost에만 bind합니다. 이 옵션은 통신 경로만 만들며,
게스트 TCP 9000에서 listen할 출입통제 서비스는 별도로 구현해야 합니다.

실제 LAN에서 별도 IP를 받는 TAP/bridge 네트워크는 현재 범위에 포함하지
않습니다.

## 자동 부팅 검증

다음 명령은 QEMU를 비대화형으로 부팅하고 검증 후 자동 종료합니다.

```sh
./scripts/test-boot.sh
```

검증 항목:

- ARM64 Linux 커널 시작
- `/init`의 PID 1 실행
- initramfs, procfs 및 sysfs 준비
- BusyBox shell과 `aarch64` 확인
- virtio ext4 데이터 디스크 mount
- `virtio-net-pci` 탐지
- DHCP IPv4 주소 설정
- QEMU IP gateway 도달
- guest poweroff와 QEMU 정상 종료

전체 serial log는 `images/boot.log`에 기록됩니다. 제한 시간을 변경하려면:

```sh
BOOT_TIMEOUT_SECONDS=180 ./scripts/test-boot.sh
```

## 의존성 설치 방식

권장 방식은 sudo가 필요 없는 프로젝트 로컬 설치입니다.

```sh
./scripts/install-deps.sh --local
./scripts/check-deps.sh
```

Ubuntu 시스템 패키지로 설치하려면:

```sh
./scripts/install-deps.sh --system
```

위 명령은 다음 패키지를 sudo로 설치합니다.

```text
qemu-system-arm qemu-utils cpio e2fsprogs
```

## 개별 빌드 단계

전체 `setup.sh` 대신 각 단계를 독립적으로 실행할 수 있습니다.

```sh
./scripts/install-deps.sh --local
./scripts/fetch-assets.sh
./scripts/build-rootfs.sh
./scripts/create-data-disk.sh
```

데이터 디스크 크기를 변경하려면:

```sh
DATA_DISK_SIZE=128M ./scripts/create-data-disk.sh
```

생성된 `.tools/`, `.cache/`, `images/`, `rootfs/.staging/`은 Git에 포함되지
않습니다.

## 프로젝트 구조

```text
qemu-emulator/
├── configs/
│   ├── apt/ubuntu-arm64.sources.list
│   └── qemu.env
├── docs/
│   └── rs485-reader-plan.md
├── images/                    # 생성된 kernel/initramfs/disk/log
├── rootfs/
│   ├── init
│   └── etc/
├── scripts/
│   ├── lib/common.sh
│   ├── setup.sh
│   ├── install-deps.sh
│   ├── fetch-assets.sh
│   ├── build-rootfs.sh
│   ├── create-data-disk.sh
│   ├── run.sh
│   └── test-boot.sh
└── README.md
```

## 문제 해결

### `kernel image not found` 또는 `initramfs not found`

자산 준비를 다시 실행합니다.

```sh
./scripts/setup.sh
```

### host port를 열 수 없다는 오류

선택한 포트를 다른 프로세스가 사용 중입니다. 다른 호스트 포트로 실행합니다.

```sh
./scripts/run.sh --no-disk \
  --hostfwd tcp:127.0.0.1:19000-:9000
```

### 부팅 테스트 timeout

```sh
BOOT_TIMEOUT_SECONDS=240 ./scripts/test-boot.sh
tail -n 100 images/boot.log
```

### 실행 권한 오류

Linux/WSL 터미널에서 실행 중인지 확인한 뒤 script 권한을 복구합니다.

```sh
chmod +x scripts/*.sh scripts/lib/*.sh rootfs/init
```

## RS485 리더 로드맵

4도어 제품의 리더 통신은 두 단계로 확장할 계획입니다.

1. QEMU `pci-serial-4x`와 네 개의 socket chardev를 이용한 기능형 리더
   프로토콜 에뮬레이션
2. MMIO, interrupt, 반이중 방향 제어 및 `TIOCSRS485`를 지원하는 전용 QEMU
   장치와 Linux driver 구현

세부 내용은 [4도어 RS485 리더 포트 구현 계획](docs/rs485-reader-plan.md)을
참조하십시오. 초기 리더 프로토콜은 OSDP를 권장하며, Wiegand는 RS485와 다른
인터페이스이므로 별도 장치로 다룹니다.

## 제품 BSP로 전환할 때

이 프로젝트의 `virt` 머신은 실제 제품 하드웨어 모델이 아닙니다. 제품 단계에서는
다음 경계를 교체하거나 확장합니다.

1. `images/Image`를 제품 BSP 커널로 교체하고 필요한 모듈을 initramfs에 포함
2. 제품 Device Tree와 QEMU가 실제로 제공하는 device model 연결
3. BusyBox initramfs를 제품 root filesystem으로 교체
4. 실제 machine/CPU, storage 및 bootloader 흐름 반영
5. 필요 시 U-Boot, firmware, secure boot chain 추가

Device Tree만 제품용으로 바꿔도 QEMU에 해당 주변장치 모델이 없다면 하드웨어는
동작하지 않습니다.
