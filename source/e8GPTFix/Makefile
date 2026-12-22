THEOS_PACKAGE_SCHEME = rootless
ARCHS = arm64 arm64e
TARGET = iphone:clang:latest:15.0
INSTALL_TARGET_PROCESSES = ChatGPT
include $(THEOS)/makefiles/common.mk
TWEAK_NAME = EHGPTFix
EHGPTFix_FILES = Tweak.x
EHGPTFix_CFLAGS = -fobjc-arc -Wno-incompatible-pointer-types
EHGPTFix_FRAMEWORKS = UIKit Foundation SafariServices WebKit
include $(THEOS_MAKE_PATH)/tweak.mk
