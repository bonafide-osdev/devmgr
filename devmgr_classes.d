//              ---- devmgr_classes.d ----
// this source code (making up part of the devmgr engine)
// is copyright 2006-2007 ScottNZ LTD, ALL RIGHTS RESERVED
// this code is covered by the BGL (BFOS Global License)

module devmgr_classes;

import core.stdc.stdio : debug_printf;
import devmgr_mesgs;
import os.ipc;

class classname
{
	classname parent;
	string name;

	this(string name, classname parent = null)
	{
		this.name = name;
		this.parent = parent;
	}
}

enum TYPE { none, bus, type, subtype }

/// A driver, which loader told us about
class driver
{
	const uint id; // id assigned by DevMgr
	IPC ipc; // how to contact
	string name; // (for keeping devices during restart)
	TYPE type; // what it's a driver for

	this(uint id, IPC ipc, string name)
	{
		this.id = id;
		this.ipc = ipc;
		this.name = name;
	}
}

class bus
{
	const uint id; // id assigned by DevMgr
	const uint Did; // the driver's id for it
	string name;
	driver driv;

	this(uint id, uint Did, string name, driver driv)
	{
		this.id = id;
		this.Did = Did;
		this.name = name;
		this.driv = driv;
	}
}

class device
{
	const uint id; // id assigned by DevMgr
	bus Bus; // which bus is this device on ? (pci, usb, firewire, isa [yuk])
	const uint busid; // id assigned by the bus driver
	classname dev; // what class is this device , ie "audio, video, hid"
	classname sub; // more descriptive nature of this device
	driver driv; // which driver is it ?
	uint drivid; // id assigned by the driver
	uint venid; // Vendors id
	uint devid; // Device id
	bool active; // is this device active ? (ie not powered down, suspended, etc)
	bool exists = true; // is this device here ? (ie not disconnected)
	bool connected; // is there something using device already ?
	bool locked; // is this device locked (either due to driver reset, or connection lock)

	this(uint id, bus Bus, uint busid, bool active)
	{
		this.id = id;
		this.Bus = Bus;
		this.busid = busid;
		this.active = active;
	}

	/// How packets say which bus it's on
	devmgr_bus_ids busIds() const
	{
		return devmgr_bus_ids(Bus.id, Bus.driv.id, Bus.Did);
	}

	/// Ask its bus's driver what it is
	bool askInfo(devmgr_info_type what)
	{
		auto dbgi = packet!devmgr_bus_get_info(DEVMGR_BUS_GET_INFO);
		dbgi.id = busIds;
		dbgi.DMid = id;
		dbgi.Did = busid;
		dbgi.dit = what;
		return Bus.driv.ipc.send((&dbgi)[0 .. 1]);
	}

	/// The answer
	void setInfo(ref const devmgr_bus_get_info dbgi)
	{
		switch (dbgi.dit)
		{
			case devmgr_info_type.vendev:
				venid = cast(uint)dbgi.info.start;
				devid = cast(uint)dbgi.info.length;
				debug_printf("DevMgr: 0x%x on '%.*s' (id %u) is %x from %x\n", busid, cast(int)Bus.name.length, Bus.name.ptr, id, devid, venid);
				break;
			default:
				debug_printf("DevMgr: Didnt ask for %u\n", dbgi.dit);
				break;
		}
	}
}

/// Everything that we know about. An id is a place in one of these, from 1
struct devmgr_system_c
{
	classname[string] classes;
	bus[] buses;
	driver[] drivers;
	device[] devices;
}

__gshared devmgr_system_c devmgr_system;

/// What has this id (null if nothing does)
T find(T)(T[] all, uint id)
{
	return id >= 1 && id <= all.length ? all[id - 1] : null;
}
