# LHDC V3/V4 patches (LineageOS 24.0 / Pixel 7)

[한국어](README.md) | **English**

Unofficial patches that add LHDC V3/V4 A2DP source support to the LineageOS 24.0 (Android 17) Bluetooth stack.
LineageOS 24.0 only supports LHDC v5, so LHDC is never selected with headphones that use V3/V4, such as the Dyson OnTrac.

> [!WARNING]
> - The encoder (`liblhdc.so`) is not in this repository. `apply.sh` downloads it from Savitech's public GitLab repository. It has no published license, so you have to decide for yourself whether you may use it. Do not redistribute the encoder, or any ROM or APEX containing it.
> - These patches are for people who build their own custom ROM. Use them at your own risk.
> - Automatic switching, low latency mode, LLAC and the Settings switches were added later and **have not been tested in a ROM build or on a real device yet.** For the version that was tested, use [`c0e3755`](https://github.com/strixqlater/android-lhdc-v4-patch/tree/c0e3755).
> - Not affiliated with Dyson, Savitech, LineageOS or Google.

## Tested setup

| Item | Value |
|---|---|
| Device | Pixel 7 (`panther`), arm64, 4 KB pages |
| ROM | Personal build of BlueOS 1.1.1, based on LineageOS 24.0 (userdebug) |
| Headphones | Dyson OnTrac |
| Result | Connects with LHDC and plays at 48 kHz / 24-bit |

This result is from `c0e3755`, which only has the basic V3/V4 codec. No other devices or headphones have been tested. The encoder is an arm64 binary built for 4 KB pages, so it cannot be used on 32-bit devices or 16 KB page kernels.

## Contents

| File | Target | Purpose |
|---|---|---|
| `patches/packages_modules_Bluetooth.patch` | `packages/modules/Bluetooth` | Adds the V3/V4 codec, automatic switching, low latency mode and LLAC (based on commit `16e42f5086`) |
| `patches/packages_apps_Settings.patch` | `packages/apps/Settings` | Adds low latency and LLAC switches to Developer options (based on commit `3e01adbaf6`) |
| `patches/frameworks_base.patch` | `frameworks/base` | Maps the new codec ID to `AUDIO_FORMAT_LHDC`. Without it, the headphones may connect but stay silent |
| `patches/bionic.patch` | `bionic` | Allows `libstdc++`, which the encoder requires, in the Bluetooth APEX |
| `external_liblhdc/Android.bp` | `external/liblhdc` | Build definition for the encoder |
| `apply.sh` | | Downloads the encoder, verifies its checksum and applies everything above |

## Usage

### 1. Apply

```bash
./apply.sh /path/to/lineage
```

If any patch does not apply cleanly, the script stops without changing anything. Its messages are in Korean; an exit code of 0 means success. To revert:

```bash
./apply.sh /path/to/lineage --revert
```

Revert before running `repo sync`, then apply again afterwards. Reverting leaves `external/liblhdc` in place, so delete it yourself before applying again.

If you applied an earlier version of this repository, revert it with the `apply.sh` of that version before applying the new one.

### 2. Build

Set up the environment and select your device as usual. Building the affected modules first helps to find errors early.

```bash
m liblhdcBT_enc com.android.bt framework-minus-apex Settings
```

If that succeeds, build the full ROM. Replacing only the Bluetooth APEX is not enough, because `frameworks/base` changes too.

### 3. Install

Back up your data and your current ROM zip, then install the new zip, signed with the same keys. After that, unpair the headphones and pair them again.

### 4. Verify

```bash
adb shell dumpsys bluetooth_manager | grep -m1 'mCodecConfig: '
```

Actual output with the OnTrac (spaces added, some fields omitted):

```text
mCodecConfig: {codecName:LHDCv3/v4, mCodecType:8, mCodecPriority:4501,
  mSampleRate:0x2(48000), mBitsPerSample:0x2(24), mChannelMode:0x2(STEREO),
  mCodecSpecific1:32776}
```

Transmit statistics for about 21 seconds of playback:

```text
Counts (enqueue/dequeue/readbuf)   : 1046 / 1938 / 2983
Counts (flushed/dropped/dropouts)  : 0 / 0 / 0
Counts (underflow)                 : 10
```

If LHDC is not selected, check the log right after connecting. `cannot open liblhdcBT_enc.so` means that the encoder could not be loaded.

```bash
adb logcat -d | grep -i lhdc
```

Raw `dumpsys` and `logcat` output can contain Bluetooth addresses and your play queue. Remove them before posting it in an issue.

## Settings

### Automatic switching

If the headphones connect with AAC or SBC, the phone switches to LHDC once per connection. A codec you select afterwards is kept for that connection, and nothing is switched if HD audio is turned off for the headphones.

### Low latency mode and LLAC

Both are off by default. Turn them on in **Developer options → Bluetooth → Audio**. They only affect headphones that support them, starting with the next connection. The settings survive a reboot, but turning off Developer options turns them off too.

| Switch | Effect | Drawbacks |
|---|---|---|
| LHDC V3/V4 low latency | Requests low latency from the headphones and shortens the transmit interval from 20 ms to 10 ms | Audio may cut out more often. The actual latency mostly depends on the headphones |
| LHDC LLAC | Uses LLAC instead of V3/V4 | Limited to 48 kHz and 400 kbps. With adaptive quality, congestion drops it to as low as 136 kbps, and recovery takes minutes |

They can also be turned on with adb, until the next reboot:

```bash
adb shell setprop debug.bluetooth.a2dp.lhdcv3.low_latency true
```

```bash
adb shell setprop debug.bluetooth.a2dp.lhdcv3.llac true
```

### Quality and priority

The default quality is adaptive (about 320–600 kbps). To fix it at the 900 kbps class, run `adb root` on a userdebug build, then the command below, and reconnect. Fixed quality has not been tested with real headphones yet.

```bash
adb shell setprop persist.bluetooth.a2dp.lhdcv3.quality 7
```

| Value | Quality |
|---|---|
| 8 | Adaptive (default) |
| 7 | 900 kbps class |
| 6 | 500 kbps |
| 5 | 400 kbps |

The codec priority is set by `bluetooth.a2dp.source.lhdcv3_priority.config`. The default is 4501 (below LDAC, above aptX HD), and `-1` disables the codec.

## Reference values

| Item | Value | Notes |
|---|---|---|
| Vendor ID / codec ID | `0x053A` / `0x4C33` | LHDC v5 is `0x4C35` |
| Capabilities advertised by the OnTrac (P6–P8) | `3C C1 81` | 44.1/48 kHz, 16/24-bit, 900k class, V4, LLAC, low latency |
| Selected configuration (P6–P8) | `14 01 81` | 48 kHz, 24-bit, V4 (output of a standalone test) |
| Framework codec ID | `0x4C33053AFF` | Mapped to `AUDIO_FORMAT_LHDC` |

## Limitations

- The OnTrac only advertised 44.1/48 kHz, so 96 kHz is untested with real headphones. The code supports it, and it passed a standalone encoder test.
- Automatic switching, low latency mode, LLAC and the Settings switches have not been tested in a ROM build or on a real device. Low latency mode and LLAC have only passed standalone tests with the real encoder on an emulator.
- LLAC-only devices connect with LHDC only if LLAC is turned on.
- Receiving audio (A2DP sink) is not supported.
- Long playback sessions, dropouts and battery impact have not been measured.

## License and credits

- The scripts, documentation and new code in this repository are licensed under the [Apache License 2.0](LICENSE). Changes to existing files follow the license of each upstream project.
- The new codec code is based on [Savitech's LHDC port for AOSP 16](https://gitlab.com/savitech-lhdc/savitech-lhdc-codec-aosp-16.0.0r4) (AOSP-derived files with Apache 2.0 notices), rewritten for Android 17.
- The encoder and its wrapper are downloaded from [Savitech's AOSP 10 repository](https://gitlab.com/savitech-lhdc/savitech-lhdc-codec-aosp-q100r20) and are not covered by this repository's license.
- LHDC and all product names are trademarks of their respective owners.
