//              ---- devmgr_structs.h ----
// this source code (making up part of the devmgr engine)
// is copyright 2006 ScottNZ LTD, ALL RIGHTS RESERVED
// this code is covered by the BGL (BFOS Global License)

#ifndef devmgr_structs_h
#define devmgr_structs_h

#include "sys/types.h"
#include "sys/cap.h"

struct classname {
	u32 id; // class id
	u32 sub; // sub class of ?
	int nlen;
	char name[];
};

// which sort of class is it ?
enum class_type { no_class, bus_class, type_class, subtype_class };

// a device driver
struct driver {
	u32 id; // our id for them
	enum class_type type; // which class type is the devclass ?
	u32 devclass; // id of the class
	cap_id cap; // how to contact
	int nlen;
	char name[]; // drivers name (for keeping devices during restart)
};

// a device in the system
struct device {
	u32 id; // device id assigned by DevMgr
	u32 devclass; // what class is this device , ie "audio, video, hid"
	u32 subclass; // more descriptive nature of this device
	u32 busconn; // which bus is this device on ? (pci, usb, firewire, isa [yuk]) (this is the bus drivers id)
	u32 busid; // id assigned by the bus driver
	u32 drivid; // id assigned by the driver
	u32 driver; // which driver is it ?
	bool active; // is this device active ? (ie not powered down, suspended, etc)
	bool connected; // is there something using device already ?
	bool locked; // is this device locked (either due to driver reset, or connection lock)
};

struct d_system {
	struct classname **typename, **subname, **busname;
	size_t type_c, sub_c , bus_c;
	struct driver **drivers;
	size_t drivers_c;
	struct device **devices;
	size_t devices_c;
	u32 uid; // the last id that was used
};

extern struct d_system *d_system;

bool init_structs(void);
// The id of what has this name (0 if there isn't one)
u32 busid_find(const char *name);
u32 subid_find(const char *name);
u32 typeid_find(const char *name);
// Add one, if there isn't one yet, and return its id (0: there's no memory)
u32 bus_add(const char *name);
u32 sub_add(const char *name, u32 type);
u32 type_add(const char *name);
// Add a driver for a class, with a cap to talk to it. Returns its id (0: it can't be)
u32 driver_add(enum class_type type, u32 devclass, const char *name, cap_id cap);
// Is this the id of a driver, and the cap to talk to it with ?
bool check_drivid(u32 id, cap_id cap);
// Add a device that a bus's driver (busconn) calls busid. Returns its id (0: it
// can't be, or it's there already)
u32 device_add(u32 busid, u32 busconn, u32 status);

#endif
