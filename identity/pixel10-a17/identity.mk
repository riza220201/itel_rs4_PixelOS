# Identity: Google Pixel 10 "frankel" on Android 17 (operator, 2026-12-01).
# Values from Google's factory image frankel-cp4a.261105.040.a1 (its system, product and
# vendor build.prop): a device+OS pair that exists, "Google|google|Pixel 10|17|37".
#
# Staged by pixelos-build.sh (S666LN_IDENTITY=pixel10-a17) to vendor/itel/identity/; the
# device tree includes it only when the recipe asks for an identity, and stays itel's otherwise.
# Only the REPORTED identity changes: PixelOS's keybox spoofing (trickystore KeyBoxManager)
# acts on a user-loaded keybox only, so the RS4's own hardware attestation is untouched.
# The OTA keeps pre-device S666LN (TARGET_OTA_ASSERT_DEVICE) and ro.board.platform stays mt6789.
PRODUCT_BRAND := google
PRODUCT_MANUFACTURER := Google
PRODUCT_MODEL := Pixel 10
PRODUCT_SYSTEM_NAME := frankel
PRODUCT_SYSTEM_DEVICE := frankel
PRODUCT_GMS_CLIENTID_BASE := android-google
PRODUCT_BUILD_PROP_OVERRIDES += \
    DeviceName=frankel \
    DeviceProduct=frankel \
    BuildFlavor=frankel-user \
    BuildId=CP4A.261105.040.A1 \
    BuildNumber=16581829 \
    BuildFingerprint=google/frankel/frankel:17/CP4A.261105.040.A1/16581829:user/release-keys
S666LN_BOARD_NAME := frankel
# Values with spaces, and the optional (?=) props the override list does not reach.
S666LN_IDENTITY_PROP := vendor/itel/identity/identity.prop
S666LN_IDENTITY_PRODUCT_PROP := vendor/itel/identity/identity-product.prop
S666LN_IDENTITY_VENDOR_PROP := vendor/itel/identity/identity-vendor.prop
