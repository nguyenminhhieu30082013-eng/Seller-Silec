TARGET := iphone:clang:latest:15.0
ARCHS := arm64 arm64e
THEOS_PACKAGE_SCHEME := rootless

include $(THEOS)/makefiles/common.mk

TWEAK_NAME := SiLecKey
SiLecKey_FILES := Tweak.xm
SiLecKey_CFLAGS := -fobjc-arc -Wno-error=deprecated-declarations
SiLecKey_FRAMEWORKS := UIKit Foundation Security
SiLecKey_PRIVATE_FRAMEWORKS :=

INSTALL_TARGET_PROCESSES := silecbanfile

include $(THEOS_MAKE_PATH)/tweak.mk
