# devmgr: the device manager (svn r625)
MODULE_NAME = devmgr
CPP_CODE = entry.cc finder.cc loader.cc
LDOPTS += $(STAGING)/lib/libdevmgr.a $(STAGING)/lib/libmetakit.a

include $(BUILD_HELPERS)/Makefile.user-c++
