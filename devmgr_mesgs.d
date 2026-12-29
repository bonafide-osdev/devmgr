//              ---- devmgr_mesgs.d ----
// this source code (making up part of the devmgr engine)
// is copyright 2006-2007 Scott Parlane, ALL RIGHTS RESERVED
// this code is covered by the BGL (BFOS Global License)

// What devmgr is sent, and sends: the same as libc's devmgr/devmgr.h, which says
// what each is for
module devmgr_mesgs;

enum DEVMGR_ADD_DRIVER = 0xDAD;
enum DEVMGR_ADD_BUS = 0xDAB;
enum DEVMGR_BUS_ADD_DEVICE = 0xDBAD;
enum DEVMGR_BUS_GET_INFO = 0xDB61;
enum DEVMGR_DRIVER_SET_INFO = 0xDD51;
enum DEVMGR_DRIVER_FIND_DEVICE = 0xDDFD;
enum DEVMGR_DRIVER_FIND_CLASS = 0xDDFC;
enum DEVMGR_DEVICE_GET_INFO = 0xDD61;
enum DEVMGR_DRIVER_ADD_DEVICE = 0xDDAD;
enum DEVMGR_ADD_ENGINE = 0xDAE;
enum DEVMGR_DRIVER_ENGINE_CONNECT = 0xDDEC;
enum DEVMGR_ENGINE_FIND_CLASS = 0xDEFC;
enum DEVMGR_DRIVER_OVER = 0xDD0E;
enum DEVMGR_DRIVER_LOST = 0xDD15;
enum DEVMGR_DRIVER_ABOUT = 0xDDAB;
enum DEVMGR_DRIVER_RESTART = 0xDD5A;
enum DEVMGR_BUS_REMOVE_DEVICE = 0xDB6D;
enum DEVMGR_BUS_CONNECT = 0xDBC0;
enum DEVMGR_DEVICE_CONNECT = 0xDDC0;
enum DEVMGR_DEVICE_GONE = 0xDD60;
enum DEVMGR_DEVICE_RESET = 0xDDE5;

// (these are auth's, from auth/auth.h)
enum AUTH_ADD_SERV = 0xAA5;
enum AUTH_SERVICE_CAP = 0xA5C;
enum AUTH_RIGHT_DRIVERS = 2;

import os.cap;

extern (C):

struct devmgr_packet
{
	uint type;
	uint data_length; // (without this header)
}

struct devmgr_add_driver
{
	devmgr_packet header;
	uint id;
	char[24] name;
}

struct devmgr_bus_ids
{
	uint DMB; // DevMgr assigned id for the bus
	uint DMD; // DevMgr assigned id for bus driver
	uint D; // drivers id for the bus
}

struct devmgr_add_bus
{
	devmgr_packet header;
	char[16] name;
	devmgr_bus_ids id;
}

enum DEVICE_CONNECTED = 0x1;
enum DEVICE_ACTIVE = 0x2;

struct devmgr_bus_add_device
{
	devmgr_packet header;
	devmgr_bus_ids id;
	uint DMid; // DevMgr's id for this device
	uint Did; // Driver's id for this device
	uint status;
}

enum DEVMGR_REST = 0xFFFFFFFF;

struct devmgr_bus_remove_device
{
	devmgr_packet header;
	devmgr_bus_ids id;
	uint Did; // the driver's id for the device, or DEVMGR_REST
}

struct devmgr_bus_connect
{
	devmgr_packet header;
	devmgr_bus_ids id;
	uint Did;
	cap_id cap; // to talk to the device's driver with
}

enum devmgr_info_type : uint { none, io, irq, mem, vendev, cust, sort, off }

struct devmgr_bus_get_info_part
{
	ulong start; // the start of w/e has been requested
	ulong length; // how long it is
	ulong extra; // anything extra that should be known
}

struct devmgr_bus_get_info
{
	devmgr_packet header;
	devmgr_bus_ids id;
	uint DMid;
	uint Did;
	devmgr_info_type dit; // what info is being requested (returned)
	devmgr_bus_get_info_part info; // the requested information
}

struct devmgr_driver_ids
{
	uint DMD; // DevMgr assigned id for driver
}

struct devmgr_driver_set_info
{
	devmgr_packet header;
	devmgr_driver_ids id;
	bool subclass;
	char[16] classname;
	char[16] subclassname;
	char[16] name;
}

struct devmgr_driver_find_device
{
	devmgr_packet header;
	devmgr_driver_ids id;
	uint vend;
	uint dev;
	uint Did; // the driver's id for the device
}

struct devmgr_driver_find_class
{
	devmgr_packet header;
	devmgr_driver_ids id;
	char[16] bus; // the bus's name
	uint sort; // class, subclass and interface
	uint mask; // which bits of it have to be the same
}

struct devmgr_device_get_info
{
	devmgr_packet header;
	devmgr_driver_ids id;
	uint Did;
	devmgr_info_type dit;
	uint pad;
	devmgr_bus_get_info_part info;
}

/// (DEVMGR_DEVICE_GONE and DEVMGR_DEVICE_RESET are these too)
struct devmgr_device_connect
{
	devmgr_packet header;
	devmgr_driver_ids id;
	uint Did; // the driver's id for the device
}

struct devmgr_driver_add_device
{
	devmgr_packet header;
	devmgr_driver_ids id;
	uint DMid; // DevMgr's id for this device
	uint Did; // Driver's id for this device
}

struct devmgr_add_engine
{
	devmgr_packet header;
	uint id;
}

struct devmgr_find_class
{
	devmgr_packet header;
	uint id; // the engine's
	uint wait; // answer once there is one
	char[16] classname;
	uint driver; // (the answer) our id for it
}

struct devmgr_driver_lost
{
	devmgr_packet header;
	uint driver;
}

enum devmgr_over : uint { none, end, forget, again, unused }

struct devmgr_driver_over
{
	devmgr_packet header;
	devmgr_over what;
	char[24] name;
}

enum devmgr_driver_state : uint { none, running, starting, ended, failed }

struct devmgr_driver_about
{
	devmgr_packet header;
	uint id;
	devmgr_driver_state state;
	uint devices;
	uint restarts;
	char[24] file;
	char[16] name;
	char[16] classname;
}

enum devmgr_restart_status : uint { none, ok, no_driver, not_allowed }

struct devmgr_driver_restart
{
	devmgr_packet header;
	devmgr_restart_status status;
	char[24] name;
}

struct devmgr_driver_engine_connect
{
	devmgr_packet header;
	cap_id cap; // to talk to the engine with
}

struct auth_service_cap
{
	devmgr_packet header; // (auth's is the same)
	cap_id cap; // to talk to the engine with
	uint user; // (whose it is)
	uint rights; // (and what they can do)
}

// (as C has them)
static assert(devmgr_driver_add_device.sizeof == 20);
static assert(devmgr_add_engine.sizeof == 12 && devmgr_find_class.sizeof == 36);
static assert(devmgr_driver_engine_connect.sizeof == 12 && auth_service_cap.sizeof == 20);
static assert(devmgr_add_driver.sizeof == 36 && devmgr_add_bus.sizeof == 36);
static assert(devmgr_bus_add_device.sizeof == 32 && devmgr_bus_get_info.sizeof == 56);
static assert(devmgr_driver_set_info.sizeof == 64);
static assert(devmgr_driver_find_class.sizeof == 36);
static assert(devmgr_bus_remove_device.sizeof == 24 && devmgr_bus_connect.sizeof == 28);
static assert(devmgr_device_connect.sizeof == 16);
static assert(devmgr_driver_lost.sizeof == 12 && devmgr_driver_over.sizeof == 36);
static assert(devmgr_driver_about.sizeof == 80 && devmgr_driver_restart.sizeof == 36);
static assert(devmgr_driver_find_device.sizeof == 24 && devmgr_device_get_info.sizeof == 48);

/// A packet of this type, with its header filled in
T packet(T)(uint type)
{
	T p = void;
	(cast(ubyte*)&p)[0 .. T.sizeof] = 0;
	p.header.type = type;
	p.header.data_length = T.sizeof - devmgr_packet.sizeof;
	return p;
}

/// Put a name in a packet (which is all 0s). What doesn't fit is left out
void setName(char[] field, const char[] name)
{
	const length = name.length < field.length ? name.length : field.length - 1;
	field[0 .. length] = name[0 .. length];
}

/// The packet in a message, or null if it isn't one of these
T* packetIn(T)(void[] message)
{
	auto p = cast(T*)message.ptr;
	if (message.length != T.sizeof || p.header.data_length != T.sizeof - devmgr_packet.sizeof)
		return null;
	return p;
}

/// The name in a packet: what's before its 0 (null if it doesn't have one)
string nameIn(const(char)[] field)
{
	foreach (i, c; field)
		if (c == '\0')
			return field[0 .. i].idup;
	return null;
}
