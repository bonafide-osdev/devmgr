//              ---- devmgr_structs.h ----
// this source code (making up part of the devmgr engine)
// is copyright 2006 ScottNZ LTD, ALL RIGHTS RESERVED
// this code is covered by the BGL (BFOS Global License)

#ifndef devmgr_structs_h
#define devmgr_structs_h

#include "os/types.h"
#include "os/cap.h"

struct classname {
	u32 id; // class id
	u32 sub; // sub class of ?
	int nlen;
	char name[];
};

// a device driver
struct driver {
	u32 id;
	u32 devclass;
	cap_id cap; // how to contact
	int nlen;
	char name[]; // drivers name (for keeping devices during restart)
};

// a device in the system
struct device {
	u32 devclass; // what class is this device , ie "audio, video, hid"
	u32 subclass; // more descriptive nature of this device
	u32 busconn; // which bus is this device on ? (pci, usb, firewire, isa [yuk])
	u32 busid; // id assigned by the bus driver
	u32 drivid; // id assigned by the driver
	u32 buscon; // which bus controller is it ?
	u32 driver; // which driver is it ?
	bool connected; // is there something using device already ?
	bool locked; // is this device locked (either due to driver reset, or connection lock)
};

struct d_system {
	struct classname **typename, **subname, **busname;
	int type_c, sub_c , bus_c;
	struct driver **drivers;
	int drivers_c;
	struct device **devices;
	int devices_c;
};

extern struct d_system *d_system;

bool init_structs(void);
// The id of what has this name (0 if there isn't one)
u32 busid_find(const char *name);
u32 subid_find(const char *name);
u32 typeid_find(const char *name);

#endif
