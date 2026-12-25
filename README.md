# itel_rs4_PixelOS

Build recipe for **PixelOS (Android 17 QPR2, branch `seventeen-qpr2`)** on the **itel RS4 (S666LN, MT6789 /
Helio G99)**, with the RS4 on a **6.12 kernel**.

The recipe is only this: a local manifest, a sync wrapper and a build wrapper with the preflight
checks that each cost a build on an earlier ROM of this device. The device itself lives in four
repos, all on their own branch `seventeen`:

| path | repo | what |
|---|---|---|
| `device/itel/S666LN` | [device_itel_S666LN](https://github.com/riza220201/device_itel_S666LN) | device tree (product `custom_S666LN`) |
| `device/itel/S666LN-kernel` | [device_itel_S666LN-kernel](https://github.com/riza220201/device_itel_S666LN-kernel) | 6.12.119 LTS kernel image + module sets, DTB, DTBO |
| `kernel/itel/S666LN` | [kernel_itel_S666LN](https://github.com/riza220201/kernel_itel_S666LN) | 6.12.119 LTS vanilla kernel + MediaTek/RS4 module sources (UAPI headers) |
| `vendor/itel/S666LN` | [vendor_itel_S666LN](https://github.com/riza220201/vendor_itel_S666LN) | proprietary blobs |

## Build

```
mkdir pixelos && cd pixelos
repo init -u https://github.com/PixelOS-AOSP/android_manifest.git -b seventeen-qpr2 --git-lfs --depth=1 --no-clone-bundle
mkdir -p .repo/local_manifests && cp <this repo>/local_manifests/S666LN.xml .repo/local_manifests/
TOP=$PWD <this repo>/sync.sh
TOP=$PWD JOBS=<n> <this repo>/pixelos-build.sh      # = breakfast S666LN; m pixelos (user)
```

Release builds: `build-and-sign.sh` runs the build detached and leaves a `VERDICT` file; with `SIGN=1`
(default) it also builds `target-files-package` and `sign-release.sh` signs it with your own keys
(`KEYS=`, default `~/rs4-release-keys`: releasekey, platform, shared, media, networkstack, sdk_sandbox,
bluetooth), then proves the signer from an APK and the OTA's `otacert`. AVB is left untouched.

`S666LN_IDENTITY=pixel10-a17` reports a Google Pixel 10 on Android 17 (values from Google's
`frankel-cp4a.261105.040.a1` factory image, in `identity/pixel10-a17/`): the recipe stages it into the
tree for the device tree to include. Unset, the tree default (itel) ships. `KEEP_GOING=1` reports
every wall of a first build in one run. Builds are `user`; root and debugging come from a KernelSU-Next
kernel flashed on top.

## License

Apache-2.0 for the scripts. Nothing proprietary lives here.
