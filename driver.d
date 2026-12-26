//              ---- driver.d ----
// this source code (making up part of the devmgr engine)
// is copyright 2007 ScottNZ LTD, ALL RIGHTS RESERVED
// this code is covered by the BGL (BFOS Global License)

module driver;

import classname : classname;
import core.stdc.stdio : printf;
import devmgr_classes;
import devmgr_mesgs;
import os.cap;
import os.ipc;

/// A device that a driver can drive
struct dv
{
	uint vend;
	uint dev;
}

/// A sort of device that a driver can drive, whoever made it
struct dsort
{
	string bus; // the name of the sort of bus that it's on
	uint value; // class, subclass and interface
	uint mask; // which bits of that matter
}

/// A driver, which loader told us about
class driver
{
	const uint id; // id assigned by DevMgr
	IPC ipc; // how to contact
	string name; // (for keeping devices during restart)
	TYPE type; // what it's a driver for
	classname devclass; // which class of devices (or part of one: subtype)
	device[] devs; // its devices (its id for each is a place in this, from 1)
	dv[] wanted; // what it can drive
	dsort[] sorts; // and whatever's one of these
	bool engcon; // does an engine have it ?

	this(uint id, IPC ipc, string name)
	{
		this.id = id;
		this.ipc = ipc;
		this.name = name;
	}

	/// The driver has said what it is. (subclass is null if it's for all of the class)
	void setInfo(string name, string className, string subclass)
	{
		this.name = name;
		if (devclass !is null)
			return; // (it's already in a class)
		devclass = findClass(className);
		type = TYPE.type;
		if (subclass !is null)
		{
			devclass = findClass(subclass, devclass);
			type = TYPE.subtype;
		}
		devclass.addDriver(this);
	}

	/// It can drive this sort of device: give it those that nothing else has
	void lookFor(dv l)
	{
		printf("DevMgr: '%.*s' is looking for %x by %x\n", cast(int)name.length, name.ptr, l.dev, l.vend);
		wanted ~= l;
		foreach (d; devmgr_system.devices)
			if (likes(d))
				connectTo(d);
	}

	/// It can drive all of this sort: give it those that nothing else has
	void lookForSort(dsort s)
	{
		printf("DevMgr: '%.*s' is looking for class %06x on '%.*s'\n", cast(int)name.length, name.ptr, s.value, cast(int)s.bus.length, s.bus.ptr);
		sorts ~= s;
		foreach (d; devmgr_system.devices)
			if (likesSort(d) > 0)
				connectTo(d);
	}

	/// How many bits of this device's class does it care about ? 0: it isn't for this sort
	int likesSort(const device d) const
	{
		int most;
		if (d.Bus is null || !d.sorted)
			return 0;
		foreach (s; sorts)
		{
			if (s.bus != d.Bus.name || ((d.sort ^ s.value) & s.mask) != 0)
				continue;
			int bits;
			for (uint m = s.mask; m != 0; m &= m - 1)
				bits++;
			if (bits > most)
				most = bits;
		}
		return most;
	}

	/// Can it drive this ?
	bool likes(const device d) const
	{
		foreach (l; wanted)
			if (l.vend == d.venid && l.dev == d.devid)
				return true;
		return false;
	}

	/// Give it a device, and tell it. false: something else has it
	bool connectTo(device d)
	{
		const Did = cast(uint)devs.length + 1;
		if (!d.connectTo(this, Did))
			return false;
		devs ~= d;
		printf("DevMgr: device %u goes to '%.*s'\n", d.id, cast(int)name.length, name.ptr);
		auto ddfd = packet!devmgr_driver_find_device(DEVMGR_DRIVER_FIND_DEVICE);
		ddfd.id.DMD = id;
		ddfd.vend = d.venid;
		ddfd.dev = d.devid;
		ddfd.Did = Did;
		send(ddfd);
		foreach (e; devmgr_system.engines)
			e.offer();
		return true;
	}

	/// The answer to something that it asked about a device
	void sendInfo(const device d, devmgr_info_type what, ref const devmgr_bus_get_info_part info)
	{
		auto ddgi = packet!devmgr_device_get_info(DEVMGR_DEVICE_GET_INFO);
		ddgi.id.DMD = id;
		ddgi.Did = d.drivid;
		ddgi.dit = what;
		ddgi.info = info;
		send(ddgi);
	}

	/// Give it to an engine, and tell both of them. false: another one has it, or it
	/// has no devices yet. (While it's telling us about one, it only wants our answer:
	/// it wouldn't notice that an engine has it)
	bool engineConnect(engine e, ref devmgr_find_class answer)
	{
		if (engcon || devs.length == 0)
			return false;
		cap_id[2] caps; // (the engine's, and the driver's)
		if (!create_cap(ipc.cap, caps.ptr))
		{
			printf("DevMgr: Couldn't make a cap for '%.*s'\n", cast(int)name.length, name.ptr);
			return false;
		}
		engcon = true;
		printf("DevMgr: '%.*s' goes to engine %u\n", cast(int)name.length, name.ptr, e.id);
		auto ddec = packet!devmgr_driver_engine_connect(DEVMGR_DRIVER_ENGINE_CONNECT);
		ddec.cap = caps[1];
		send(ddec);
		e.send(answer, caps[0 .. 1]);
		return true;
	}

	/// Send it a packet
	void send(T)(ref T p)
	{
		if (!ipc.send((&p)[0 .. 1]))
			printf("DevMgr: Couldn't talk to %.*s\n", cast(int)name.length, name.ptr);
	}
}
