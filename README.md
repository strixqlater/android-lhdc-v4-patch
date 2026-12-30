# LHDC V3/V4 패치 (LineageOS 24.0 / Pixel 7)

**한국어** | [English](README.en.md)

LineageOS 24.0(Android 17)의 블루투스 스택에 LHDC V3/V4 A2DP 송신을 추가하는 비공식 패치입니다.
LineageOS 24.0은 LHDC v5만 지원해서, Dyson OnTrac처럼 V3/V4를 쓰는 헤드폰에서는 LHDC가 선택되지 않습니다.

> [!WARNING]
> - 인코더(`liblhdc.so`)는 이 저장소에 없습니다. `apply.sh`가 Savitech의 공개 GitLab 저장소에서 받습니다. 라이선스 문구가 없으므로 사용 권리는 직접 판단해야 하며, 인코더나 인코더가 든 ROM, APEX를 배포하지 마세요.
> - 커스텀 ROM을 직접 빌드하는 사람을 위한 패치입니다. 사용에 따른 책임은 본인에게 있습니다.
> - 자동 전환, 저지연 모드, LLAC, 설정 앱 스위치는 나중에 추가한 기능으로, **ROM 빌드와 실제 기기에서 아직 확인하지 않았습니다.** 실제로 확인한 버전이 필요하면 [`c0e3755`](https://github.com/strixqlater/android-lhdc-v4-patch/tree/c0e3755)를 쓰세요.
> - Dyson, Savitech, LineageOS, Google과 관련이 없습니다.

## 확인된 환경

| 항목 | 값 |
|---|---|
| 기기 | Pixel 7 (`panther`), arm64, 4 KB 페이지 |
| ROM | LineageOS 24.0 기반 BlueOS 1.1.1 개인 빌드 (userdebug) |
| 헤드폰 | Dyson OnTrac |
| 결과 | LHDC로 연결, 48 kHz / 24비트 재생 |

이 결과는 기본 V3/V4 코덱만 있는 `c0e3755`에서 나온 것입니다. 다른 기기와 헤드폰에서는 확인하지 않았습니다. 인코더가 arm64용 4 KB 페이지 바이너리라 32비트 기기나 16 KB 페이지 커널에서는 쓸 수 없습니다.

## 구성

| 파일 | 대상 | 내용 |
|---|---|---|
| `patches/packages_modules_Bluetooth.patch` | `packages/modules/Bluetooth` | V3/V4 코덱, 자동 전환, 저지연 모드, LLAC 추가 (기준 커밋 `16e42f5086`) |
| `patches/packages_apps_Settings.patch` | `packages/apps/Settings` | 개발자 옵션에 저지연 모드와 LLAC 스위치 추가 (기준 커밋 `3e01adbaf6`) |
| `patches/frameworks_base.patch` | `frameworks/base` | 새 코덱 ID를 `AUDIO_FORMAT_LHDC`로 연결. 빠지면 연결은 되는데 소리가 안 날 수 있음 |
| `patches/bionic.patch` | `bionic` | 인코더가 요구하는 `libstdc++`를 블루투스 APEX에 넣도록 허용 |
| `external_liblhdc/Android.bp` | `external/liblhdc` | 인코더 빌드 정의 |
| `apply.sh` | | 인코더를 받아 체크섬을 확인하고 위 항목을 모두 적용 |

## 사용법

### 1. 적용

```bash
./apply.sh /path/to/lineage
```

패치가 하나라도 맞지 않으면 아무것도 바꾸지 않고 멈춥니다. 되돌리려면:

```bash
./apply.sh /path/to/lineage --revert
```

`repo sync` 전에는 되돌리고, 끝난 뒤 다시 적용하세요. 되돌려도 `external/liblhdc`는 남으므로, 다시 적용하기 전에 직접 지워야 합니다.

이 저장소의 이전 버전을 적용해 두었다면, 그 버전의 `apply.sh`로 먼저 되돌린 뒤 새 버전을 적용하세요.

### 2. 빌드

평소처럼 환경과 기기를 설정한 뒤, 관련 모듈부터 빌드하면 오류를 빨리 찾을 수 있습니다.

```bash
m liblhdcBT_enc com.android.bt framework-minus-apex Settings
```

통과하면 전체 ROM을 빌드합니다. `frameworks/base`도 바뀌므로 블루투스 APEX만 교체하면 안 됩니다.

### 3. 설치

쓰던 ROM zip과 데이터를 백업하고, 같은 서명 키로 빌드한 zip을 설치합니다. 그다음 헤드폰을 페어링 해제하고 다시 연결합니다.

### 4. 확인

```bash
adb shell dumpsys bluetooth_manager | grep -m1 'mCodecConfig: '
```

OnTrac에서 실제로 나온 결과입니다(띄어쓰기를 넣고 일부 생략).

```text
mCodecConfig: {codecName:LHDCv3/v4, mCodecType:8, mCodecPriority:4501,
  mSampleRate:0x2(48000), mBitsPerSample:0x2(24), mChannelMode:0x2(STEREO),
  mCodecSpecific1:32776}
```

약 21초 재생 구간의 전송 상태입니다.

```text
Counts (enqueue/dequeue/readbuf)   : 1046 / 1938 / 2983
Counts (flushed/dropped/dropouts)  : 0 / 0 / 0
Counts (underflow)                 : 10
```

LHDC가 잡히지 않으면 연결 직후 로그를 봅니다. `cannot open liblhdcBT_enc.so`가 있으면 인코더를 불러오지 못한 것입니다.

```bash
adb logcat -d | grep -i lhdc
```

`dumpsys`나 `logcat` 원본에는 블루투스 주소와 재생 목록이 들어 있을 수 있으니, 이슈에 올리기 전에 지우세요.

## 설정

### 자동 전환

헤드폰이 AAC나 SBC로 연결되면 연결마다 한 번 LHDC로 바꿉니다. 연결된 뒤 직접 고른 코덱은 그 연결 동안 유지되고, 헤드폰의 HD 오디오를 끄면 전환하지 않습니다.

### 저지연 모드와 LLAC

둘 다 기본은 꺼져 있으며, **개발자 옵션 → 블루투스 → Audio**에서 켭니다. 지원하는 헤드폰에서만, 다음 연결부터 적용됩니다. 재부팅해도 유지되지만 개발자 옵션을 끄면 함께 꺼집니다.

| 스위치 | 효과 | 주의할 점 |
|---|---|---|
| LHDC V3/V4 저지연 모드 | 헤드폰에 저지연을 요청하고 전송 주기를 20 ms에서 10 ms로 줄임 | 더 자주 끊길 수 있음. 실제 지연은 대부분 헤드폰에 달려 있음 |
| LHDC LLAC | V3/V4 대신 LLAC 사용 | 최대 48 kHz, 400 kbps. 자동 음질에서는 전송이 밀리면 136 kbps까지 떨어지고 회복에 몇 분 걸림 |

adb로도 켤 수 있습니다. 재부팅하면 풀립니다.

```bash
adb shell setprop debug.bluetooth.a2dp.lhdcv3.low_latency true
```

```bash
adb shell setprop debug.bluetooth.a2dp.lhdcv3.llac true
```

### 음질과 우선순위

음질은 기본이 자동(약 320~600 kbps)입니다. 900 kbps급으로 고정하려면 userdebug 빌드에서 `adb root` 후 아래를 실행하고 다시 연결합니다. 실제 헤드폰에서 고정 모드는 아직 확인하지 않았습니다.

```bash
adb shell setprop persist.bluetooth.a2dp.lhdcv3.quality 7
```

| 값 | 음질 |
|---|---|
| 8 | 자동 (기본) |
| 7 | 900 kbps급 |
| 6 | 500 kbps |
| 5 | 400 kbps |

코덱 우선순위는 `bluetooth.a2dp.source.lhdcv3_priority.config`이며 기본값은 4501입니다(LDAC 아래, aptX HD 위). `-1`이면 끕니다.

## 참고값

| 항목 | 값 | 설명 |
|---|---|---|
| 벤더 ID / 코덱 ID | `0x053A` / `0x4C33` | LHDC v5는 `0x4C35` |
| OnTrac이 알린 능력값 (P6–P8) | `3C C1 81` | 44.1/48 kHz, 16/24비트, 900k급, V4, LLAC, 저지연 |
| 선택되는 설정 (P6–P8) | `14 01 81` | 48 kHz, 24비트, V4 (단독 테스트 출력) |
| 프레임워크 코덱 ID | `0x4C33053AFF` | `AUDIO_FORMAT_LHDC`로 연결 |

## 제한 사항

- OnTrac이 44.1/48 kHz만 알려서 96 kHz는 실제 헤드폰에서 확인하지 못했습니다. 코드는 지원하며, 인코더 단독 테스트는 통과했습니다.
- 자동 전환, 저지연 모드, LLAC, 설정 앱 스위치는 ROM 빌드와 실제 기기에서 확인하지 않았습니다. 저지연 모드와 LLAC은 에뮬레이터에서 실제 인코더로 한 단독 테스트만 통과했습니다.
- LLAC만 지원하는 기기는 LLAC을 켜야 LHDC로 연결됩니다.
- 수신(sink) 기능은 지원하지 않습니다.
- 장시간 재생, 끊김, 배터리 영향은 따로 측정하지 않았습니다.

## 라이선스와 출처

- 이 저장소의 스크립트, 문서, 새 코드는 [Apache License 2.0](LICENSE)입니다. 기존 파일을 고치는 부분은 각 원본 프로젝트의 라이선스를 따릅니다.
- 새 코덱 코드는 [Savitech의 AOSP 16용 LHDC 이식 코드](https://gitlab.com/savitech-lhdc/savitech-lhdc-codec-aosp-16.0.0r4)(Apache 2.0 고지가 있는 AOSP 파생 파일)를 바탕으로 Android 17에 맞게 다시 쓴 것입니다.
- 인코더와 래퍼는 [Savitech의 AOSP 10용 저장소](https://gitlab.com/savitech-lhdc/savitech-lhdc-codec-aosp-q100r20)에서 받으며, 이 저장소의 라이선스가 적용되지 않습니다.
- LHDC와 각 제품명은 해당 소유자의 상표입니다.
