TARGET := iphone:clang:latest:15.0
ARCHS := arm64
include $(THEOS)/makefiles/common.mk

TWEAK_NAME := mho-cheat
mho-cheat_FILES := Tweak.xm
mho-cheat_FRAMEWORKS := Foundation UIKit
mho-cheat_LIBRARIES := substrate
mho-cheat_CFLAGS := -fobjc-arc -O2 -Wno-deprecated-declarations
mho-cheat_LDFLAGS := -undefined dynamic_lookup
include $(THEOS)/makefiles/tweak.mk
